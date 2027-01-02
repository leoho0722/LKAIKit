"""在替身伺服器前執行已經建置好的 lkai 與使用者程式，逐項比對結果。由 verify.sh 呼叫，不單獨執行。

結束碼：0 全部符合，3 有不符合的項目；其他（包含腳本自己出錯時的 1）都是無法執行，由 verify.sh 換成 2。
"""

import concurrent.futures
import json
import os
import re
import signal
import socket
import subprocess
import sys
import threading
import time
from pathlib import Path

from scenarios import PARTIAL, PROVIDERS, SCENARIOS, TEXT, expected, fake_key, providers_of
from mock_server import MockServer

REPO = Path(os.environ["VERIFY_REPO"])
WORK = Path(os.environ["VERIFY_WORK"])
FAILED = 3
PROCESS_TIMEOUT = 60
DISCONNECT_TIMEOUT = 5
NOT_DISCONNECTED = f"取消後 {DISCONNECT_TIMEOUT} 秒內，替身伺服器沒有看到連線中斷"
PROMPT = "哈囉，請回答"


class Report:
    """一個部分的檢查結果，證據寫進 evidence/<部分>/。"""

    def __init__(self, target):
        self.target = target
        self.directory = WORK / "evidence" / target
        self.directory.mkdir(parents=True, exist_ok=True)
        for old in self.directory.iterdir():
            old.unlink()
        self.passed = 0
        self.failures = []
        self.unverified = []
        self.seen = {"error": set(), "finish": set()}

    def check(self, name, problems):
        if problems:
            self.failures.append((name, problems))
        else:
            self.passed += 1

    def see(self, expectation):
        for kind, values in self.seen.items():
            if expectation.get(kind):
                values.add(expectation[kind].lower())

    def write(self, name, text):
        (self.directory / name).write_text(text, encoding="utf-8")

    def finish(self, server, seconds):
        records = [record for values in server.records.values() for record in values]
        self.write("requests.jsonl", "".join(json.dumps(r, ensure_ascii=False) + "\n" for r in records))
        lines = [f"[{self.target}] 符合 {self.passed} 項，不符合 {len(self.failures)} 項（{seconds:.1f} 秒）"]
        for name, problems in self.failures:
            lines += [f"  FAIL {name}"] + [f"       {problem}" for problem in problems]
        lines += [f"  未驗證：{item}" for item in self.unverified]
        text = "\n".join(lines)
        self.write("summary.txt", text + "\n")
        print(text, flush=True)
        return not self.failures


def compare(actual, expectation):
    return [f"{name}：預期 {value!r}，實際 {actual.get(name)!r}"
            for name, value in expectation.items() if actual.get(name) != value]


def values_in(value):
    """JSON 裡所有的值，不分層級。"""
    if isinstance(value, dict):
        value = list(value.values())
    if isinstance(value, list):
        return [inner for item in value for inner in values_in(item)]
    return [value]


def request_problems(server, model, provider, credential, prompt):
    """替身伺服器收到的請求是不是這家供應商應有的樣子。"""
    records = server.records.get(model, [])
    if len(records) != 1:
        return [f"替身伺服器收到 {len(records)} 個請求，預期 1 個"]
    record = records[0]
    key = fake_key(provider, credential)
    header, template = PROVIDERS[provider]["headers"][credential]
    problems = compare(record, {"provider": provider, "url": PROVIDERS[provider]["url"]})
    if record["headers"].get(header) != template.format(key=key):
        problems.append(f"標頭 {header} 不是預期的憑證")
    carriers = [name for name, value in record["headers"].items() if key in value and name != header]
    if carriers or key in json.dumps(record["body"]):
        problems.append(f"憑證出現在不該有的地方：{carriers or '請求內容'}")
    if record["body"].get("stream") is not True:
        problems.append("請求沒有要求串流")
    if prompt not in values_in(record["body"]):
        problems.append("請求內容沒有原樣的提示詞")
    return problems


