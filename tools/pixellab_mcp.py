#!/usr/bin/env python3
"""PixelLab MCP Streamable-HTTP client & asset downloader for DemoGame.

Reads the API token from `.pixellab` at the repository root and invokes
MCP tools or reads MCP resources on https://api.pixellab.ai/mcp.
"""

from __future__ import annotations

import argparse
import base64
import json
import pathlib
import re
import sys
import time
import urllib.error
import urllib.request
from typing import Any


MCP_URL = "https://api.pixellab.ai/mcp"
REPO_ROOT = pathlib.Path(__file__).resolve().parent.parent
TOKEN_FILE = REPO_ROOT / ".pixellab"

UUID_RE = re.compile(r"[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}", re.IGNORECASE)
URL_RE = re.compile(r"https://[^\s)\"'>]+")

ASSET_PACK_SPECS: list[dict[str, Any]] = [
    {
        "path": "entities/player/keeper_sprite.png",
        "tool": "create_image_pixen",
        "args": {
            "description": "dark fantasy lantern keeper knight in navy blue cloak holding a glowing golden lantern, centered full body pixel art RPG character sprite",
            "width": 32,
            "height": 32,
            "no_background": True,
            "view": "low top-down",
            "direction": "south",
            "outline": "single color black outline",
            "detail": "medium detail",
            "seed": 101,
        },
    },
    {
        "path": "entities/player/pyromancer_sprite.png",
        "tool": "create_image_pixen",
        "args": {
            "description": "dark fantasy cinder pyromancer monk in crimson ember robes holding a blazing fire lantern, centered full body pixel art RPG character sprite",
            "width": 32,
            "height": 32,
            "no_background": True,
            "view": "low top-down",
            "direction": "south",
            "outline": "single color black outline",
            "detail": "medium detail",
            "seed": 102,
        },
    },
    {
        "path": "entities/player/templar_sprite.png",
        "tool": "create_image_pixen",
        "args": {
            "description": "dark fantasy sanctuary templar paladin in silver and gold heavy armor holding a holy relic lantern, centered full body pixel art RPG character sprite",
            "width": 32,
            "height": 32,
            "no_background": True,
            "view": "low top-down",
            "direction": "south",
            "outline": "single color black outline",
            "detail": "medium detail",
            "seed": 103,
        },
    },
    {
        "path": "entities/enemies/slime/slime_sprite.png",
        "tool": "create_image_pixen",
        "args": {
            "description": "eldritch glowing toxic green abyssal slime monster with eerie eyes, centered dark fantasy pixel art enemy sprite",
            "width": 32,
            "height": 32,
            "no_background": True,
            "view": "low top-down",
            "direction": "south",
            "outline": "single color black outline",
            "detail": "medium detail",
            "seed": 201,
        },
    },
    {
        "path": "entities/enemies/shadow_bat/shadow_bat_sprite.png",
        "tool": "create_image_pixen",
        "args": {
            "description": "dark purple shadow vampire bat monster with spread wings and glowing violet eyes, centered pixel art enemy sprite",
            "width": 32,
            "height": 32,
            "no_background": True,
            "view": "low top-down",
            "direction": "south",
            "outline": "single color black outline",
            "detail": "medium detail",
            "seed": 202,
        },
    },
    {
        "path": "entities/enemies/gloom_wisp/gloom_wisp_sprite.png",
        "tool": "create_image_pixen",
        "args": {
            "description": "ghostly cyan blue lantern wisp spirit made of eerie soul fire with skull face, centered dark fantasy pixel art enemy sprite",
            "width": 32,
            "height": 32,
            "no_background": True,
            "view": "low top-down",
            "direction": "south",
            "outline": "single color black outline",
            "detail": "medium detail",
            "seed": 203,
        },
    },
    {
        "path": "entities/enemies/dusk_colossus/dusk_colossus_sprite.png",
        "tool": "create_image_pixen",
        "args": {
            "description": "massive dark obsidian stone colossus boss golem with glowing crimson runes and horned armor, centered dark fantasy pixel art boss sprite",
            "width": 48,
            "height": 48,
            "no_background": True,
            "view": "low top-down",
            "direction": "south",
            "outline": "single color black outline",
            "detail": "highly detailed",
            "seed": 204,
        },
    },
    {
        "path": "entities/projectiles/lantern_bolt/lantern_bolt_sprite.png",
        "tool": "create_image_pixen",
        "args": {
            "description": "glowing golden holy fire bolt energy arrow projectile pointing right, pixel art VFX sprite",
            "width": 20,
            "height": 20,
            "no_background": True,
            "view": "high top-down",
            "direction": "east",
            "outline": "single color black outline",
            "detail": "medium detail",
            "seed": 301,
        },
    },
    {
        "path": "weapons/cinder_orbit/cinder_blade_sprite.png",
        "tool": "create_image_pixen",
        "args": {
            "description": "blazing orange ember crescent fire blade dagger, dark fantasy pixel art weapon sprite",
            "width": 24,
            "height": 24,
            "no_background": True,
            "view": "high top-down",
            "outline": "single color black outline",
            "detail": "medium detail",
            "seed": 302,
        },
    },
    {
        "path": "entities/pickups/ember/ember_sprite.png",
        "tool": "create_image_pixen",
        "args": {
            "description": "glowing warm amber soul ember flame crystal gem shard, centered pixel art pickup icon",
            "width": 20,
            "height": 20,
            "no_background": True,
            "view": "high top-down",
            "outline": "single color black outline",
            "detail": "medium detail",
            "seed": 401,
        },
    },
    {
        "path": "entities/pickups/chest/relic_chest_sprite.png",
        "tool": "create_image_pixen",
        "args": {
            "description": "ornate dark iron and gold sanctuary relic treasure chest glowing with holy light, centered pixel art prop sprite",
            "width": 32,
            "height": 32,
            "no_background": True,
            "view": "low top-down",
            "direction": "south",
            "outline": "single color black outline",
            "detail": "highly detailed",
            "seed": 402,
        },
    },
    {
        "path": "stages/graveyard/graveyard_ground_tile.png",
        "tool": "create_image_pixen",
        "args": {
            "description": "dark slate cobblestone graveyard ground floor tile texture with subtle moss and cracks, top down pixel art background tile",
            "width": 64,
            "height": 64,
            "no_background": False,
            "view": "high top-down",
            "detail": "medium detail",
            "seed": 501,
        },
    },
    {
        "path": "stages/graveyard/tombstone_prop.png",
        "tool": "create_image_pixen",
        "args": {
            "description": "ancient weathered gothic stone tombstone monument with moss and carved cross, dark fantasy pixel art prop",
            "width": 48,
            "height": 48,
            "no_background": True,
            "view": "low top-down",
            "direction": "south",
            "outline": "single color black outline",
            "detail": "highly detailed",
            "seed": 502,
        },
    },
    {
        "path": "stages/abyssal_ruins/abyssal_ground_tile.png",
        "tool": "create_image_pixen",
        "args": {
            "description": "dark purple obsidian ancient ruins floor tile texture with faint arcane rune lines and stone cracks, top down pixel art background tile",
            "width": 64,
            "height": 64,
            "no_background": False,
            "view": "high top-down",
            "detail": "medium detail",
            "seed": 601,
        },
    },
    {
        "path": "stages/abyssal_ruins/obsidian_pillar_prop.png",
        "tool": "create_image_pixen",
        "args": {
            "description": "broken dark obsidian arcane obelisk pillar with glowing violet rune carvings, dark fantasy pixel art prop",
            "width": 48,
            "height": 48,
            "no_background": True,
            "view": "low top-down",
            "direction": "south",
            "outline": "single color black outline",
            "detail": "highly detailed",
            "seed": 602,
        },
    },
]


