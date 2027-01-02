"""替身伺服器要回應的內容，以及每個情境預期的結果。

新增供應商：在 PROVIDERS 加一筆，並在 SCENARIOS 各情境的回應中補上它的格式。
新增情境：在 SCENARIOS 加一筆；模型名稱就是情境名稱，替身伺服器依它決定回應。
各家格式的依據是 docs/adding-a-provider.md 第 4 章與 Tests/ 中各供應商的事件建構函式。
"""

import json

TEXT = ["你好，", "這是第一行\n", "第二行 café 🎉"]
PARTIAL = ["先收到的文字"]
# 三家的用量換算後都相同：輸入、輸出、快取、推理
USAGE = [15, 7, 3, 2]

PROVIDERS = {
    "anthropic": {
        "cli": "anthropic",
        "environment": "LKAI_ANTHROPIC_API_KEY",
        "url": "https://api.anthropic.com/v1/messages",
        "headers": {"apiKey": ("x-api-key", "{key}"), "accessToken": ("authorization", "Bearer {key}")},
    },
    "openai": {
        "cli": "openai",
        "environment": "LKAI_OPENAI_API_KEY",
        "url": "https://api.openai.com/v1/responses",
        "headers": {"apiKey": ("authorization", "Bearer {key}")},
    },
    "gemini": {
        "cli": "google",
        "environment": "LKAI_GEMINI_API_KEY",
        "url": "https://generativelanguage.googleapis.com/v1/interactions",
        "headers": {"apiKey": ("x-goog-api-key", "{key}")},
    },
}


def fake_key(provider, credential="apiKey"):
    """明顯是假的憑證。"""
    return f"fake-{provider}-{credential}-only-for-verify"


# ---- 各家的串流格式：一個步驟是（種類, 內容），種類是 sse、gate、hold 或 abort ----


def sse(event, **data):
    return ("sse", f"event: {event}\ndata: {json.dumps(data, ensure_ascii=False)}\n\n")


def anthropic_events(chunks, stop="end_turn", model="", details=None):
    return (
        anthropic_start(model)
        + [anthropic_delta(chunk) for chunk in chunks]
        + [
            sse("content_block_stop", type="content_block_stop", index=0),
            sse("message_delta", type="message_delta",
                delta={"stop_reason": stop, "stop_sequence": None, "stop_details": details},
                usage={"output_tokens": 7, "output_tokens_details": {"thinking_tokens": 2}}),
            sse("message_stop", type="message_stop"),
        ]
    )


def anthropic_start(model):
    return [
        sse("message_start", type="message_start",
            message={"id": "msg_1", "type": "message", "role": "assistant", "content": [], "model": f"{model}-stub",
                     "stop_reason": None, "stop_sequence": None,
                     "usage": {"input_tokens": 10, "cache_creation_input_tokens": 2, "cache_read_input_tokens": 3,
                               "output_tokens": 1}}),
        sse("content_block_start", type="content_block_start", index=0, content_block={"type": "text", "text": ""}),
        sse("ping", type="ping"),
    ]


def anthropic_delta(text):
    return sse("content_block_delta", type="content_block_delta", index=0, delta={"type": "text_delta", "text": text})


def openai_start(model):
    response = {"id": "resp_1", "object": "response", "status": "in_progress", "model": model, "output": [], "usage": None}
    return [
        sse("response.created", type="response.created", response=response, sequence_number=0),
        sse("response.output_item.added", type="response.output_item.added", output_index=0, sequence_number=1,
            item={"id": "msg_1", "type": "message", "status": "in_progress", "role": "assistant", "content": []}),
    ]


def openai_delta(text):
    return sse("response.output_text.delta", type="response.output_text.delta", item_id="msg_1", output_index=0,
               content_index=0, delta=text, sequence_number=2, logprobs=[])


def openai_end(model, status="completed", reason=None):
    response = {"id": "resp_1", "object": "response", "status": status, "model": f"{model}-stub", "output": [],
                "incomplete_details": {"reason": reason} if reason else None,
                "usage": {"input_tokens": 15, "input_tokens_details": {"cached_tokens": 3}, "output_tokens": 7,
                          "output_tokens_details": {"reasoning_tokens": 2}}}
    return [sse(f"response.{status}", type=f"response.{status}", response=response, sequence_number=9)]


def gemini_start(model):
    return [
        sse("interaction.created", event_type="interaction.created",
            interaction={"id": "int_1", "status": "in_progress", "model": model}),
        sse("step.start", event_type="step.start", index=0, step={"type": "model_output"}),
    ]