def wait_disconnected(server, model):
    deadline = time.monotonic() + DISCONNECT_TIMEOUT
    while time.monotonic() < deadline:
        if any(record["disconnected"] for record in server.records.get(model, [])):
            return []
        time.sleep(0.05)
    return [NOT_DISCONNECTED]


def enum_cases(path, pattern):
    return re.findall(pattern, (REPO / path).read_text(encoding="utf-8"), re.MULTILINE)


def note_unseen(report, kind, names, label):
    for name in names:
        if name.replace("_", "").lower() not in report.seen[kind]:
            report.unverified.append(f"{label} {name}：沒有情境走到")


# ---- Swift 與 Kotlin 的使用者程式 ----


def parse_result(line, model):
    """使用者程式印出的一行；不是這個情境的結果時為 None。"""
    try:
        result = json.loads(line)
    except json.JSONDecodeError:
        return None
    return result if isinstance(result, dict) and result.get("model") == model else None


def run_consumer(target, command, server):
    report = Report(target)
    started_at = time.monotonic()
    cases = []
    for scenario, value in SCENARIOS.items():
        if value.get("only"):
            continue
        for provider in providers_of(scenario):
            for operation in value.get("operations", ["stream"]):
                cases.append((scenario, provider, "apiKey", operation))
    cases += [("completed", provider, "accessToken", "stream")
              for provider, value in PROVIDERS.items() if "accessToken" in value["headers"]]
    lines = [json.dumps({"provider": provider, "credential": credential, "key": fake_key(provider, credential),
                         "model": f"{scenario}.{target}{index}", "operation": operation})
             for index, (scenario, provider, credential, operation) in enumerate(cases)]
    environment = {name: os.environ[name] for name in ("HOME", "PATH", "TMPDIR") if name in os.environ}
    environment["LKAI_VERIFY_MOCK"] = server.address
    stderr_path = report.directory / "stderr.txt"
    results = []
    still_connected = set()
    extra_output = ""
    with stderr_path.open("w") as stderr:
        process = subprocess.Popen(command, env=environment, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                   stderr=stderr, text=True, encoding="utf-8")
        watchdog = threading.Timer(PROCESS_TIMEOUT, process.kill)
        watchdog.start()
        try:
            # 一次送一個情境：取消之後，要在使用者程式還活著時確認連線中斷；程式結束後連線一定會斷，看不出有沒有停止
            for index, line in enumerate(lines):
                process.stdin.write(line + "\n")
                process.stdin.flush()
                answer = process.stdout.readline()
                if not answer:
                    break
                scenario, _, _, operation = cases[index]
                model = f"{scenario}.{target}{index}"
                result = parse_result(answer, model)
                if result is None:
                    # 結果以外的輸出來自函式庫；之後的回答會對不上情境，到這裡為止
                    extra_output = answer
                    break
                results.append(result)
                if operation == "cancel" and wait_disconnected(server, model):
                    still_connected.add(index)
            process.stdin.close()
            # print 的輸出可能有緩衝，到程式結束時才出現，所以要讀到最後
            extra_output += process.stdout.read()
            process.wait()
        except BrokenPipeError:
            process.wait()
        finally:
            watchdog.cancel()
    report.write("results.jsonl", "".join(json.dumps(result, ensure_ascii=False) + "\n" for result in results))
    report.check("標準輸出只有結果", [f"多出 {extra_output[:200]!r}"] if extra_output else [])
    report.check("使用者程式的結束碼（負數是被強制結束，可能是逾時）",
                 compare({"結束碼": process.returncode}, {"結束碼": 0}))
    for index, (scenario, provider, credential, operation) in enumerate(cases):
        name = f"{provider} {scenario} {operation}" + (" accessToken" if credential == "accessToken" else "")
        if index >= len(results):
            report.check(name, ["沒有結果"])
            continue
        result = results[index]
        model = f"{scenario}.{target}{index}"
        expectation = expected(scenario, provider)
        report.see(expectation)
        if operation == "invoke":
            expectation.pop("deltas", None)
            if expectation.get("error"):
                expectation["text"] = ""
        if expectation.get("finish"):
            expectation |= {"error": None, "respondingModel": f"{model}-mock"}
        problems = compare(result, expectation | {"hasLeakedKey": False})
        problems += request_problems(server, model, provider, credential, "哈囉")
        if operation == "cancel":
            if index in still_connected:
                problems.append(NOT_DISCONNECTED)
            if not result["text"].startswith(PARTIAL[0]):
                problems.append(f"取消前沒有收到文字：{result['text']!r}")
            if (result.get("cancelMilliseconds") or 0) > 5000:
                problems.append(f"取消後 {result['cancelMilliseconds']} 毫秒才結束")
        report.check(name, problems)

    swift = target == "swift"
    if swift:
        sources = {path.parent.name.removeprefix("LKAI").lower() for path in REPO.glob("Sources/LKAI*/LK*Client.swift")
                   if not path.name.startswith("LKAI")}
        errors = enum_cases("Sources/LKAICore/Chat/LKAIError.swift", r"^    case (\w+)")
        finishes = enum_cases("Sources/LKAICore/Chat/LKAIFinishReason.swift", r"^    case (\w+)")
    else:
        common = "kotlin/lkaikit/src/commonMain/kotlin/io/github/leoho0722/lkaikit"
        sources = {path.parent.name for path in (REPO / common).glob("*/LK*Client.kt")}
        errors = enum_cases(f"{common}/LKAIException.kt", r"^    public class (\w+)")
        finishes = enum_cases(f"{common}/LKAIFinishReason.kt", r"^    ([A-Z_]+)[,;]?$")
    if not sources or not errors or not finishes:
        report.check("從原始碼找出供應商、錯誤與結束原因", ["找不到，原始碼的位置或寫法可能改了，請更新 check.py"])
    report.unverified += [f"供應商 {name}：scenarios.py 沒有它的情境" for name in sorted(sources - set(PROVIDERS))]
    note_unseen(report, "error", errors, "錯誤種類")
    note_unseen(report, "finish", finishes, "結束原因")
    return report.finish(server, time.monotonic() - started_at)


