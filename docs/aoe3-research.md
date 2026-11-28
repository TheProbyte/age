# Age of Empires III: Design Research for a Mobile RTS

Notes on how *Age of Empires III* (AoE3) and its *Definitive Edition* (DE) work, and how
those systems could carry over to an **original** mobile RTS built on similar mechanics.

> **Accuracy note.** Exact numbers (gather rates, costs, multipliers) change between
> patches. Numbers marked `~` are approximate. Use them as design starting points, not as values
> to copy.
>
> **IP note.** Game mechanics (ages, card decks, counter systems) can't be copyrighted.
> Names, art, music, civ designs, card names and unit stats can be. Our game should use its own
> name, setting, factions, art and terminology. Being "inspired by AoE3" is fine; reskinning it
> is not.

---

## 1. Overview

| | |
|---|---|
| Developer | Ensemble Studios (2005); DE by Tantalus / Forgotten Empires (2020) |
| Publisher | Microsoft |
| Setting | ~1500s–1850s colonial era: Americas, then Asia and Africa in expansions/DLC |
| Expansions | *The WarChiefs* (2006, Native American civs), *The Asian Dynasties* (2007) |
| DE civs (22) | **European:** British, Dutch, French, Germans, Ottomans, Portuguese, Russians, Spanish, Swedes, Italians, Maltese · **Native:** Aztecs, Haudenosaunee, Lakota, Inca · **Asian:** Chinese, Indians, Japanese · **African:** Ethiopians, Hausa · **Americas:** United States, Mexicans |
| Signature systems | Home City + card decks, 5 Ages with politicians, Explorer + treasures, native allies, trade routes, no resource drop-off, hard counters |

What sets it apart from AoE1/AoE2: **less economic micromanagement** (no drop-off walking,
infinite food/coin buildings) and **more player choice** (deck building, age-up politicians,
natives). Both carry over well to mobile.

---

## 2. Economy

### 2.1 Resources
| Resource | Sources | Notes |
|---|---|---|
| **Food** | Hunts (herds of deer/bison), berry bushes, fish, **Mills** (infinite), Farms/Paddies | Hunting is the best early food; mills come later |
| **Wood** | Trees | Finite per tree; forests run out locally |
| **Coin** | Mines (finite), **Plantations** (infinite), trade routes, Markets | Plantations are the late-game coin source |
| **Experience (XP)** | Nearly every action: gathering, building, training, killing, treasures, trade posts | Used for Home City shipments only. It can't be spent like the others |

Some civs swap resources: Asian civs have **Export** (spent on mercenaries/consulate), and the
Africans have **Influence**.

### 2.2 Gathering rules (major simplifications vs AoE2)
- **No drop-off.** Settlers gather resources straight into the stockpile with no walking back to a
  building. This removes a lot of APM and **fits mobile very well**.
- **Infinite buildings.** Mills and Plantations never run out (slower than natural sources).
- **Approximate base rates** (resources per second per villager, early DE):
  hunt `~0.84`, berries `~0.67`, mill `~0.67`, wood `~0.5–0.6`, mine `~0.6`, plantation `~0.6`.
  Market techs, cards and native techs add +5% to +25%.
- **Settlers:** `~100 food`, `~25s` train time, 1 population each. Starting settlers: 5–7.
  Some civs train in **batches** (e.g. 5 at once).
- **Treasures** on the map give resources, XP or free units.

### 2.3 Population
- Cap of 200. Houses add +10 to +20 depending on civ.
- Pop cost by unit size: villagers/infantry 1, cavalry 2, heavy artillery 3–5.

---

## 3. Ages (tech tiers)

| # | Age | Role | Example European cost (DE, approximate) |
|---|---|---|---|
| I | **Discovery** | Boom the economy, scout, collect treasures | n/a |
| II | **Colonial** | First army, early raids | `~800 food` |
| III | **Fortress** | Forts, artillery, Veteran upgrades | `~1200 food + 1000 coin` |
| IV | **Industrial** | Factories (auto-generate resources), Guard upgrades | `~2000 food + 1200 coin` |
| V | **Imperial** | Imperial upgrades, Blockade, big shipments | `~4000 food + 4000 coin` |

