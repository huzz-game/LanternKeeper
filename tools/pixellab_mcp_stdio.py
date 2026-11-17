#!/usr/bin/env python3
"""Stdio-to-Streamable-HTTP MCP bridge for PixelLab.

Reads the API token from `.pixellab` at the repository root so that
`.agents/plugins/pixellab/mcp_config.json` never contains secrets.
"""

from __future__ import annotations

import json
import pathlib
import sys
import urllib.error
import urllib.request


MCP_URL = "https://api.pixellab.ai/mcp"
REPO_ROOT = pathlib.Path(__file__).resolve().parent.parent
TOKEN_FILE = REPO_ROOT / ".pixellab"


def load_token() -> str:
    if not TOKEN_FILE.exists():
        return ""
    return TOKEN_FILE.read_text(encoding="utf-8").strip()


def extract_json_messages(raw_bytes: bytes, content_type: str) -> list[str]:
    text = raw_bytes.decode("utf-8", errors="replace").strip()
    if not text:
        return []
    if "text/event-stream" in content_type or text.startswith("event:") or text.startswith("data:"):
        out: list[str] = []
        for line in text.splitlines():
            if line.startswith("data:"):
                payload = line[len("data:") :].strip()
                if payload:
                    try:
                        parsed = json.loads(payload)
                        out.append(json.dumps(parsed, separators=(",", ":")))
                    except json.JSONDecodeError:
                        pass
        return out
    try:
        parsed = json.loads(text)
        return [json.dumps(parsed, separators=(",", ":"))]
    except json.JSONDecodeError:
        return []


def main() -> None:
    token = load_token()
    session_id: str | None = None

    for raw_line in sys.stdin:
        line = raw_line.strip()
        if not line:
            continue
        try:
            msg = json.loads(line)
        except json.JSONDecodeError:
            continue

        is_notification = "id" not in msg
        headers = {
            "Authorization": f"Bearer {token}",
            "Content-Type": "application/json",
            "Accept": "application/json, text/event-stream",
            "User-Agent": "LanternKeeper-PixelLabStdioBridge/1.0",
        }
        if session_id:
            headers["Mcp-Session-Id"] = session_id

        req = urllib.request.Request(
            MCP_URL,
            data=line.encode("utf-8"),
            headers=headers,
            method="POST",
        )
        try:
            with urllib.request.urlopen(req, timeout=300) as resp:
                sid = resp.headers.get("Mcp-Session-Id") or resp.headers.get("mcp-session-id")
                if sid:
                    session_id = sid
                body = resp.read()
                if is_notification or not body:
                    continue
                ctype = resp.headers.get("Content-Type", "")
                for out_msg in extract_json_messages(body, ctype):
                    sys.stdout.write(out_msg + "\n")
                    sys.stdout.flush()
        except urllib.error.HTTPError as exc:
            if not is_notification:
                err_text = exc.read().decode("utf-8", errors="replace")
                err_resp = {
                    "jsonrpc": "2.0",
                    "id": msg.get("id"),
                    "error": {"code": -32000, "message": f"HTTP {exc.code}: {err_text}"},
                }
                sys.stdout.write(json.dumps(err_resp, separators=(",", ":")) + "\n")
                sys.stdout.flush()
        except Exception as exc:  # noqa: BLE001
            if not is_notification:
                err_resp = {
                    "jsonrpc": "2.0",
                    "id": msg.get("id"),
                    "error": {"code": -32000, "message": str(exc)},
                }
                sys.stdout.write(json.dumps(err_resp, separators=(",", ":")) + "\n")
                sys.stdout.flush()


if __name__ == "__main__":
    main()