def load_token() -> str:
    if not TOKEN_FILE.exists():
        raise SystemExit(f"Error: token file not found at {TOKEN_FILE}")
    token = TOKEN_FILE.read_text(encoding="utf-8").strip()
    if not token:
        raise SystemExit(f"Error: token file {TOKEN_FILE} is empty")
    return token


def _parse_mcp_response(raw_bytes: bytes, content_type: str) -> Any:
    text = raw_bytes.decode("utf-8", errors="replace").strip()
    if "text/event-stream" in content_type or text.startswith("event:") or text.startswith("data:"):
        last_data = None
        for line in text.splitlines():
            if line.startswith("data:"):
                payload = line[len("data:") :].strip()
                if payload:
                    try:
                        last_data = json.loads(payload)
                    except json.JSONDecodeError:
                        pass
        if last_data is not None:
            return last_data
    return json.loads(text)


class PixelLabMCPClient:
    def __init__(self, token: str) -> None:
        self.token = token
        self.session_id: str | None = None
        self._req_id = 0

    def _post(self, method: str, params: dict[str, Any] | None = None, is_notification: bool = False) -> Any:
        headers = {
            "Authorization": f"Bearer {self.token}",
            "Content-Type": "application/json",
            "Accept": "application/json, text/event-stream",
            "User-Agent": "LanternKeeper-PixelLabClient/1.0",
        }
        if self.session_id:
            headers["Mcp-Session-Id"] = self.session_id

        body: dict[str, Any] = {
            "jsonrpc": "2.0",
            "method": method,
        }
        if params is not None:
            body["params"] = params
        if not is_notification:
            self._req_id += 1
            body["id"] = self._req_id

        req = urllib.request.Request(
            MCP_URL,
            data=json.dumps(body).encode("utf-8"),
            headers=headers,
            method="POST",
        )
        try:
            with urllib.request.urlopen(req, timeout=300) as resp:
                sid = resp.headers.get("Mcp-Session-Id") or resp.headers.get("mcp-session-id")
                if sid:
                    self.session_id = sid
                raw = resp.read()
                if is_notification or not raw:
                    return None
                ctype = resp.headers.get("Content-Type", "")
                return _parse_mcp_response(raw, ctype)
        except urllib.error.HTTPError as exc:
            err_body = exc.read().decode("utf-8", errors="replace")
            raise SystemExit(f"HTTP {exc.code} from PixelLab MCP: {err_body}") from exc

    def initialize(self) -> None:
        self._post(
            "initialize",
            {
                "protocolVersion": "2025-03-26",
                "capabilities": {},
                "clientInfo": {"name": "lantern-keeper-mcp", "version": "1.0.0"},
            },
        )
        self._post("notifications/initialized", is_notification=True)

    def call_tool(self, name: str, arguments: dict[str, Any]) -> Any:
        if not self.session_id:
            self.initialize()
        return self._post("tools/call", {"name": name, "arguments": arguments})

    def read_resource(self, uri: str) -> Any:
        if not self.session_id:
            self.initialize()
        return self._post("resources/read", {"uri": uri})