- **Politicians.** When aging up, Europeans pick one of several "politicians." Each gives a
  different instant reward, such as 600 wood, 5 settlers or a free fort. This is a meaningful
  choice and costs no extra screen time.
- Other factions use different age-up mechanics:
  - Asians build a **Wonder** and pick one of five, each with a unique power.
  - Natives pick **council members**.
  - Africans form **alliances**.
  - US picks **states**.
  - Mexicans can trigger a **Revolution**.
- Advancing takes time (`~40–60s`) and isn't instant.
- **Revolution (DE):** in late game, a European civ can turn all settlers into soldiers and
  "become" a new nation with its own deck. It's a high-risk all-in move.

---

## 4. Home City & card decks ★ (the signature system)

The **Home City** is a persistent second city that stays off the battlefield.

1. **XP fills a shipment bar.** Each shipment costs more XP than the last (the cost scales up),
   so they come every ~40–60s early on and slow down later.
2. **Before each match you build a deck** of **25 cards** from a large per-civ pool.
3. **During the match**, each time the bar fills you pick one card from your deck to "ship."
   The cargo arrives at your Town Center after a short delay (~10–20s).
4. Cards are **age-gated**: Age I–V cards only become usable once you reach that age.
5. Most cards are **one-time use**. Some late-game unit cards are **infinite**.

**Card categories:**
- **Resource crates**, e.g. 700 wood, 600 coin.
- **Settlers / wagons**, e.g. extra villagers, a TC wagon, a fort wagon.
- **Economic upgrades**, e.g. +15% wood rate, cheaper settlers.
- **Military units**, e.g. 8 musketeers, 5 hussars, a cannon.
- **Military upgrades**, e.g. +hp for infantry, faster cavalry.
- **Utility**, e.g. Blockade (stops enemy shipments), healing, explorer upgrades.

**Progression (original vs DE):** in 2005 you leveled up your Home City over many games to unlock
cards and deck slots. That grind was disliked. **DE unlocked everything from the start.** For
mobile, the lesson is: if you add meta-progression, keep it **cosmetic or sidegrade**, or
matchmaking turns pay-to-win.

**Why it suits mobile:** the deck is built *between* matches, so the strategy happens outside
the APM-heavy battle. In the match, a shipment is one tap.

---

## 5. Explorer, map & neutrals

- **Explorer:** a hero unit you start with. It scouts, collects treasures, builds trading posts,
  and has a special attack. It **can't permanently die**: it gets knocked out and is revived by
  paying ransom coin or by a friendly unit standing next to it.
- **Treasures:** spread across the map and guarded by neutral creatures/bandits. Rewards include
  resources, XP or units. They make early scouting rewarding.
- **Native settlements:** neutral villages. Build a **Trading Post** (~200 wood) on one to unlock
  its unique units and techs.
- **Trade routes:** fixed paths across the map with sockets. A trading post there earns
  periodic XP or resources from passing caravans. Upgrading the route boosts its income.
  Trade posts are contested points that bring fights to the middle of the map.
- **Maps:** biome-themed maps with herds, mines, natives and trade routes placed to be fair but
  varied.

---

## 6. Military

### 6.1 Unit classes & counters (rock-paper-scissors)
Each unit has **type tags** and **damage multipliers** against other tags. The general pattern
is that each unit counters two classes and is countered by two.