# ---- lkai ----


class Lkai:
    def __init__(self, server, report):
        self.server = server
        self.report = report
        self.binary = (WORK / "bin" / "lkai-path").read_text().strip()
        self.transcript = []
        self.options = set()
        self.catalogs = {}
        for target in ("LKAICore", "LKAIKitCLI"):
            path = REPO / "Sources" / target / "Resources" / "Localizable.xcstrings"
            for key, value in json.loads(path.read_text(encoding="utf-8"))["strings"].items():
                self.catalogs[key] = {language: text["stringUnit"]["value"]
                                      for language, text in value["localizations"].items()}

    def start(self, arguments, environment=None):
        self.options |= {argument.split("=")[0] for argument in arguments if argument.startswith("--")}
        variables = {name: os.environ[name] for name in ("HOME", "TMPDIR") if name in os.environ}
        variables |= {"LKAI_VERIFY_MOCK": self.server.address,
                      "DYLD_INSERT_LIBRARIES": str(WORK / "bin" / "redirect.dylib")}
        return subprocess.Popen([self.binary, *arguments], env=variables | (environment or {}),
                                stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.PIPE)

    def record(self, arguments, process, stdout, stderr):
        self.transcript.append(f"$ lkai {' '.join(arguments)}\n結束碼：{process.returncode}\n"
                               f"--- stdout\n{stdout}--- stderr\n{stderr}\n")
        return {"code": process.returncode, "stdout": stdout, "stderr": stderr}

    def run(self, arguments, environment=None):
        process = self.start(arguments, environment)
        try:
            stdout, stderr = process.communicate(timeout=PROCESS_TIMEOUT)
        except subprocess.TimeoutExpired:
            process.kill()
            stdout, stderr = process.communicate()
        return self.record(arguments, process, stdout.decode(), stderr.decode())

    def message(self, key, language="en"):
        return self.catalogs[key][language]


