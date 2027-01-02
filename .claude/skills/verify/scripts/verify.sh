#!/usr/bin/env bash
# verify.sh：建置 lkai 與使用者程式，在本機的替身伺服器前執行並檢查。用法見 ../SKILL.md。
#
# 相容 bash 3.2。建置的輸出與證據都在 repo 的 .build/verify/（git 忽略），重跑時沿用，以 clean 刪除。
# 結束碼：0 全部符合，1 有不符合的項目，2 無法執行（建置失敗、缺少工具，或另一個 verify 正在執行）。

set -euo pipefail

skill_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
repo="$(git -C "$skill_dir" rev-parse --show-toplevel)"
work="$repo/.build/verify"

usage() {
  cat <<'USAGE'
用法：verify.sh [auto | all | lkai | swift | kotlin ... | clean]
  auto    （預設）依目前分支相對於 origin/main 的改動選擇
  all     三個部分都跑
  lkai    命令列工具
  swift   Swift 函式庫的使用者程式
  kotlin  Kotlin 版的使用者程式
  clean   刪除建置的輸出與證據
  try <lkai 的引數>  在替身伺服器前執行一次 lkai，只印出結果與收到的請求，不做判斷
USAGE
}

fail() {
  printf '無法執行：%s\n' "$1" >&2
  exit 2
}

# 只有檢查確實有不符合的項目時以 1 結束；腳本其他步驟失敗（例如磁碟已滿）都換成 2
found_mismatch=no
# shellcheck disable=SC2329 # 由下面的 trap 呼叫
on_exit() {
  local code=$?
  if [ "$code" -ne 0 ] && [ "$found_mismatch" = no ]; then
    exit 2
  fi
}
trap on_exit EXIT

# 同一個工作區同時只跑一個，避免互相覆蓋或刪除建置的輸出；鎖隨程序結束自動放開
lock_work() {
  exec 9>"$work/lock"
  lockf -s -t 0 9 || fail "這個工作區有另一個 verify 正在執行"
}