def extract_texts_and_images(resp: Any) -> tuple[list[str], list[bytes]]:
    texts: list[str] = []
    images: list[bytes] = []
    if not isinstance(resp, dict):
        return texts, images
    result = resp.get("result", resp)
    content = result.get("content") if isinstance(result, dict) else None
    if isinstance(content, list):
        for item in content:
            if not isinstance(item, dict):
                continue
            itype = item.get("type")
            if itype == "text":
                texts.append(item.get("text", ""))
            elif itype == "image":
                b64 = item.get("data", "")
                if b64:
                    images.append(base64.b64decode(b64))
    return texts, images


def print_mcp_result(resp: Any, save_images_dir: pathlib.Path | None = None) -> None:
    if not isinstance(resp, dict):
        print(json.dumps(resp, ensure_ascii=False, indent=2))
        return
    if "error" in resp:
        print(json.dumps(resp["error"], ensure_ascii=False, indent=2), file=sys.stderr)
        raise SystemExit(1)
    texts, images = extract_texts_and_images(resp)
    for t in texts:
        print(t)
    for idx, img_bytes in enumerate(images, start=1):
        if save_images_dir is not None:
            save_images_dir.mkdir(parents=True, exist_ok=True)
            out_file = save_images_dir / f"inline_{idx}.png"
            out_file.write_bytes(img_bytes)
            print(f"[Saved inline image -> {out_file}]")
        else:
            print(f"[Inline image #{idx} ({len(img_bytes)} bytes)]")


def download_file(url: str, output_path: pathlib.Path, token: str | None = None) -> None:
    headers = {"User-Agent": "LanternKeeper-PixelLabClient/1.0"}
    if token and "api.pixellab.ai" in url:
        headers["Authorization"] = f"Bearer {token}"
    req = urllib.request.Request(url, headers=headers, method="GET")
    with urllib.request.urlopen(req, timeout=180) as resp:
        data = resp.read()
    output_path.parent.mkdir(parents=True, exist_ok=True)
    output_path.write_bytes(data)
    print(f"Downloaded {len(data)} bytes -> {output_path}")