def lkai_expectation(lkai, expectation, streaming):
    """由情境的預期結果推出 lkai 的輸出：結束碼、stdout 與 stderr。"""
    text = expectation.get("text", "") if streaming or expectation.get("finish") else ""
    stdout = text + "\n" if text and not text.endswith("\n") else text
    if finish := expectation.get("finish"):
        warning = f"Warning: {lkai.message(f'warning.cli.{finish}')}\n" if finish != "completed" else ""
        return {"code": 0 if finish == "completed" else 2, "stdout": stdout, "stderr": warning}
    error = expectation["error"]
    key = "invalidAPIKey" if error == "invalidApiKey" else error
    stderr = f"Error: {lkai.message(f'error.lkai.{key}')}\n"
    details = expectation.get("detail")
    if error == "serviceUnavailable":
        details = f"status {expectation['status']}"
    elif error == "rateLimited":
        details = f"retry after {expectation['retryAfter']} seconds"
    if details:
        stderr += f"Details: {details}\n"
    return {"code": 1, "stdout": stdout, "stderr": stderr}


def run_lkai(server):
    report = Report("lkai")
    started_at = time.monotonic()
    lkai = Lkai(server, report)
    jobs = []

    def base(provider, model):
        return ["--provider", PROVIDERS[provider]["cli"], "--model", model]

    def key_environment(provider):
        return {PROVIDERS[provider]["environment"]: fake_key(provider)}

    def scenario_job(scenario, provider, streaming):
        model = f"{scenario}.lkai-{provider}-{'stream' if streaming else 'invoke'}"
        arguments = base(provider, model) + ["--prompt", PROMPT] + (["--stream"] if streaming else [])
        if scenario == "stalled":
            arguments += ["--timeout", "1"]
        expectation = expected(scenario, provider)
        report.see(expectation)
        wanted = lkai_expectation(lkai, expectation, streaming)
        result = lkai.run(arguments, key_environment(provider))
        # 網路錯誤的代碼與解碼失敗的原因由系統決定，只比對前面的說明，而且一定要有細節
        if expectation.get("error") in ("transport", "invalidResponse") and "detail" not in expectation:
            head, separator, details = result["stderr"].partition("Details: ")
            pattern = r"URLError -\d+\n" if expectation["error"] == "transport" else r"(?s).+\n"
            if not separator or not re.fullmatch(pattern, details):
                return [f"stderr 的細節不符：{result['stderr']!r}"]
            result = result | {"stderr": head}
        problems = compare(result, wanted)
        if fake_key(provider) in result["stdout"] + result["stderr"]:
            problems.append("輸出中出現假金鑰")
        return problems + request_problems(server, model, provider, "apiKey", PROMPT)

    def incremental_job(provider):
        model = f"streamed.lkai-{provider}"
        arguments = base(provider, model) + ["--prompt", PROMPT, "--stream"]
        process = lkai.start(arguments, key_environment(provider))
        first = os.read(process.stdout.fileno(), 65536)
        server.gate(model).set()
        rest, stderr = process.communicate(timeout=PROCESS_TIMEOUT)
        result = lkai.record(arguments, process, (first + rest).decode(), stderr.decode())
        problems = compare(result, lkai_expectation(lkai, expected("streamed", provider), True))
        if any(record["gateTimedOut"] for record in server.records.get(model, [])):
            problems.append("第一段文字沒有在第二段送出前印出來")
        if not TEXT[0].encode().startswith(first) or not first:
            problems.append(f"第一次讀到的輸出不是第一段文字：{first!r}")
        return problems

    def interrupt_job(provider):
        model = f"cancelled.lkai-{provider}"
        arguments = base(provider, model) + ["--prompt", PROMPT, "--stream"]
        process = lkai.start(arguments, key_environment(provider))
        first = os.read(process.stdout.fileno(), 65536)
        process.send_signal(signal.SIGINT)
        rest, stderr = process.communicate(timeout=PROCESS_TIMEOUT)
        lkai.record(arguments + ["  # 收到第一段後按 Ctrl-C"], process, (first + rest).decode(errors="replace"), stderr.decode())
        problems = compare({"結束碼": process.returncode}, {"結束碼": -signal.SIGINT})
        return problems + wait_disconnected(server, model)

    for scenario, value in SCENARIOS.items():
        for provider in providers_of(scenario):
            if scenario == "streamed":
                jobs.append((f"{provider} 邊收邊印", incremental_job, (provider,)))
            elif scenario == "cancelled":
                jobs.append((f"{provider} 中途按 Ctrl-C", interrupt_job, (provider,)))
            else:
                modes = [True] if scenario == "stalled" else [True, False]
                jobs += [(f"{provider} {scenario} {'--stream' if streaming else '一次輸出'}", scenario_job,
                          (scenario, provider, streaming)) for streaming in modes]

    def options_job(provider):
        """提示詞檔案、--apiKey 優先於環境變數、輸出上限與 effort 都送到請求裡。"""
        model = f"completed.lkai-{provider}-options"
        prompt_file = report.directory / f"prompt-{provider}.md"
        prompt_file.write_text("檔案裡的提示詞", encoding="utf-8")
        arguments = base(provider, model) + ["--prompt-file", str(prompt_file), "--apiKey", fake_key(provider),
                                             "--max-output-tokens", "4321", "--effort", "high"]
        result = lkai.run(arguments, {PROVIDERS[provider]["environment"]: "fake-key-that-must-not-be-used"})
        problems = compare(result, lkai_expectation(lkai, expected("completed", provider), False))
        problems += request_problems(server, model, provider, "apiKey", "檔案裡的提示詞")
        for record in server.records.get(model, []):
            problems += [f"請求內容沒有 {value!r}" for value in (4321, "high") if value not in values_in(record["body"])]
        return problems

    def language_job():
        arguments = base("anthropic", "truncated.lkai-language") + ["--prompt", PROMPT, "--output-language", "zh-TW"]
        result = lkai.run(arguments, key_environment("anthropic"))
        return compare(result, {"code": 2, "stdout": "".join(TEXT) + "\n", "stderr":
                                f"Warning: {lkai.message('warning.cli.maxOutputTokens', 'zh-Hant')}\n"})

    def access_token_job(scenario):
        model = f"{scenario}.lkai-token"
        token = {"LKAI_ANTHROPIC_ACCESS_TOKEN": fake_key("anthropic", "accessToken")}
        result = lkai.run(base("anthropic", model) + ["--prompt", PROMPT], token)
        wanted = lkai_expectation(lkai, expected(scenario, "anthropic"), False)
        if scenario == "invalid-key":
            wanted["stderr"] = f"Error: {lkai.message('error.cli.accessTokenRejected')}\n"
        return compare(result, wanted) + request_problems(server, model, "anthropic", "accessToken", PROMPT)

    def usage_job(arguments, environment, code, stdout="", stderr=""):
        """不送出請求的用法：stdout 與 stderr 只比對有沒有包含預期的文字。"""
        result = lkai.run(arguments, environment)
        problems = compare(result, {"code": code})
        problems += [f"{name} 沒有 {text!r}：{result[name]!r}"
                     for name, text in (("stdout", stdout), ("stderr", stderr)) if text not in result[name]]
        model = arguments[arguments.index("--model") + 1] if "--model" in arguments else None
        if model in server.records:
            problems.append("不該送出請求，替身伺服器卻收到了")
        return problems

    jobs += [(f"{provider} 提示詞檔案與其他選項", options_job, (provider,)) for provider in PROVIDERS]
    jobs += [("正體中文訊息", language_job, ()), ("access token 可用", access_token_job, ("completed",)),
             ("access token 被拒絕", access_token_job, ("invalid-key",))]
    version = enum_cases("Sources/LKAICore/LKAIKitInfo.swift", r'version.*"([\d.]+)"')[0]
    both = key_environment("anthropic") | {"LKAI_ANTHROPIC_ACCESS_TOKEN": "fake-token"}
    unused = base("anthropic", "completed.lkai-must-not-send")
    names = "LKAI_ANTHROPIC_API_KEY, LKAI_ANTHROPIC_ACCESS_TOKEN"
    jobs += [
        ("版號", usage_job, (["--version"], {}, 0, version + "\n")),
        ("沒有選項時印出說明", usage_job, ([], {}, 0, "USAGE: lkai")),
        ("沒有憑證", usage_job, (unused + ["--prompt", PROMPT], {}, 64, "",
                              lkai.message("error.cli.missingAPIKey").replace("%@", names))),
        ("兩種憑證同時有值", usage_job, (unused + ["--prompt", PROMPT], both, 64, "",
                                lkai.message("error.cli.conflictingCredentials").replace("%@", names))),
        ("沒有模型", usage_job, (["--provider", "anthropic", "--prompt", PROMPT], both, 64, "",
                              lkai.message("error.cli.missingModel"))),
        ("不認得的供應商", usage_job, (["--provider", "nobody", "--prompt", PROMPT], {}, 64, "", "nobody")),
    ]

    def guarded(job, arguments):
        try:
            return job(*arguments)
        except Exception as error:  # 一項檢查出錯時記成不符合，其他項目照常執行
            return [f"檢查時發生錯誤：{error!r}"]

    with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
        futures = [(name, pool.submit(guarded, job, arguments)) for name, job, arguments in jobs]
        for name, future in futures:
            report.check(name, future.result())

    help_text = lkai.run(["--help"])["stdout"]
    options = set(re.findall(r"(?<![\w-])--[A-Za-z][\w-]*", help_text)) - {"--help"}
    values = re.search(r"--provider.*?\(values:\s*([^)]*)\)", help_text, re.DOTALL)
    offered = {value.strip() for value in values.group(1).split(",")} if values else set()
    if not options or not offered:
        report.check("從 --help 找出選項與供應商", ["找不到，說明的格式可能改了，請更新 check.py"])
    report.unverified += [f"選項 {name}：沒有檢查用到" for name in sorted(options - lkai.options)]
    report.unverified += [f"供應商 {name}：scenarios.py 沒有它的情境"
                          for name in sorted(offered - {value["cli"] for value in PROVIDERS.values()})]
    note_unseen(report, "error", enum_cases("Sources/LKAICore/Chat/LKAIError.swift", r"^    case (\w+)"), "錯誤種類")
    note_unseen(report, "finish", enum_cases("Sources/LKAICore/Chat/LKAIFinishReason.swift", r"^    case (\w+)"), "結束原因")
    report.write("transcript.txt", "\n".join(lkai.transcript))
    return report.finish(server, time.monotonic() - started_at)