def gemini_delta(text):
    return sse("step.delta", event_type="step.delta", index=0, delta={"type": "text", "text": text})


def gemini_end(model, status="completed"):
    return [
        sse("step.stop", event_type="step.stop", index=0),
        sse("interaction.completed", event_type="interaction.completed",
            interaction={"id": "int_1", "status": status, "model": f"{model}-stub",
                         "usage": {"total_input_tokens": 15, "total_cached_tokens": 3, "total_output_tokens": 5,
                                   "total_thought_tokens": 2}}),
    ]


START = {"anthropic": anthropic_start, "openai": openai_start, "gemini": gemini_start}
DELTA = {"anthropic": anthropic_delta, "openai": openai_delta, "gemini": gemini_delta}


def started(provider, model, chunks):
    """開頭加上幾段文字，還沒有結束。"""
    return START[provider](model) + [DELTA[provider](chunk) for chunk in chunks]


def finished(provider, model, chunks, truncated=False):
    """完整的一次回答；truncated 為真時以「達到輸出上限」結束。"""
    if provider == "anthropic":
        return anthropic_events(chunks, "max_tokens" if truncated else "end_turn", model)
    if provider == "openai":
        end = openai_end(model, "incomplete", "max_output_tokens") if truncated else openai_end(model)
    else:
        end = gemini_end(model, "incomplete" if truncated else "completed")
    return started(provider, model, chunks) + end


def stream_error(provider, code, message):
    """串流中途的錯誤事件。"""
    if provider == "anthropic":
        return sse("error", type="error", error={"type": code, "message": message})
    if provider == "openai":
        return sse("error", type="error", code=code, message=message, param=None, sequence_number=5)
    return sse("error", event_type="error", error={"code": code, "message": message})


def http_error(provider, status, code, message="stub error", headers=None):
    """非 2xx 的回應。"""
    if provider == "anthropic":
        body = {"type": "error", "error": {"type": code, "message": message}}
    elif provider == "openai":
        body = {"error": {"message": message, "type": code, "param": None, "code": code}}
    else:
        body = {"error": {"message": message, "code": code}}
    return {"status": status, "headers": headers or {}, "body": json.dumps(body, ensure_ascii=False)}


def per_provider(**values):
    return values


# ---- 情境：respond 組出回應，expect 是預期的結果；值是 dict 且 key 為供應商時，各家不同 ----

ECHO = "Incorrect API key provided: {key}. Check it."

