#!/usr/bin/env python3
"""Send a prompt to Zhipu's GLM chat-completions API and print the answer.

The user prompt is read from stdin and the model's answer is written to
stdout. All configuration comes from the environment so that the API key
never appears in process arguments or in the saved report.
"""

import argparse
import json
import os
import sys
import urllib.error
import urllib.parse
import urllib.request

DEFAULT_API_BASE = "https://open.bigmodel.cn/api/paas/v4/chat/completions"
DEFAULT_MODEL = "glm-4-flash"
DEFAULT_TIMEOUT = 60.0
MAX_RESPONSE_BYTES = 8 * 1024 * 1024

EXIT_CONFIG = 2
EXIT_NETWORK = 3
EXIT_RESPONSE = 4


class ConfigError(Exception):
    pass


def warn(message):
    print(f"glm_client: {message}", file=sys.stderr)


def read_timeout():
    raw = os.environ.get("GLM_TIMEOUT", "").strip()
    if not raw:
        return DEFAULT_TIMEOUT
    try:
        timeout = float(raw)
    except ValueError:
        warn(f"ignoring invalid GLM_TIMEOUT={raw!r}; using {DEFAULT_TIMEOUT:g}s")
        return DEFAULT_TIMEOUT
    if timeout <= 0:
        warn(f"ignoring non-positive GLM_TIMEOUT={raw!r}; using {DEFAULT_TIMEOUT:g}s")
        return DEFAULT_TIMEOUT
    return timeout


def validate_api_base(url):
    parsed = urllib.parse.urlsplit(url)
    if not parsed.scheme or not parsed.netloc:
        raise ConfigError(f"GLM_API_BASE is not a valid URL: {url!r}")
    if parsed.username is not None or parsed.password is not None:
        raise ConfigError("GLM_API_BASE must not contain a username or password")
    if parsed.scheme == "https":
        return url
    if parsed.scheme == "http" and parsed.hostname in {"localhost", "127.0.0.1", "::1"}:
        return url
    raise ConfigError(
        "GLM_API_BASE must use https:// (http:// is only allowed for localhost)"
    )


def api_error_message(exc):
    try:
        raw = exc.read(MAX_RESPONSE_BYTES)
    except Exception:
        return ""
    try:
        payload = json.loads(raw.decode("utf-8", "replace"))
    except ValueError:
        return ""
    if not isinstance(payload, dict):
        return ""
    error = payload.get("error")
    if isinstance(error, dict):
        message = error.get("message")
        if isinstance(message, str):
            return message.strip()
    if isinstance(error, str):
        return error.strip()
    return ""


def http_hint(status):
    if status in (401, 403):
        return "检查 GLM_API_KEY 是否正确，以及账号是否已开通该模型。"
    if status == 404:
        return "检查 GLM_API_BASE 与 GLM_MODEL 是否正确。"
    if status == 429:
        return "请求过于频繁或额度用尽，请稍后重试。"
    if status >= 500:
        return "服务端错误，请稍后重试。"
    return ""


def main():
    parser = argparse.ArgumentParser(
        description="Send the prompt on stdin to GLM and print the answer.",
    )
    parser.add_argument("--system", required=True, help="system prompt")
    args = parser.parse_args()

    api_key = os.environ.get("GLM_API_KEY", "").strip()
    if not api_key:
        warn("GLM_API_KEY is not set; set it with `set -Ux GLM_API_KEY <key>`")
        return EXIT_CONFIG

    model = os.environ.get("GLM_MODEL", "").strip() or DEFAULT_MODEL
    try:
        api_base = validate_api_base(
            os.environ.get("GLM_API_BASE", "").strip() or DEFAULT_API_BASE
        )
    except ConfigError as exc:
        warn(str(exc))
        return EXIT_CONFIG
    timeout = read_timeout()

    user_prompt = sys.stdin.buffer.read().decode("utf-8", "replace")

    body = {
        "model": model,
        "messages": [
            {"role": "system", "content": args.system},
            {"role": "user", "content": user_prompt},
        ],
        "stream": False,
    }
    request = urllib.request.Request(
        api_base,
        data=json.dumps(body, ensure_ascii=False).encode("utf-8"),
        headers={
            "Authorization": f"Bearer {api_key}",
            "Content-Type": "application/json; charset=utf-8",
            "Accept": "application/json",
        },
        method="POST",
    )

    try:
        with urllib.request.urlopen(request, timeout=timeout) as response:
            raw = response.read(MAX_RESPONSE_BYTES + 1)
    except urllib.error.HTTPError as exc:
        message = api_error_message(exc)
        detail = f": {message}" if message else ""
        hint = http_hint(exc.code)
        suffix = f" {hint}" if hint else ""
        warn(f"HTTP {exc.code}{detail}.{suffix}")
        return EXIT_NETWORK
    except urllib.error.URLError as exc:
        warn(f"network error: {exc.reason}")
        return EXIT_NETWORK
    except TimeoutError:
        warn(f"request timed out after {timeout:g}s")
        return EXIT_NETWORK
    except OSError as exc:
        warn(f"network error: {exc}")
        return EXIT_NETWORK

    if len(raw) > MAX_RESPONSE_BYTES:
        warn(f"response exceeds {MAX_RESPONSE_BYTES} bytes")
        return EXIT_RESPONSE

    try:
        payload = json.loads(raw.decode("utf-8"))
    except ValueError as exc:
        warn(f"could not parse response as JSON: {exc}")
        return EXIT_RESPONSE

    try:
        content = payload["choices"][0]["message"]["content"]
    except (KeyError, IndexError, TypeError):
        warn("unexpected response shape (no choices[0].message.content)")
        return EXIT_RESPONSE

    if not isinstance(content, str) or not content.strip():
        warn("the model returned an empty answer")
        return EXIT_RESPONSE

    out = sys.stdout.buffer
    out.write(content.encode("utf-8"))
    if not content.endswith("\n"):
        out.write(b"\n")
    out.flush()
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except KeyboardInterrupt:
        sys.exit(130)
    except BrokenPipeError:
        os._exit(0)
