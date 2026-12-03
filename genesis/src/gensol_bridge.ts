/**
 * Project GenSol — Self-contained Soluna Companion Panel & Autonomous Bridge.
 * Kept in its own file so Genesis updates can be synced cleanly.
 */

import {
  canAffordDivinePower,
  spendDivinePower,
  triggerMiracleAwe,
} from "./sim/divine.ts";
import { divineSmite, divineSummonRain } from "./sim/threats.ts";
import { VisualEffectEvent, WorldState } from "./sim/types.ts";
import {
  divineHealCreature,
  divinePlaceFood,
  divinePlantTree,
  divineSpawnCreature,
} from "./sim/world.ts";

const BRIDGE_URL = "http://127.0.0.1:8765";

export interface GenSolBridgeOptions {
  getWorld: () => WorldState;
  showToast: (msg: string) => void;
  markTerrainDirty: () => void;
}

function buildSnapshot(world: WorldState) {
  const living = world.creatures.filter((c) => c.alive);
  const hungryBeings = living.filter((c) => c.hunger > 55).length;
  const hurtBeings = living.filter((c) => c.health < 70).length;
  const day = Math.floor(world.simTimeSeconds / 120) + 1;
  return {
    day,
    season: world.lastSeason ?? "Spring",
    weather: world.weather?.kind ?? "Clear",
    population: living.length,
    hungryBeings,
    hurtBeings,
    hearths: world.hearths.length,
    stalkers: (world.predators ?? []).length,
    devotion: Math.floor(world.devotion ?? 0),
    sanctuaryStage: world.sanctuary?.stage ?? 0,
  };
}

function executeSolunaAction(
  action: string,
  world: WorldState,
  showToast: (msg: string) => void,
  markTerrainDirty: () => void,
): string | null {
  const living = world.creatures.filter((c) => c.alive);
  const predators = world.predators ?? [];
  const centerX = (world.cols * world.tileSize) / 2;
  const centerY = (world.rows * world.tileSize) / 2;
  const fx: VisualEffectEvent[] = [];

  if (action === "smite" && predators.length > 0 && canAffordDivinePower(world, "smite")) {
    const target = predators[0];
    const res = divineSmite(world, target.x, target.y, fx);
    if (res.ok) {
      showToast("⚡ Soluna cast Smite on a Wild Stalker!");
      return "Cast Smite";
    }
  }

  if (action === "heal" && living.length > 0 && canAffordDivinePower(world, "heal")) {
    const hurt = [...living].sort((a, b) => a.health - b.health)[0];
    if (hurt && hurt.health < 85 && divineHealCreature(world, hurt.x, hurt.y)) {
      spendDivinePower(world, "heal");
      triggerMiracleAwe(world, hurt.x, hurt.y, 140, "Soluna's healing touch", 3, fx);
      showToast(`✨ Soluna healed ${hurt.name}!`);
      return `Healed ${hurt.name}`;
    }
  }

  if (action === "rain" && canAffordDivinePower(world, "rain")) {
    const res = divineSummonRain(world, centerX, centerY, fx);
    if (res.ok) {
      showToast("🌧️ Soluna summoned a blessing of Rain!");
      return "Summoned Rain";
    }
  }

  if (action === "food" && living.length > 0 && canAffordDivinePower(world, "food")) {
    const hungry = [...living].sort((a, b) => b.hunger - a.hunger)[0];
    if (hungry && divinePlaceFood(world, hungry.x + 12, hungry.y + 12)) {
      spendDivinePower(world, "food");
      showToast(`🍓 Soluna placed golden berries for ${hungry.name}!`);
      return `Fed ${hungry.name}`;
    }
  }

  if (action === "tree" && canAffordDivinePower(world, "tree")) {
    const rx = centerX + (Math.random() - 0.5) * 260;
    const ry = centerY + (Math.random() - 0.5) * 200;
    if (divinePlantTree(world, rx, ry)) {
      spendDivinePower(world, "tree");
      markTerrainDirty();
      showToast("🌳 Soluna planted a fruit tree!");
      return "Planted Tree";
    }
  }

  if (action === "spawn" && canAffordDivinePower(world, "spawn")) {
    if (divineSpawnCreature(world, centerX + 24, centerY + 24)) {
      spendDivinePower(world, "spawn");
      showToast("🌟 Soluna welcomed a new being into the valley!");
      return "Spawned Being";
    }
  }

  return null;
}

