#!/usr/bin/env python3
"""Tiny Home Assistant websocket client, run INSIDE the homeassistant container (it has aiohttp).

Protocol (stdin): line 1 = long-lived access token; the rest = a JSON list of websocket messages, e.g.
  [{"type":"lovelace/config","url_path":"krynet-hub"}]
Output (stdout): one JSON object per message: {"success":…, "result":…, "error":…} on its own line.
The token comes over stdin, never an environment variable or argument, so it is not visible in a process list.
Installed into the container's /tmp by scripts/ha-helper.sh (the container's /tmp does not survive a recreate).
"""
import asyncio, json, sys
import aiohttp

raw = sys.stdin.read()
token, _, body = raw.partition("\n")
msgs = json.loads(body)

async def main():
    async with aiohttp.ClientSession() as s, s.ws_connect("http://localhost:8123/api/websocket", max_msg_size=0) as ws:
        await ws.receive_json()
        await ws.send_json({"type": "auth", "access_token": token.strip()})
        a = await ws.receive_json()
        if a.get("type") != "auth_ok":
            print(json.dumps({"success": False, "error": "auth failed"})); sys.exit(2)
        for i, m in enumerate(msgs, 1):
            m = dict(m); m["id"] = i
            await ws.send_json(m)
            r = await ws.receive_json()
            print(json.dumps({"success": r.get("success"), "result": r.get("result"), "error": r.get("error")}))

asyncio.run(main())
