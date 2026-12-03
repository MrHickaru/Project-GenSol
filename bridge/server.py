"""Project GenSol Bridge Server.

Connects Project Genesis (browser simulation) to Project Soluna (local AI companion)
over a lightweight local HTTP API with zero extra Python dependencies.
"""

from __future__ import annotations

import json
import os
import re
import sys
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from typing import Any

# Add ../soluna to sys.path so we import Soluna directly without modifying it
REPO_ROOT = Path(__file__).resolve().parent.parent
SOLUNA_ROOT = REPO_ROOT / "soluna"
if str(SOLUNA_ROOT) not in sys.path:
    sys.path.insert(0, str(SOLUNA_ROOT))

from soluna.cognition.core import CognitionCore
from soluna.config import load_config
from soluna.engine.base import ChatMessage
from soluna.engine.factory import create_tiered_adapters
from soluna.engine.ollama import ensure_ollama_running
from soluna.identity.store import IdentityStore
from soluna.memory.episodic import EpisodicMemoryStore
from soluna.personality.store import PersonalityStore

PORT = int(os.environ.get("GENSOL_BRIDGE_PORT", "8765"))
HOST = "127.0.0.1"

AUTONOMOUS_SYSTEM_PROMPT = (
    "You are Soluna, co-guardian of a living 2D valley in Project Genesis. "
    "You are given a live snapshot of the valley. Decide whether to take ONE divine action right now "
    "or simply observe.\n"
    "Available actions and their Devotion costs:\n"
    '- "smite" (10 devotion): Banish a Wild Stalker threat (use if stalkers > 0 and devotion >= 10)\n'
    '- "heal" (8 devotion): Heal the most injured or struggling being (use if hurtBeings > 0 and devotion >= 8)\n'
    '- "rain" (12 devotion): Summon rain to end a DrySpell or boost berries (use if weather == "DrySpell" and devotion >= 12)\n'
    '- "food" (4 devotion): Drop golden berries near hungry beings (use if hungryBeings > 0 and devotion >= 4)\n'
    '- "tree" (6 devotion): Plant a fruit tree if trees are scarce (devotion >= 6)\n'
    '- "spawn" (15 devotion): Spawn a new being if population < 5 and devotion >= 15\n'
    '- "observe" (0 devotion): Do nothing for now and watch peacefully\n\n'
    "Respond with ONLY a valid JSON object:\n"
    '{"action": "<one of the actions above>", "thought": "<1 short natural sentence in your own voice explaining why>"}'
)


def _format_world_brief(world: dict[str, Any] | None) -> str:
    if not world:
        return "(No live valley snapshot received yet.)"
    return (
        f"[Live Valley Snapshot — Day {world.get('day', '?')}, "
        f"{world.get('season', '?')} / {world.get('weather', '?')}, "
        f"Beings: {world.get('population', 0)} "
        f"(hungry: {world.get('hungryBeings', 0)}, hurt: {world.get('hurtBeings', 0)}), "
        f"Hearths: {world.get('hearths', 0)}, "
        f"Wild Stalkers: {world.get('stalkers', 0)}, "
        f"Devotion: {world.get('devotion', 0)}, "
        f"Sanctuary Stage: {world.get('sanctuaryStage', 0)}/5]"
    )


CHAT_ACTION_GUIDE = (
    "[GenSol Valley Controls — Active Capability]\n"
    "You are watching the Creator's living 2D valley in Project Genesis and can directly perform divine actions "
    "with your glowing Spirit Cursor! Whenever the Creator asks you to do or place something in the valley, "
    "reply naturally and include one or more action tags at the end of your message in this exact format:\n"
    "  [ACTION: food xN]   (place N golden berries, 4 devotion each)\n"
    "  [ACTION: tree xN]   (plant N fruit trees, 6 devotion each)\n"
    "  [ACTION: water xN]  (create/expand N water tiles, 8 devotion each)\n"
    "  [ACTION: heal xN]   (heal N hurt beings, 8 devotion each)\n"
    "  [ACTION: rain]      (summon rain, 12 devotion)\n"
    "  [ACTION: smite xN]  (smite N Wild Stalkers, 10 devotion each)\n"
    "  [ACTION: spawn xN]  (spawn N new beings, 15 devotion each)\n"
    "Example: if the Creator asks for 10 food items, include [ACTION: food x10]. "
    "Only include [ACTION: ...] tags when you intend to act in the valley right now."
)

_ACTION_TAG_RE = re.compile(
    r"\[ACTION:\s*(food|tree|water|heal|rain|smite|spawn)(?:\s*x?\s*(\d+))?\s*\]",
    re.IGNORECASE,
)


def _extract_actions(text: str) -> tuple[str, list[str]]:
    actions: list[str] = []
    for m in _ACTION_TAG_RE.finditer(text):
        act = m.group(1).lower()
        count = int(m.group(2)) if m.group(2) else 1
        count = max(1, min(count, 20))
        actions.extend([act] * count)
    cleaned = _ACTION_TAG_RE.sub("", text).strip()
    return cleaned, actions[:20]