def generate_asset_pack(client: PixelLabMCPClient, force: bool = False) -> None:
    pending: dict[str, dict[str, Any]] = {}
    manifest_records: list[dict[str, Any]] = []

    for spec in ASSET_PACK_SPECS:
        rel_path = spec["path"]
        out_path = REPO_ROOT / rel_path
        if out_path.exists() and not force:
            print(f"[SKIP] {rel_path} already exists")
            continue

        resp = client.call_tool(spec["tool"], spec["args"])
        texts, _ = extract_texts_and_images(resp)
        joined = "\n".join(texts)
        m = UUID_RE.search(joined)
        if not m:
            print(f"[ERROR] Failed to queue {rel_path}:\n{joined}", file=sys.stderr)
            continue
        job_id = m.group(0)
        print(f"[QUEUED] {rel_path} -> job_id={job_id}")
        pending[rel_path] = {
            "job_id": job_id,
            "out_path": out_path,
            "spec": spec,
        }

    deadline = time.time() + 420.0
    while pending and time.time() < deadline:
        client.call_tool("wait_for_jobs", {"timeout_seconds": 30, "min_finished": 1})
        completed_keys: list[str] = []
        for rel_path, info in pending.items():
            job_id = info["job_id"]
            out_path: pathlib.Path = info["out_path"]
            resp = client.call_tool("get_image", {"job_id": job_id})
            texts, images = extract_texts_and_images(resp)
            joined = "\n".join(texts)

            if images:
                out_path.parent.mkdir(parents=True, exist_ok=True)
                out_path.write_bytes(images[0])
                print(f"[DONE-INLINE] {rel_path} ({len(images[0])} bytes) [job {job_id}]")
                completed_keys.append(rel_path)
                manifest_records.append({"path": rel_path, "job_id": job_id})
                continue

            urls = [u for u in URL_RE.findall(joined) if "pixellab" in u or u.endswith(".png")]
            if urls and ("✅" in joined or "completed" in joined.lower() or "download" in joined.lower()):
                download_file(urls[0], out_path, client.token)
                print(f"[DONE-URL] {rel_path} [job {job_id}]")
                completed_keys.append(rel_path)
                manifest_records.append({"path": rel_path, "job_id": job_id})
                continue

            if "❌" in joined or "failed" in joined.lower():
                print(f"[FAILED] {rel_path} [job {job_id}]: {joined}", file=sys.stderr)
                completed_keys.append(rel_path)

        for k in completed_keys:
            pending.pop(k, None)

        if pending:
            print(f"[WAITING] {len(pending)} jobs still running...")
            time.sleep(2.0)

    if pending:
        print(f"[TIMEOUT] Still pending: {list(pending.keys())}", file=sys.stderr)
        raise SystemExit(1)

    print(f"All requested assets generated! Total new files: {len(manifest_records)}")


def main() -> None:
    parser = argparse.ArgumentParser(description="PixelLab MCP helper CLI")
    sub = parser.add_subparsers(dest="cmd", required=True)

    p_call = sub.add_parser("call", help="Call a PixelLab MCP tool")
    p_call.add_argument("tool", help="Tool name (e.g. get_balance, create_character)")
    p_call.add_argument("args_json", nargs="?", default="{}", help="JSON object of tool arguments")
    p_call.add_argument("--save-images", type=pathlib.Path, default=None, help="Directory to save inline images")

    p_res = sub.add_parser("resource", help="Read a PixelLab MCP resource URI")
    p_res.add_argument("uri", help="Resource URI (e.g. pixellab://docs/godot/wang-tilesets)")

    p_dl = sub.add_parser("download", help="Download an asset URL to a file")
    p_dl.add_argument("url", help="URL to download")
    p_dl.add_argument("output", type=pathlib.Path, help="Output file path")

    p_gen = sub.add_parser("generate-pack", help="Generate and download the DemoGame pixel art asset pack")
    p_gen.add_argument("--force", action="store_true", help="Regenerate even if files already exist")

    args = parser.parse_args()
    token = load_token()

    if args.cmd == "call":
        try:
            tool_args = json.loads(args.args_json)
        except json.JSONDecodeError as exc:
            raise SystemExit(f"Invalid JSON for args_json: {exc}") from exc
        client = PixelLabMCPClient(token)
        resp = client.call_tool(args.tool, tool_args)
        print_mcp_result(resp, args.save_images)
    elif args.cmd == "resource":
        client = PixelLabMCPClient(token)
        resp = client.read_resource(args.uri)
        print(json.dumps(resp, ensure_ascii=False, indent=2))
    elif args.cmd == "download":
        download_file(args.url, args.output, token)
    elif args.cmd == "generate-pack":
        client = PixelLabMCPClient(token)
        generate_asset_pack(client, force=args.force)


if __name__ == "__main__":
    main()