def try_lkai(server, arguments):
    """以使用者給的引數執行一次 lkai，印出結果與替身伺服器收到的請求，不做任何判斷。"""
    lkai = Lkai(server, None)
    lkai.run(arguments, {value["environment"]: fake_key(provider) for provider, value in PROVIDERS.items()})
    print(lkai.transcript[0])
    for record in [record for records in server.records.values() for record in records]:
        print("替身伺服器收到：" + json.dumps(record, ensure_ascii=False, indent=2))


def network_is_blocked():
    """確認這個程序連不到本機以外的位址；192.0.2.1 是文件用的保留位址，不屬於任何人。"""
    with socket.socket() as probe:
        probe.settimeout(2)
        try:
            probe.connect(("192.0.2.1", 443))
        except PermissionError:
            return True
        except OSError:
            return False
    return False


def main(targets):
    if not network_is_blocked():
        print("無法執行：對外連線沒有被擋下，為了不連到真的 API，不執行任何檢查", file=sys.stderr)
        return 2
    if targets[0] == "try":
        try_lkai(MockServer(), targets[1:])
        return 0
    passed = True
    for target in targets:
        server = MockServer()
        if target == "lkai":
            passed &= run_lkai(server)
        else:
            command = json.loads((WORK / "bin" / f"{target}-command.json").read_text())
            passed &= run_consumer(target, command, server)
        server.shutdown()
    return 0 if passed else FAILED


if __name__ == "__main__":
    # 以 & 放到背景時會繼承「忽略 SIGINT」，還原後 lkai 才收得到 Ctrl-C
    signal.signal(signal.SIGINT, signal.default_int_handler)
    sys.exit(main(sys.argv[1:]))