| Class | Example | Strong vs | Weak vs |
|---|---|---|---|
| Heavy infantry | Musketeer | Heavy cavalry | Skirmishers, artillery |
| Light infantry (skirmisher) | Skirmisher | Heavy infantry | Heavy cavalry, artillery |
| Hand infantry (anti-cav) | Pikeman | Cavalry, buildings | Ranged infantry |
| Heavy cavalry | Hussar, Cuirassier | Light infantry, artillery | Heavy infantry, light cavalry, pikes |
| Light cavalry (ranged) | Dragoon | Heavy cavalry | Heavy infantry, skirmishers |
| Field artillery | Falconet | Infantry clumps | Cavalry |
| Anti-artillery | Culverin | Artillery, ships | Everything else |
| Siege | Mortar | Buildings | Units |

- **Typical multipliers** are about 2–3× vs the countered tag and about 0.3–0.5× vs a counter.
- **Resistances:** units have *ranged resistance* and *hand (melee) resistance* (e.g. 20–30%
  ranged resistance on heavy units).
- **Two attack modes:** most ranged units also have a melee mode, and they can switch to melee
  when enemies get close.
- **Upgrades by age:** Veteran in III, Guard in IV, Imperial in V. Each gives about +20% hp/attack.
- **Formations and stances:** staggered lines and snaring (slowing on hit) matter in
  high-level play.

### 6.2 Buildings
Town Center (trains settlers, garrison fire), House, Mill, Plantation, Market (economic techs),
Barracks, Stable, Artillery Foundry, Dock, Church, Arsenal (military techs), Outpost (tower),
Walls, Fort (from a wagon, one per game), Factory (Industrial; generates resources), Capitol
(Imperial techs), Trading Post.

Many buildings arrive as **wagons** from cards, so you build anywhere without spending a
villager's time.

---

## 7. Game modes

- **Supremacy:** standard mode. Start with almost nothing and destroy the enemy or force them
  to resign.
- **Deathmatch:** huge starting resources, so it's all-out war right away.
- **Treaty:** no attacks for N minutes (10–40), then a big late-game clash.
- **King of the Hill:** hold a central objective.
- **Empire Wars (DE):** start in Age II with an economy already running. This cuts the slow
  opening and is a **great template for mobile session length**.
- **Campaigns:** story-driven, with objectives.
- **Skirmish vs AI:** in several difficulties.
- **Historical Battles (DE):** short scenario challenges.

---

## 8. Translating to mobile: recommendations

### 8.1 Session & pacing
- Aim for **8–15 minute matches**. Desktop AoE3 matches run 20–40 min.
- Start the way Empire Wars does: a few villagers already gathering, or a faster Age I.
- Use **4 ages instead of 5**, or compress the timings.
- Lower the pop cap (**60–100**) and use smaller maps. Fewer units also helps phone performance.

### 8.2 Keep (it's already mobile-friendly)
- **No drop-off gathering** and **infinite food/coin buildings**.
- **Card decks + XP shipments.** The deck is built between matches and shipments are one tap
  in-match. This is the strongest hook.
- **Age-up choices** (politicians). Show them as 3 cards to choose from.
- **Treasures + explorer hero.** They give a reason to explore and reward early aggression.
- **Contested trade route points.** They create natural objective fights.

### 8.3 Simplify
- **Auto-idle villagers:** idle workers pick the nearest resource of a type you set as a
  priority. Add an "idle worker" button that cycles through them.
- **Economy sliders (optional):** let players set a target ratio (e.g. 40% food / 30% wood /
  30% coin) and villagers rebalance themselves. This mode needs little micromanagement.
- **Fewer unit classes:** about 6–8 core classes per faction with a clear counter wheel. Show
  counter icons on the unit card.
- **Upgrades:** merge many small techs into fewer, bigger upgrades.
- **Building placement:** tap a building, then drag a ghost onto a snap grid. Wagons drop straight
  into place.

### 8.4 Touch controls
| Action | Gesture |
|---|---|
| Select unit / building | Tap |
| Box select | Two-finger drag, or a "select mode" toggle button |
| Select all of type | Double-tap a unit |
| Select all army / all idle | Persistent HUD buttons |
| Move / attack | Tap the ground or an enemy with units selected |
| Attack-move | Long-press the ground |
| Camera | One-finger pan, pinch zoom |
| Control groups | 3–5 quick-select squad buttons on the side of the screen |
| Shipment | Pulsing "Ship" button, then the deck hand pops up |