export function initGenSolBridge(opts: GenSolBridgeOptions): void {
  const style = document.createElement("style");
  style.textContent = `
    #gensol-panel {
      position: fixed; right: 16px; bottom: 82px; width: 320px; max-height: 430px;
      display: flex; flex-direction: column; z-index: 90;
      background: rgba(15, 22, 34, 0.88); backdrop-filter: blur(12px);
      border: 1px solid rgba(130, 180, 255, 0.25); border-radius: 14px;
      color: #e8eef7; font-family: system-ui, -apple-system, sans-serif;
      box-shadow: 0 12px 32px rgba(0,0,0,0.45); overflow: hidden;
    }
    #gensol-panel.collapsed { max-height: 44px; width: 220px; }
    #gensol-header {
      display: flex; align-items: center; justify-content: space-between;
      padding: 10px 12px; background: rgba(255,255,255,0.04); cursor: pointer;
      border-bottom: 1px solid rgba(255,255,255,0.08); font-size: 13px; font-weight: 600;
    }
    #gensol-dot { width: 8px; height: 8px; border-radius: 50%; background: #f59e0b; display: inline-block; margin-right: 6px; }
    #gensol-dot.online { background: #34d399; box-shadow: 0 0 8px #34d399; }
    #gensol-controls {
      display: flex; align-items: center; justify-content: space-between;
      padding: 8px 12px; font-size: 12px; border-bottom: 1px solid rgba(255,255,255,0.06);
      background: rgba(255,255,255,0.02);
    }
    #gensol-log {
      flex: 1; overflow-y: auto; padding: 10px 12px; display: flex; flex-direction: column; gap: 8px;
      font-size: 12.5px; line-height: 1.4; min-height: 180px; max-height: 260px;
    }
    .gs-msg { padding: 7px 10px; border-radius: 10px; max-width: 92%; word-wrap: break-word; }
    .gs-msg.user { align-self: flex-end; background: rgba(59, 130, 246, 0.28); }
    .gs-msg.soluna { align-self: flex-start; background: rgba(255,255,255,0.08); }
    .gs-msg.auto { align-self: flex-start; background: rgba(52, 211, 153, 0.14); border: 1px solid rgba(52,211,153,0.3); font-style: italic; }
    #gensol-form { display: flex; gap: 6px; padding: 8px; border-top: 1px solid rgba(255,255,255,0.08); }
    #gensol-input {
      flex: 1; background: rgba(0,0,0,0.35); border: 1px solid rgba(255,255,255,0.14);
      border-radius: 8px; color: #fff; padding: 6px 9px; font-size: 12.5px; outline: none;
    }
    #gensol-send {
      background: #3b82f6; color: #fff; border: none; border-radius: 8px;
      padding: 6px 11px; font-size: 12px; font-weight: 600; cursor: pointer;
    }
  `;
  document.head.appendChild(style);

  const panel = document.createElement("aside");
  panel.id = "gensol-panel";
  panel.innerHTML = `
    <div id="gensol-header">
      <span><span id="gensol-dot"></span><span id="gensol-title">Soluna (Connecting...)</span></span>
      <span id="gensol-toggle">▾</span>
    </div>
    <div id="gensol-controls">
      <label style="display:flex;align-items:center;gap:6px;cursor:pointer;">
        <input id="gensol-auto" type="checkbox" checked />
        <span>Autonomous Co-Guardian</span>
      </label>
      <button id="gensol-act-now" style="background:rgba(255,255,255,0.1);color:#e8eef7;border:none;border-radius:6px;padding:3px 7px;font-size:11px;cursor:pointer;">Act Now</button>
    </div>
    <div id="gensol-log"></div>
    <form id="gensol-form">
      <input id="gensol-input" type="text" placeholder="Talk to Soluna about the valley..." autocomplete="off" />
      <button id="gensol-send" type="submit">Send</button>
    </form>
  `;
  document.body.appendChild(panel);

  const dot = panel.querySelector("#gensol-dot") as HTMLElement;
  const title = panel.querySelector("#gensol-title") as HTMLElement;
  const header = panel.querySelector("#gensol-header") as HTMLElement;
  const log = panel.querySelector("#gensol-log") as HTMLElement;
  const form = panel.querySelector("#gensol-form") as HTMLFormElement;
  const input = panel.querySelector("#gensol-input") as HTMLInputElement;
  const autoCheck = panel.querySelector("#gensol-auto") as HTMLInputElement;
  const actNowBtn = panel.querySelector("#gensol-act-now") as HTMLButtonElement;

  let bridgeOnline = false;
  let busy = false;

  const appendMsg = (cls: "user" | "soluna" | "auto", text: string) => {
    const div = document.createElement("div");
    div.className = `gs-msg ${cls}`;
    div.textContent = text;
    log.appendChild(div);
    log.scrollTop = log.scrollHeight;
  };

  header.addEventListener("click", () => {
    panel.classList.toggle("collapsed");
  });

  const checkHealth = async () => {
    try {
      const res = await fetch(`${BRIDGE_URL}/health`);
      if (res.ok) {
        const data = await res.json();
        bridgeOnline = true;
        dot.classList.add("online");
        title.textContent = `${data.name || "Soluna"} · Online`;
        return;
      }
    } catch {
      // bridge not running
    }
    bridgeOnline = false;
    dot.classList.remove("online");
    title.textContent = "Soluna · Offline";
  };

  const runAutonomousTick = async () => {
    if (!bridgeOnline || busy) return;
    busy = true;
    try {
      const world = opts.getWorld();
      const res = await fetch(`${BRIDGE_URL}/decide`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ world: buildSnapshot(world) }),
      });
      if (res.ok) {
        const data = await res.json();
        const executed = executeSolunaAction(
          data.action,
          world,
          opts.showToast,
          opts.markTerrainDirty,
        );
        const prefix = executed ? `[${executed}] ` : "[Observing] ";
        appendMsg("auto", `${prefix}${data.thought || ""}`);
      }
    } catch {
      // ignore transient errors
    } finally {
      busy = false;
    }
  };

  form.addEventListener("submit", async (e) => {
    e.preventDefault();
    const text = input.value.trim();
    if (!text || busy) return;
    if (!bridgeOnline) {
      appendMsg("soluna", "Bridge is offline. Launch via Launch_GenSol.bat to connect Soluna.");
      return;
    }
    input.value = "";
    appendMsg("user", text);
    busy = true;
    try {
      const res = await fetch(`${BRIDGE_URL}/chat`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ message: text, world: buildSnapshot(opts.getWorld()) }),
      });
      const data = await res.json();
      appendMsg("soluna", data.reply || data.error || "(No response)");
    } catch {
      appendMsg("soluna", "Could not reach Soluna Bridge.");
    } finally {
      busy = false;
    }
  });

  actNowBtn.addEventListener("click", () => {
    void runAutonomousTick();
  });

  void checkHealth();
  setInterval(() => void checkHealth(), 10000);
  setInterval(() => {
    if (autoCheck.checked) void runAutonomousTick();
  }, 25000);
}