SCENARIOS = {
    "completed": {
        "operations": ["stream", "invoke"],
        "respond": lambda p, m, k: finished(p, m, TEXT),
        "expect": {"text": "".join(TEXT), "deltas": len(TEXT), "finish": "completed", "usage": USAGE},
    },
    "truncated": {
        "operations": ["stream", "invoke"],
        "respond": lambda p, m, k: finished(p, m, TEXT, truncated=True),
        "expect": {"text": "".join(TEXT), "finish": "maxOutputTokens", "usage": USAGE},
    },
    "context-window": {
        # 只有 Anthropic 分開回報這個結束原因
        "providers": ["anthropic"],
        "respond": lambda p, m, k: anthropic_events(TEXT, "model_context_window_exceeded", m),
        "expect": {"text": "".join(TEXT), "finish": "contextWindowExceeded"},
    },
    "invalid-key": {
        "respond": lambda p, m, k: http_error(
            p, 401, {"anthropic": "authentication_error", "openai": "invalid_api_key", "gemini": "authentication"}[p],
            ECHO.format(key=k)),
        "expect": {"text": "", "error": "invalidApiKey", "isRetryable": False},
    },
    "permission-denied": {
        "respond": lambda p, m, k: http_error(
            p, 403, {"anthropic": "permission_error", "openai": "forbidden", "gemini": "permission_denied"}[p]),
        "expect": {"error": "permissionDenied", "isRetryable": False},
    },
    "rate-limited": {
        "respond": lambda p, m, k: http_error(
            p, 429, {"anthropic": "rate_limit_error", "openai": "rate_limit_exceeded", "gemini": "rate_limit_exceeded"}[p],
            headers={"retry-after": "7"}),
        "expect": {"error": "rateLimited", "retryAfter": 7, "isRetryable": True},
    },
    "quota-exceeded": {
        "respond": lambda p, m, k: http_error(
            p, 402 if p == "anthropic" else 429,
            {"anthropic": "billing_error", "openai": "insufficient_quota", "gemini": "quota_exceeded"}[p]),
        "expect": {"error": "quotaExceeded", "isRetryable": False},
    },
    "overloaded": {
        "respond": lambda p, m, k: http_error(
            p, 529 if p == "anthropic" else 503,
            {"anthropic": "overloaded_error", "openai": "server_is_overloaded", "gemini": "service_unavailable"}[p]),
        "expect": {"error": "serviceUnavailable", "retryAfter": None, "isRetryable": True,
                   "status": per_provider(anthropic=529, openai=503, gemini=503)},
    },
    "key-in-http-error": {
        "respond": lambda p, m, k: http_error(
            p, 400, "invalid_request_error" if p != "gemini" else "invalid_request", ECHO.format(key=k)),
        "expect": {"error": "invalidRequest", "detail": ECHO.format(key="[REDACTED]"), "isRetryable": False},
    },
    "key-in-stream-error": {
        "operations": ["stream", "invoke"],
        "respond": lambda p, m, k: started(p, m, PARTIAL) + [stream_error(p, "verify_unknown", ECHO.format(key=k))],
        "expect": {"text": PARTIAL[0], "error": "invalidResponse", "isRetryable": False,
                   "detail": "Unrecognized stream error code verify_unknown: " + ECHO.format(key="[REDACTED]")},
    },
    "refused": {
        "respond": lambda p, m, k: {
            "anthropic": lambda: anthropic_events(PARTIAL, "refusal", m, {"type": "refusal", "category": "cyber"}),
            "openai": lambda: started(p, m, PARTIAL) + [
                sse("response.refusal.delta", type="response.refusal.delta", item_id="msg_1", output_index=0,
                    content_index=0, delta="我不能回答", sequence_number=3)] + openai_end(m),
            "gemini": lambda: started(p, m, PARTIAL) + [stream_error(p, "safety", "blocked")],
        }[p](),
        "expect": {"text": PARTIAL[0], "error": "refused", "isRetryable": False,
                   "detail": per_provider(anthropic="cyber", openai="我不能回答", gemini="safety")},
    },
    "overloaded-midway": {
        "respond": lambda p, m, k: started(p, m, PARTIAL) + [stream_error(
            p, {"anthropic": "overloaded_error", "openai": "server_error", "gemini": "api_error"}[p], "busy")],
        "expect": {"text": PARTIAL[0], "error": "serviceUnavailable", "isRetryable": True,
                   "status": per_provider(anthropic=529, openai=500, gemini=500)},
    },
    "disconnected": {
        # 先等到使用端收到文字才中斷，避免中斷的訊號比文字先到
        "operations": ["stream", "invoke"],
        "respond": lambda p, m, k: started(p, m, PARTIAL) + [("pause", 0.3), ("abort", "")],
        "expect": {"text": PARTIAL[0], "error": "transport", "isRetryable": True},
    },
    "ended-early": {
        "respond": lambda p, m, k: started(p, m, PARTIAL),
        "expect": {"text": PARTIAL[0], "error": "invalidResponse", "isRetryable": False},
    },
    "malformed": {
        "respond": lambda p, m, k: started(p, m, PARTIAL) + [("sse", "event: message_stop\ndata: {not json\n\n")],
        "expect": {"text": PARTIAL[0], "error": "invalidResponse", "isRetryable": False},
    },
    "cancelled": {
        "operations": ["cancel"],
        "respond": lambda p, m, k: started(p, m, PARTIAL) + [("hold", DELTA[p]("後續")[1])],
        "expect": {"error": "cancelled", "finish": None},
    },
    # 以下只給 lkai：streamed 等 lkai 印出第一段才送第二段，stalled 不再送任何資料
    "streamed": {
        "only": "lkai",
        "respond": lambda p, m, k: started(p, m, TEXT[:1]) + [("gate", "")] + finished(p, m, TEXT[1:])[len(START[p](m)):],
        "expect": {"text": "".join(TEXT), "finish": "completed"},
    },
    "stalled": {
        "only": "lkai",
        "respond": lambda p, m, k: started(p, m, PARTIAL) + [("hold", "")],
        "expect": {"text": PARTIAL[0], "error": "transport"},
    },
}


def expected(scenario, provider):
    """這個情境在這家供應商的預期結果。"""
    return {
        name: value[provider] if isinstance(value, dict) else value
        for name, value in SCENARIOS[scenario]["expect"].items()
    }


def providers_of(scenario):
    return SCENARIOS[scenario].get("providers", list(PROVIDERS))