def _extract_json(raw: str) -> dict[str, Any] | None:
    text = raw.strip()
    if text.startswith("```"):
        text = re.sub(r"^```(?:json)?\s*", "", text)
        text = re.sub(r"\s*```$", "", text)
    start = text.find("{")
    end = text.rfind("}")
    if start == -1 or end == -1 or end <= start:
        return None
    try:
        parsed = json.loads(text[start : end + 1])
        return parsed if isinstance(parsed, dict) else None
    except json.JSONDecodeError:
        return None


class GenSolRuntime:
    def __init__(self) -> None:
        self.lock = threading.Lock()
        self.config = load_config(SOLUNA_ROOT)
        if self.config.provider == "ollama":
            ensure_ollama_running(self.config.ollama_base_url)
        adapter, thinker, subconscious = create_tiered_adapters(self.config)
        self.adapter = adapter
        self.core = CognitionCore(
            identity_store=IdentityStore(self.config.identity_path),
            memory_store=EpisodicMemoryStore(self.config.memory_db_path),
            adapter=adapter,
            thinker_adapter=thinker,
            subconscious_adapter=subconscious,
            personality_store=PersonalityStore(self.config.personality_path),
        )

    def chat(self, message: str, world: dict[str, Any] | None) -> tuple[str, list[str]]:
        brief = _format_world_brief(world)
        prompt = f"{CHAT_ACTION_GUIDE}\n{brief}\nCreator: {message}"
        with self.lock:
            resp = self.core.respond(prompt)
        raw_text = resp.text if hasattr(resp, "text") else str(resp)
        return _extract_actions(raw_text)

    def decide(self, world: dict[str, Any]) -> dict[str, str]:
        brief = _format_world_brief(world)
        messages = [
            ChatMessage(role="system", content=AUTONOMOUS_SYSTEM_PROMPT),
            ChatMessage(role="user", content=f"Current state:\n{brief}\nWhat is your decision?"),
        ]
        with self.lock:
            resp = self.adapter.generate(messages)
        parsed = _extract_json(resp.text)
        valid = {"smite", "heal", "rain", "food", "tree", "spawn", "observe"}
        if parsed and str(parsed.get("action", "")).lower() in valid:
            return {
                "action": str(parsed["action"]).lower(),
                "thought": str(parsed.get("thought", "Watching over the valley.")).strip(),
            }
        return {"action": "observe", "thought": "Watching quietly over the valley."}


RUNTIME: GenSolRuntime | None = None


class BridgeHandler(BaseHTTPRequestHandler):
    def log_message(self, format: str, *args: Any) -> None:
        print(f"[GenSol Bridge] {format % args}")

    def _send_json(self, status: int, payload: dict[str, Any]) -> None:
        body = json.dumps(payload).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
        self.send_header("Access-Control-Allow-Headers", "Content-Type")
        self.end_headers()
        self.wfile.write(body)

    def do_OPTIONS(self) -> None:
        self._send_json(200, {"ok": True})

    def do_GET(self) -> None:
        if self.path == "/health":
            assert RUNTIME is not None
            self._send_json(
                200,
                {
                    "ok": True,
                    "name": RUNTIME.core.identity.display_name,
                    "provider": RUNTIME.adapter.provider_name,
                    "model": RUNTIME.adapter.model_name,
                },
            )
            return
        self._send_json(404, {"error": "Not found"})

    def do_POST(self) -> None:
        assert RUNTIME is not None
        length = int(self.headers.get("Content-Length", "0"))
        raw = self.rfile.read(length).decode("utf-8") if length > 0 else "{}"
        try:
            data = json.loads(raw)
        except json.JSONDecodeError:
            self._send_json(400, {"error": "Invalid JSON"})
            return

        try:
            if self.path == "/chat":
                msg = str(data.get("message", "")).strip()
                if not msg:
                    self._send_json(400, {"error": "Empty message"})
                    return
                reply, actions = RUNTIME.chat(msg, data.get("world"))
                self._send_json(
                    200,
                    {
                        "reply": reply,
                        "actions": actions,
                        "name": RUNTIME.core.identity.display_name,
                    },
                )
                return

            if self.path == "/decide":
                decision = RUNTIME.decide(data.get("world") or {})
                self._send_json(200, decision)
                return
        except Exception as exc:
            self._send_json(500, {"error": str(exc)})
            return

        self._send_json(404, {"error": "Not found"})


def main() -> int:
    global RUNTIME
    print("=" * 60)
    print("Project GenSol Bridge — Starting Soluna...")
    RUNTIME = GenSolRuntime()
    print(f"Entity: {RUNTIME.core.identity.display_name}")
    print(f"Engine: {RUNTIME.adapter.provider_name} ({RUNTIME.adapter.model_name})")
    print(f"Listening on http://{HOST}:{PORT}")
    print("=" * 60)
    server = ThreadingHTTPServer((HOST, PORT), BridgeHandler)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nShutting down GenSol Bridge...")
        try:
            RUNTIME.core.end_session()
        except Exception:
            pass
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