# 印出改到的檔案需要驗證的部分，一行一個
targets_for_changes() {
  local base file
  base="$(git -C "$repo" merge-base origin/main HEAD)" || fail "找不到 origin/main，請直接指定要驗證的部分"
  {
    git -C "$repo" -c core.quotePath=false diff --name-only --no-renames "$base"
    git -C "$repo" -c core.quotePath=false ls-files --others --exclude-standard
  } | while IFS= read -r file; do
    case "$file" in
      .claude/skills/verify/*.md) ;;
      .claude/skills/verify/*) printf '%s\n' lkai swift kotlin ;;
      Sources/LKAITestSupport/*) ;;
      Sources/LKAIKitCLI/*) echo lkai ;;
      Sources/* | Package.swift | Package.resolved) printf '%s\n' lkai swift ;;
      kotlin/lkaikit/src/*Main/* | kotlin/*.kts | kotlin/gradle.properties | kotlin/gradle/*) echo kotlin ;;
    esac
  done | sort -u
}

# 執行建置指令：只帶入必要的環境變數，不帶入使用者的金鑰；輸出存成記錄檔，失敗時印出最後幾行
build() {
  local name="$1" started="$SECONDS"
  shift
  printf '建置 %s ...\n' "$name"
  if ! env -i HOME="$HOME" PATH="$PATH" TMPDIR="${TMPDIR:-/tmp}" LANG=en_US.UTF-8 \
    ${DEVELOPER_DIR:+DEVELOPER_DIR="$DEVELOPER_DIR"} ${JAVA_HOME:+JAVA_HOME="$JAVA_HOME"} \
    "$@" >"$work/log/$name.log" 2>&1; then
    tail -30 "$work/log/$name.log" >&2
    fail "$name 建置失敗，完整記錄在 $work/log/$name.log"
  fi
  printf '建置 %s 完成（%s 秒）\n' "$name" "$((SECONDS - started))"
}

build_lkai() {
  local arguments=(-c release --product lkai --package-path "$repo" --scratch-path "$work/lkai-build")
  build lkai swift build "${arguments[@]}"
  printf '%s/lkai\n' "$(swift build "${arguments[@]}" --show-bin-path)" >"$work/bin/lkai-path"
  build redirect clang -dynamiclib -fobjc-arc -Wall -Werror -framework Foundation \
    -o "$work/bin/redirect.dylib" "$skill_dir/lkai-redirect/redirect.m"
}

build_swift() {
  # 複製到 .build/verify 再建置，SwiftPM 寫的檔案才不會留在 skill 的資料夾
  rsync -a --delete --exclude Package.resolved "$skill_dir/swift-consumer/" "$work/swift-consumer/"
  cp "$repo/Package.resolved" "$work/swift-consumer/Package.resolved"
  local arguments=(--package-path "$work/swift-consumer" --scratch-path "$work/swift-build")
  build swift env LKAIKIT_PATH="$repo" swift build "${arguments[@]}"
  printf '["%s/LKAIKitConsumer"]\n' \
    "$(LKAIKIT_PATH="$repo" swift build "${arguments[@]}" --show-bin-path)" >"$work/bin/swift-command.json"
}

# libs.versions.toml 或 gradle.properties 中一個 key 的值
property() {
  sed -nE "s/^$2 *= *\"?([^\"]*)\"?\$/\\1/p" "$1" | head -1
}

build_kotlin() {
  local android_home="${ANDROID_HOME:-$HOME/Library/Android/sdk}" gradle_home="$work/gradle-home" name
  [ -d "$android_home" ] || [ -f "$repo/kotlin/local.properties" ] || fail "找不到 Android SDK，請設定 ANDROID_HOME"
  # 沿用使用者的下載快取，但不讀使用者的 gradle.properties（可能有金鑰）
  mkdir -p "$gradle_home"
  for name in caches wrapper; do
    mkdir -p "${GRADLE_USER_HOME:-$HOME/.gradle}/$name"
    ln -sfn "${GRADLE_USER_HOME:-$HOME/.gradle}/$name" "$gradle_home/$name"
  done
  rm -rf "$work/maven"
  rsync -a --delete --exclude .gradle --exclude .kotlin --exclude build \
    "$skill_dir/kotlin-consumer/" "$work/kotlin-consumer/"
  local gradle=(env GRADLE_USER_HOME="$gradle_home" ANDROID_HOME="$android_home" ANDROID_USER_HOME="$work/android-home"
    "$repo/kotlin/gradlew" --no-daemon --console=plain -Pkotlin.compiler.execution.strategy=in-process)
  # 發佈到工作區裡的 Maven repository，不是 ~/.m2；只發佈 JVM 使用者用得到的兩個，不編譯 Android 與 iOS
  build kotlin-publish "${gradle[@]}" -p "$repo/kotlin" -Dmaven.repo.local="$work/maven" \
    :lkaikit:publishKotlinMultiplatformPublicationToMavenLocal :lkaikit:publishJvmPublicationToMavenLocal
  build kotlin-consumer "${gradle[@]}" -p "$work/kotlin-consumer" \
    -Pverify.repository="$work/maven" -Pverify.catalog="$repo/kotlin/gradle/libs.versions.toml" \
    -Pverify.kotlin="$(property "$repo/kotlin/gradle/libs.versions.toml" kotlin)" \
    -Pverify.version="$(property "$repo/kotlin/gradle.properties" VERSION_NAME)" installDist
  printf '["%s", "-cp", "%s/kotlin-consumer/build/install/lkaikit-consumer/lib/*", "MainKt"]\n' \
    "${JAVA_HOME:+$JAVA_HOME/bin/}java" "$work" >"$work/bin/kotlin-command.json"
}

[ "$#" -gt 0 ] || set -- auto
try_arguments=()
if [ "$1" = try ]; then
  shift
  try_arguments=(try "$@")
  set -- lkai
fi
selected=""
for argument in "$@"; do
  case "$argument" in
    auto) selected="$selected $(targets_for_changes | tr '\n' ' ')" ;;
    all) selected="$selected lkai swift kotlin" ;;
    lkai | swift | kotlin) selected="$selected $argument" ;;
    clean)
      if [ -d "$work" ]; then
        # 先改名再刪除：刪除途中啟動的 verify 會用新的資料夾，不會被刪到
        lock_work
        mv "$work" "$work.deleting.$$"
      fi
      rm -rf "$work".deleting.*
      echo "已刪除 $work"
      exit 0
      ;;
    *)
      usage >&2
      exit 2
      ;;
  esac
done
targets=()
for target in lkai swift kotlin; do
  case " $selected " in
    *" $target "*) targets+=("$target") ;;
  esac
done
if [ "${#targets[@]}" -eq 0 ]; then
  echo "這個分支沒有改到需要實際執行的部分，沒有執行任何檢查（要強制執行時指定 all）"
  exit 0
fi
echo "要驗證的部分：${targets[*]}"

for tool in uv sandbox-exec lockf rsync; do
  command -v "$tool" >/dev/null || fail "找不到 $tool"
done
mkdir -p "$work/log" "$work/bin" "$work/evidence"

lock_work

# 建置依序執行，不同時進行，避免佔滿電腦
for target in "${targets[@]}"; do
  case "$target" in
    lkai) build_lkai ;;
    swift) build_swift ;;
    kotlin) build_kotlin ;;
  esac
done

# 執行時只能連到本機：替身沒有生效時，請求會被擋下，不會送到真的 API
python="$(uv python find --no-project '>=3.10')" || fail "uv 找不到 Python 3.10 以上"
profile='(version 1)(allow default)(deny network-outbound)(allow network-outbound (remote ip "localhost:*"))'
check_arguments=("${targets[@]}")
[ "${#try_arguments[@]}" -eq 0 ] || check_arguments=("${try_arguments[@]}")
status=0
VERIFY_REPO="$repo" VERIFY_WORK="$work" sandbox-exec -p "$profile" "$python" -B "$skill_dir/scripts/check.py" \
  "${check_arguments[@]}" || status=$?
echo "證據：$work/evidence/"
case "$status" in
  0) exit 0 ;;
  3)
    found_mismatch=yes
    exit 1
    ;;
  *) fail "檢查沒有完成（結束碼 ${status}）" ;;
esac
