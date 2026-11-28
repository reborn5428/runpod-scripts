"""把 `rclone authorize "drive"` 印出來的內容轉成 rclone.conf 需要的 token。

舊版 rclone 印出 {"access_token": ...} 這種 JSON；
新版可能印出一串 base64 編碼文字，解開後是 {"token": "{...}"}。
兩種都接受，成功就把 token JSON 印到標準輸出，失敗回傳 1。
"""
import base64
import json
import sys


def is_token(text):
    try:
        data = json.loads(text)
    except (ValueError, TypeError):
        return False
    return isinstance(data, dict) and ("access_token" in data or "refresh_token" in data)


def extract(raw):
    raw = raw.strip().strip("'\"")
    candidates = [raw]
    try:
        padded = raw + "=" * (-len(raw) % 4)
        candidates.append(base64.b64decode(padded).decode("utf-8"))
    except (ValueError, UnicodeDecodeError):
        pass
    for text in candidates:
        if is_token(text):
            return text
        try:
            inner = json.loads(text).get("token", "")
        except (ValueError, AttributeError):
            continue
        if is_token(inner):
            return inner
    return None


if __name__ == "__main__":
    token = extract(sys.stdin.read())
    if token is None:
        sys.exit(1)
    print(json.dumps(json.loads(token), separators=(",", ":")))
