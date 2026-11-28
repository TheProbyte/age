# Iron Frontier: Technical Plan

How to build the game for Android, delivered as an APK, with a path to multiplayer.

---

## 1. Engine choice: **Godot 4 (latest 4.x stable)**

| Option | Verdict |
|---|---|
| **Godot 4** ✅ | Free with no royalties (MIT license). Has a good Android exporter and an orthographic 3D renderer suited to low-poly art. Projects are plain text, which is friendly to git and AI-assisted coding. Builds can be **exported headless from the command line**, so CI can produce APKs. It also exports to PC, which helps testing. |
| Unity | Mature and well documented for mobile, but the editor-centric workflow and license activation make automated builds harder, and the project is heavier overall. |
| Web stack (TypeScript + PixiJS + Capacitor) | Quickest to iterate on, but WebView performance on mid and low-end Android is a risk at 200–400 units. |
| Unreal | Too heavy for this art style and target devices. |

**Language:** typed **GDScript** for game code.

**Performance escape hatch:**
- Godot's built-in C++ helpers, such as `AStarGrid2D`, take the heavy lifting.
- Any profiled hot spot (pathfinding, spatial queries) can move to a **GDExtension (C++)**
  module later without touching the rest of the code.

**Renderer:**
- **Mobile** (Vulkan) as the main target
- **Compatibility** (OpenGL ES 3) for older devices

**Device target:**
- Android 7+ (API 24+)
- 30 fps on mid-range phones (about 2021 Snapdragon 6-series), 60 fps on high-end

---

## 2. Architecture: a simulation separate from the view

```
┌───────────────┐  commands   ┌────────────────────────┐  state/events  ┌───────────────┐
│  Input / UI   │ ──────────▶ │   SIMULATION (sim/)    │ ─────────────▶ │  VIEW (view/) │
│ touch, HUD,   │             │ deterministic, fixed   │                │ 3D models,    │
│ AI players    │             │ tick, integer math,    │                │ animation,    │
└───────────────┘             │ no engine nodes        │                │ interpolation │
       ▲                      └────────────────────────┘                └───────────────┘
       │ remote commands                 ▲
┌──────┴────────┐                        │ same commands, same order, same tick
│  NET (net/)   │ ───────────────────────┘
└───────────────┘
```

**Simulation rules:**
- The **sim runs at 10 ticks/second**. The view renders at 30–60 fps and interpolates unit
  positions between ticks.
- The sim uses **only integers (fixed-point)**:
  - Positions are stored in 1/1000-tile units.
  - Square roots and trig come from integer lookup tables.
  - The sim contains no floats.
- A seeded **deterministic RNG** (xorshift) belongs to the match.
- Entities live in arrays and are processed in stable ID order. The sim never iterates a
  hash-ordered collection.
- **Everything is a command:** move, attack, build, train, ship a card, research, and so on.
  Players, the AI and network peers all send the same command objects. This gives:
  - **Multiplayer** through lockstep (§4)
  - **Replays** for free, since a replay is just the seed plus the command log
  - **Save games**
  - **Headless tests**: run 10,000 ticks with no rendering
- **Desync checks:** every 10 ticks each client hashes the sim state and compares it with the
  other clients.

### 2.1 Project layout
```
game/
  project.godot
  sim/            # deterministic core: entities, economy, combat, pathing, fog, cards
  data/           # units, buildings, techs, cards, factions, maps (.json / .tres)
  view/           # 3D scenes, MultiMesh renderers, VFX, camera
  ui/             # HUD, card hand, menus, deck builder
  input/          # touch gesture recognizer → commands
  ai/             # skirmish AI (issues commands like a player)
  net/            # lockstep, transports (LAN ENet, online WebSocket)
  tests/          # headless sim tests, determinism tests
server/           # online lobby + relay (Cloudflare Worker), phase 4
.github/workflows # build + test + APK export
```