Avoid virtual joysticks for RTS, and keep important buttons within thumb reach.

### 8.5 Tech & architecture
- **Engine:** Unity (best mobile toolchain and RTS assets) or Godot (free, lighter). For a
  prototype, a web stack (TypeScript + Phaser or PixiJS) wrapped with Capacitor is quickest to
  iterate on.
- **Simulation:** use a fixed-tick, deterministic sim (e.g. 10–20 ticks/s) kept separate from
  rendering. This enables **lockstep multiplayer** and replays later.
- **Pathfinding:** flow fields or grid A* with unit separation (boids), which scales to many
  units. Use simple formation movement.
- **Data-driven units:** define units, cards, techs and counters in JSON/ScriptableObjects so
  balance changes need no code changes.
- **AI opponent first:** single-player skirmish vs AI is the MVP. Multiplayer is a later phase.

### 8.6 Monetization guardrails
DE's experience suggests competitive players reject locked power. Prefer:
- Paid factions/campaigns or a battle pass of cosmetics.
- Card skins and banners.

Avoid gacha cards that give stat advantages in ranked play.

---

## 9. Suggested MVP scope

1. One map type with a top-down/isometric 2D or low-poly 3D look.
2. **2 original factions**, 3 resources + XP, and 3 ages.
3. About 6 unit classes per faction on a counter wheel, plus a hero explorer.
4. Town Center, House, Mill, Barracks, Stable, Foundry, Tower.
5. Card system: a 15-card deck and about 30 cards per faction.
6. Treasures and one neutral faction you can ally with via a trading post.
7. One skirmish AI (easy/normal).
8. Touch controls from §8.4.

**Later phases:**
- Trade routes, more factions and age-up choices.
- Campaign, multiplayer (lockstep) and ranked play.

---

## Sources
- [Age of Empires III: Wikipedia](https://www.wikipedia.org/wiki/AOE3)
- [AoE3:DE inside overview (official)](https://www.ageofempires.com/news/aoe3de-inside-overview/)
- [AoE3:DE baseline update (official)](https://www.ageofempires.com/news/aoe3de-baseline-update/)
- [Introducing the US civ (official)](https://www.ageofempires.com/news/aoe3de-introducing-the-us-civ/)
- [Update 14 patch notes (official)](https://www.ageofempires.com/news/age-of-empires-iii-definitive-edition-update-14-43676/)
- [Home City: AoE Series Wiki](https://ageofempires.fandom.com/wiki/Home_City)
- [Gathering Rates: ESOC Wiki](https://wiki.eso-community.net/Gathering_Rates)
- [Unit design / counters forum thread](https://forums.ageofempires.com/t/beating-the-dead-horse-lets-talk-game-design-tar-units-and-definitive/184580)
- [Windows Central DE beginner strategy](https://www.windowscentral.com/age-empires-iii-definitive-edition-beginner-strategy)
- [TV Tropes: AoE III](https://tvtropes.org/pmwiki/pmwiki.php/VideoGame/AgeOfEmpiresIII)
- [GamesRadar: AoE Mobile "ethos of control"](https://gamesradar.com/games/how-age-of-empires-mobile-is-scaling-down-the-series-classic-historical-action-for-smaller-screens-we-built-this-rts-around-the-ethos-of-control)
- [Hypemasters: Mobile RTS interface](https://medium.com/hypemasters/mobile-rts-interface-the-story-of-how-hypemasters-rediscovered-the-genre-dc7fbaa5b05c)
- [MCV: Castle Siege mobile controls](https://mcvuk.com/business-news/mobile/more-tactical-than-clash-of-clans-how-age-of-empires-fights-back-on-mobile)
- [AWN: Building RTS games for mobile](https://www.awn.com/print/blog/building-real-time-strategy-games-mobile-devices)