### 2.2 Key systems
| System | Approach |
|---|---|
| **Map** | Tile grid (1v1 about 160×160, 4-player about 220×220). Terrain is built from heightmap-free painted chunks with a passability grid. |
| **Pathfinding** | `AStarGrid2D` for single units. A **flow field** is shared per group move order. Deterministic local avoidance (separation steering) keeps units apart. |
| **Spatial queries** | A uniform grid spatial hash for targeting and aggro. |
| **Combat** | Tag-based multiplier table from `data/`, ranged and melee modes, projectile travel simulated in ticks, and snare. |
| **Fog of war** | Per-player visibility grid, updated every 2 ticks. The view draws it as a shader overlay. |
| **Rendering** | **MultiMeshInstance3D** per unit type and team, which handles hundreds of units in a few draw calls. Low-bone skinned meshes are used only near the camera; far units use vertex-animated (baked) meshes. |
| **Data-driven** | Every number lives in data files. A hot-reload balance file is available in debug builds. |
| **Localization** | Godot CSV translations from the start. |

---

## 3. Skirmish AI

- The AI is a **player that only issues commands**. It runs deterministically inside each
  client, so AI slots also work in multiplayer.
- **Layers:**
  - **Economy manager:** villager ratios and build orders per faction, from data
  - **Military manager:** army composition from a counter evaluator that reads what it has
    scouted of the enemy
  - **Tactics:** attack, defend, raid and retreat decisions using utility scores
  - **Shipments:** each AI deck carries card priorities by age
- **Difficulty** changes reaction delay, APM limits and how good its decisions are. The AI
  never gets free resources below "Hard."

---

## 4. Multiplayer: deterministic lockstep

This is the classic RTS approach, also used by Age of Empires. Clients send only **commands**,
never unit state. Bandwidth is tiny, a few hundred bytes per second, which is ideal for mobile
data.

- **Turns:**
  - Commands are scheduled for `current_turn + delay`.
  - A turn lasts 2 sim ticks (200 ms).
  - The input delay adapts to latency, between 2 and 4 turns.
- A client advances only when it has every player's commands for that turn. Empty turns still
  send a heartbeat.
- **Desync:** state hashes are compared. If they differ, the match saves a desync report with
  the state dump and the command log so the bug can be fixed.
- **Reconnect:** the server keeps the full command log. A rejoining client fast-forwards the sim
  (headless) to catch up.
- **Pause, chat, pings and resign** are all commands too.

### 4.1 Transports (delivered in phases)
| Phase | Transport | Notes |
|---|---|---|
| **LAN / hotspot** | Godot **ENet** (UDP). One phone hosts and the others join. Discovery uses a UDP broadcast. | No server needed. Works on the same Wi-Fi or a phone hotspot. |
| **Online** | **WebSocket relay** on **Cloudflare Workers + Durable Objects** | One Durable Object per match relays turn packets and stores the command log. A lobby object handles *join codes* and, later, matchmaking. It scales to zero and costs very little. |
| Later | Ranked matchmaking with Elo and accounts (anonymous device ID, then optional sign-in) | Same relay |

**Why a relay instead of peer-to-peer:** mobile carriers often block direct peer-to-peer
connections (NAT). A relay always works and makes reconnecting simple.

**Cheating:** lockstep means every client has the full state, so a "map hack" is technically
possible. That's acceptable at this scale. Hash checks stop other changes to the game state.

---

## 5. Building the APK

- **Toolchain:**
  - Godot 4.x editor (headless) and Android export templates
  - JDK 17
  - Android SDK (build-tools and platform-tools)
- **Command:**
  ```
  godot --headless --path game --export-release "Android" build/iron-frontier.apk
  ```
- **Signing:**
  - Use a debug keystore for test builds.
  - Use a **release keystore** for builds that others install. Store it as a GitHub Actions
    secret and never commit it.
- **CI (GitHub Actions)** runs on every push:
  1. Run the headless sim tests and determinism tests.
  2. Export a debug APK and upload it as a build artifact.
  3. On a version tag, export a signed release APK and attach it to a **GitHub Release**.
- **Installing:** download the APK on the phone, allow "Install unknown apps" for the
  browser or file manager, and install.
- **Google Play later:** the same project can export an **AAB** for Play Store submission.

---

## 6. Art pipeline (low-poly storybook)

- **Prototype:** greybox shapes, plus CC0 low-poly packs such as Kenney or Quaternius for
  placeholder buildings and nature.
- **Production:**
  - Make models in **Blender** at about 300–1500 tris per unit and 1–3k per building.
  - Use one shared palette texture, a gradient atlas, so most assets share a single material.
    This makes batching and stylistic consistency easy.
  - Team color comes from a vertex-color mask that a shader tints at runtime.
  - Export to Godot as **glTF**.
- **Shader:** stylized lighting (2–3 toon bands with soft edges), rim light, a subtle outline
  for units, and an emissive aether channel.
- **Volume estimate:**
  - About 15 units per faction, so about 60 unit models
  - About 15 buildings per faction, with some shared
  - About 6 biome sets
  - About 250 card illustrations (these can be simple stylized vignettes)

---

## 7. Roadmap

Durations are rough estimates for a small team working with AI coding help.

| Phase | Goal | Done when |
|---|---|---|
| **0. Tech spike** (1–2 wks) ✅ | Prove the risky parts | A Godot project builds an APK in CI. The camera and touch gestures work on a phone. 300 greybox units path across a map at 30 fps on a mid-range device. The fixed-point sim passes the determinism test. |
| **1. Core loop** (4–6 wks) ✅ | One faction (Aurelian) vs an AI mirror | Villagers gather, build and train. Ages I–III and about 8 units work with the counter table. Capital shipments with a 25-card deck work. A player can win by destroying the Town Hall. |
| **2. Frontier systems** (4–6 wks) ✅ (second faction moved to 2b) | The full AoE3-like feature set | All 5 ages and Minister choices. Pathfinder and treasures, free-folk lodges, the Aether Rail, Aether Wells and fog of war. Full Aurelian roster and a second faction (Kossar). |
| **3. LAN multiplayer** (2–3 wks) | Lockstep over ENet | 1v1 and 2v2 over the same Wi-Fi or a hotspot, with AI in empty slots. Desync detection and replays. |
| **4. Online** (3–4 wks) | Cloudflare relay | Join-code lobbies, reconnect and basic matchmaking. |
| **2b. Polish + Kossar faction** ✅ | Portrait mode, procedural animation, soft fog/shadows, Kossar Hosts | Done in v0.4 |
| **5. Content & polish** (ongoing) | Guild and Wildborn factions, Aether Surge, all modes, art pass, audio, deck builder UI, tutorial, campaign Act 1 | Public APK release v1.0 |

---

## 8. Top risks & mitigations

| Risk | Mitigation |
|---|---|
| Performance on mid and low-end phones | Prove 300 units in Phase 0. Use MultiMesh, baked vertex animation, a Compatibility renderer fallback, and pathing moved to GDExtension if needed. |
| Determinism bugs | Integer-only sim, an automated determinism test in CI (the same commands run twice must give the same hash), and desync dumps. |
| Full RTS depth feeling cramped on touch | Prototype controls in Phase 0 on a real device. Run playtests early and often. Include a tablet layout. |
| Art volume | One shared palette material, modular parts (a shared body with faction hats and weapons), and greybox until the systems are fun. |
| Scope | Ship 2 factions plus skirmish and LAN as v0.x before expanding. |

---

## 9. Next concrete steps

1. Scaffold the Godot project with the folder layout from §2.1.
2. Add a GitHub Actions workflow that runs headless tests and exports a debug APK artifact.
3. Build the Phase 0 spike:
   - Fixed-point math and RNG
   - Tick loop and command queue
   - Grid map with flow-field movement for 300 units
   - Orthographic camera with touch pan, zoom and rotate
   - Tap and box selection
4. Install the APK on a real phone and measure fps.
