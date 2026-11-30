# Verdant: Game Design Document

**Title:** Verdant (working title was Iron Frontier)
**Genre:** Real-time strategy, colonial era and flintlock fantasy
**Platform:** Android, shipped as a sideloadable APK first and on Google Play later. A PC build
is possible from the same project.
**Modes:** Skirmish vs AI, local and online multiplayer (1v1, 2v2, free-for-all up to 4), and a
campaign later
**Inspiration:** The depth of the Age of Empires III style, with an original world, factions,
art and names

---

## 1. Pillars

1. **Full RTS depth on a phone.** Villagers are assigned by hand, each faction has a full unit
   roster with a counter web, and the tech trees are detailed. Touch controls are built to make
   that depth playable rather than to strip it out.
2. **Your deck, your strategy.** The Capital deck is built between matches and played with one
   tap during a match. It is the main source of strategic identity.
3. **Every match tells a frontier story.** Scouting ruins, allying with free folk, fighting over
   the aether rail, and the late-game Aether Surge.
4. **Readable at arm's length.** The art and UI are designed for a 6" screen first.

---

## 2. World & lore

The year is 17— by the old reckoning. Alchemists of the Old Continent learned to distill
**aether**, a luminous mineral that powers clockwork, steam and strange weapons.

Across the western ocean lies the **Verdant Expanse**, a wild continent seeded with aether veins.
It is home to giant beasts, to ruins of a vanished people called the *Ancients*, and to the
**Wildborn**, who have always lived there.

Three Old Continent powers race to claim it. The Wildborn rise to defend it.

**Tone:** Adventurous and a little whimsical, with real stakes. It feels like a storybook
history: muskets and tricorns next to brass automatons and antlered spirit-beasts.

---

## 3. Art direction: "chunky storybook"

The style is slightly cartoonish and leans minimalist, though it isn't flat or bare.

| Element | Direction |
|---|---|
| **Rendering** | 3D low-to-mid poly with flat or soft-gradient shading and baked ambient occlusion. Little texture detail; colors carry the look. |
| **Proportions** | Units are about 3 heads tall, with oversized hats, weapons and banners so each unit type is readable at a distance. |
| **Silhouette rule** | Every unit class must be identifiable as a black silhouette at 48 px tall. |
| **Faction color** | A strong team color on sashes, banners, roofs and horse caparisons. Faction *style* (shapes, materials) is separate from team *color*. |
| **Buildings** | Slightly squashed and oversized roofs, with the chimney or flag as the identity marker. Each building's use should read from its shape. |
| **Terrain** | Soft painted gradients, no noisy textures, chunky stylized trees (3–4 variants per biome) and clear resource nodes. |
| **Aether** | The single glowing accent color, a cyan/teal glow. Anything aether-powered glows, so it reads as "special" at once. |
| **Outlines** | A thin, subtle outline on units only, which keeps them readable on busy terrain. |
| **Animation** | Squash-and-stretch on attacks and deaths, bouncy walk cycles and puffs of musket smoke. Effects are simple shapes such as smoke balls and sparks. |
| **UI** | Parchment and brass frames, large icons and card art in the same storybook style. |

**Camera:** Orthographic, at a fixed angle of about 50° pitch and 45° yaw. The player can rotate
it in 90° steps and pinch-zoom it over a limited range.

**Mood references:** The minimalist low-poly readability of *Bad North* and the cartoon charm of
*Kingdom Rush*, applied to 1700s uniforms. These are for mood only, not to copy.

---

## 4. Resources

| Resource | Sources | Used for |
|---|---|---|
| **Food** | Hunts (elk, bison, giant boar), berry thickets, fish, **Mills** (infinite), **Farms** | Villagers, infantry, age-ups |
| **Wood** | Trees (finite) | Buildings, ships, ranged units |
| **Gold** | Gold mines (finite), **Plantations** (infinite), trade, Market | Cavalry, artillery, age-ups, techs |
| **Aether** | **Aether Wells**: a few contested nodes on the map, unlocked in Age III. Wells deplete slowly and regenerate. | Aether units, aether techs, the Aether Surge |
| **Renown** (XP) | Almost every action: gathering, building, kills, treasures, trading lodges, rail stations | Capital shipments only |

- **No drop-off.** Resources go straight to the stockpile, as in AoE3.
- **Starting position:** 1 Town Hall, 6 villagers, 1 Pathfinder (explorer) and some starting
  crates.
- **Population:** cap of 120 (tunable). Houses add +10 each.
  - 1 pop: villagers and infantry
  - 2 pop: cavalry and beasts
  - 3–5 pop: artillery and constructs

---

## 5. Ages

| # | Age | Unlocks | Advance cost (baseline) |
|---|---|---|---|
| I | **Expedition** | Economy, scouting, basic infantry | n/a |
| II | **Colony** | Barracks units, stable, first raids | 800 F |
| III | **Citadel** | Forts, artillery, Veteran upgrades, **Aether Wells** | 1200 F, 1000 G |
| IV | **Engine** | Factories, aether units, Guard upgrades, **Aether Surge** | 2000 F, 1200 G |
| V | **Empire** | Imperial upgrades, Blockade, the strongest cards | 4000 F, 4000 G |

Advancing takes 40–60s. **Each faction chooses differently when it ages up** (see §8).

---

## 6. The Capital & cards

- **Renown** fills the shipment bar. Each shipment costs more Renown than the last, on a
  scaling curve.
- **Deck:** 25 cards, chosen from about 60–80 per faction. A player can save multiple decks.
- When the bar is full, tap **Ship** to open the hand. The hand shows every card in the deck that
  is legal in the current age. Pick one. After a 15s delay it arrives at the Town Hall, or at a
  Rail Station or fort with the right upgrade.
- Most cards are **one use**. Age IV–V unit cards are often **infinite**.

**Card types:**

| Type | Example (Aurelian) |
|---|---|
| Crates | *Royal Treasury:* 600 gold |
| Settlers | *Colonist Ship:* 5 villagers |
| Wagons | *Fort Wagon*, *Outpost Wagons ×2* |
| Economic tech | *Surveyed Forests:* +15% wood gather rate |
| Military units | *Fusilier Company:* 8 Fusiliers |
| Military tech | *Bayonet Drill:* +20% melee attack for Line Infantry |
| Utility | *Blockade* (Age V: enemy shipments take 3× longer), *Field Hospital* |

**Progression:** **every card is unlocked from the start.** There is no grind and no
pay-to-win. Profile levels unlock only cosmetics: card backs, banners and unit skins.

---

## 7. Map elements

- **Pathfinder (explorer hero):** scouts, collects treasures and builds Trading Lodges. Each
  faction's Pathfinder has a beast companion and a special ability (for example a volley, a
  hawk scout or a snare). They can't permanently die: when knocked out, they are revived for
  gold at the Town Hall or by a friendly unit standing next to them.
- **Treasures:** Ancient ruins, wrecked airships and beast lairs, guarded by neutral monsters.
  They give resources, Renown, free units or **relics** with permanent small buffs.
- **Free folk (neutrals):** 2–3 settlements per map. Building a **Trading Lodge** (200 wood) on
  one unlocks its unique units and techs.
  - *Hillforge Guild:* mountain smiths with artillery techs and *Ironbeard Gunners*.
  - *Fen Sisters:* healers and poisoners with *Bog Witches*.
  - *Antlered Nomads:* scouts and riders with *Elk Lancers*.
  - *Sky Hermits:* aether techs and the *Kite Sniper*.
- **Aether Rail (trade route):** a fixed track with sockets for **Rail Stations**. It starts as a
  horse road and upgrades to steam rail, then to an **Aether Express**, which gives more
  Renown or gold. Stations can also receive shipments once upgraded.
- **Aether Wells:** 3–5 contested nodes per map. A Well Tower on one gathers aether
  automatically, slowly, and the towers must be defended.
- **Biomes:** Verdant Forest, Great Prairie, Red Canyons, Frost Pines, Fen Marsh and Ancient
  Highlands. Each has its own hunts, trees and treasure guardians.

---

## 8. Factions

Each faction has about 14–18 units, its own buildings, its own way of aging up, an economic
quirk and its own card pool.

### 8.1 Aurelian Empire: the musket and the crown
*Disciplined line warfare, strong artillery and forts. The baseline faction.*
- **Age-up:** choose one of 4 **Ministers**, who each give an instant reward (for example 600
  wood, 5 villagers, a Fort Wagon or 4 Cuirassiers).
- **Quirk:** **Drill Formations.** Infantry in a formation gain +10% ranged resistance.
- **Key units:**
  - Line infantry: Fusilier (line), Chasseur (skirmisher), Pikeguard (hand)
  - Cavalry: Cuirassier (heavy), Dragoon (ranged)
  - Artillery: Field Gun, Long Gun (anti-artillery), Mortar, Grenadier
  - Elite: **Royal Guard** (elite line), **Aether Battery** (Age IV artillery)

### 8.2 Kossar Hosts: the endless steppe
*Fast cavalry, mobile buildings and raiding.*
- **Age-up:** hold a **Kurultai** and pick one of 4 **Atamans**. Each Ataman gives an ongoing
  bonus, such as +10% cavalry speed, cheaper camps or faster herding.
- **Quirk:** Most buildings can **pack up into wagons and move**. **Herds** of livestock
  fatten near your Yurts and are a moving food source.
- **Key units:**
  - Cavalry: Saber Rider (light raider), Horse Archer (ranged), Ironhorn Lancer (heavy)
  - Infantry: Steppe Musketeer (cheap line), Bow Skirmisher
  - Artillery: War-Ox Gun Cart (artillery that can fire while moving)
  - Support: Eagle Tamer (scout)
  - Elite: **Thunder Wagon** (Age IV aether cart)

### 8.3 Guild Republic: gold and gears
*Rich in gold and heavy on technology, with mercenaries and clockwork constructs.*
- **Age-up:** a **Guild Vote** picks one of 4 Guilds, each with a permanent passive bonus.
  - Miners: +gold
  - Shipwrights: naval
  - Artificers: cheaper constructs
  - Bankers: interest on stockpiled gold
- **Quirk:** Gold can **hire mercenaries** from a Guildhall at any age. Constructs don't count
  toward population, but they cost aether.
- **Key units:**
  - Infantry: Arquebusier (line), Marksman (skirmisher), Halberdier (hand)
  - Cavalry: Courier Rider (light)
  - Constructs and artillery: Clockwork Sentinel (construct), Rocket Battery, Siege Engineer
  - Elite: **Aether Walker** (heavy construct), mercenary companies

### 8.4 Wildborn Clans: the land remembers
*Beast riders, shamans and growing buildings. They have no Capital: their shipments are
**Spirit Calls** from the **Spirit Grove**, and their Renown is called **Favor**.*
- **Age-up:** perform a **Rite** and choose a **Spirit Animal** (Bear, Elk, Wolf or Owl). Each
  one changes unit bonuses for the rest of the match.
- **Quirk:** They have no farms in Ages I–II and get extra hunt and berry rates. Their
  buildings **grow** (they build slowly, but gain HP over time). They get gunpowder only
  through trade (*Trade Rifles* from lodges and cards).
- **Key units:**
  - Infantry: Spearwarden (hand, anti-cavalry), Bow Hunter (skirmisher), Antler Slinger
  - Beasts: Wolf Pack (light raider beasts), Bear Rider (heavy beast)
  - Support and siege: Shaman (healer), Stone Hurler (siege)
  - Elite: **Ancient Guardian** (Age IV spirit-beast that uses aether)

---

## 9. Combat: the counter web

Each unit has **class tags**, **damage multipliers** and **resistances**:

- Ranged resistance %
- Melee resistance %
- Siege resistance %

Ranged units **switch to melee** when enemies close in, or on command.

| Class | Strong vs (multiplier) | Weak vs |
|---|---|---|
| **Line Infantry** | Heavy Cav ×2, Beasts ×1.5 | Skirmishers, Field Art, Constructs |
| **Skirmisher** | Line Inf ×3, Hand Inf ×2 | Heavy Cav, Light Cav, Field Art |
| **Hand Infantry** | Heavy Cav ×3, Beasts ×2, Buildings ×2 | Skirmishers, Line Inf, Ranged Cav |
| **Heavy Cavalry** | Skirmishers ×2, Artillery ×2 | Hand Inf, Line Inf, Ranged Cav |
| **Ranged Cavalry** | Heavy Cav ×2, Hand Inf ×1.5 | Skirmishers, Line Inf, Light Cav |
| **Light Cavalry (raider)** | Villagers ×2, Ranged Cav ×2, Artillery ×1.5 | Line Inf, Hand Inf, Heavy Cav |
| **Field Artillery** | All Infantry ×3 | All Cavalry |
| **Anti-Artillery** | Artillery ×4, Constructs ×3, Ships ×3 | Cavalry, Infantry |
| **Siege** | Buildings ×5 | Everything else |
| **Construct** | Infantry ×2; 50% ranged resistance | Anti-Art, Hand Inf ×2 (sappers), aether disruption |
| **Beast** | Infantry ×1.5 (charge); high HP | Line Inf, Hand Inf |

**Upgrades by age:**
- Veteran (III): +20% HP and attack
- Guard (IV): +20%, plus a new look
- Imperial (V): +20%

**Snare:** hand attacks slow the target for a moment, which rewards correct engagement.

---

## 10. Buildings (shared roles; names vary by faction)

| Group | Buildings |
|---|---|
| Economy | Town Hall, House, Mill, Farm, Plantation, Market |
| Military production | Barracks, Stable, Foundry (artillery), Dock |
| Tech | Arsenal (military techs), Church/Shrine (unit techs and healing) |
| Defense | Outpost, Walls, Fort (from a wagon, max 1) |
| Late game | Factory (Age IV; automatically produces a chosen resource, or artillery), Capitol (Age V techs) |
| Map structures | Trading Lodge, Rail Station, Well Tower |

---

## 11. Aether Surge (late-game gamble)

Available from Age IV, once per match:

- **Spend:** all stored aether plus a large gold cost.
- **Effect:** all villagers turn into faction-specific aether soldiers.
- **Gains:** a powerful new deck branch and doubled aether income.
- **Cost:** you can never train villagers again.

**Faction flavor:**
- Aurelian: *Iron Legion*
- Kossar: *Storm Riders*
- Guild: *Brass Uprising*
- Wildborn: *Awakening* (Spirit Guardians)

---

## 12. Game modes

| Mode | Description |
|---|---|
| **Frontier** (standard) | Start in Age I and win by conquest. 15–25 min. |
| **Quick Frontier** | Start in Age II with 15 villagers and some buildings. 8–15 min. |
| **Treaty** | No attacking for 10/20/30 min. |
| **Deathmatch** | Huge starting resources. |
| **King of the Hill** | Hold the Ancient Monument. |
| **Campaign** (later) | 3 acts of about 8 missions each, following a Pathfinder's expedition |
| **Challenges** (later) | Short scenarios with star ratings |

**Player counts:** 1v1, 2v2, and free-for-all up to 4. AI can fill any slot.

---

## 13. Mobile controls

Full depth with touch-first controls.

| Action | Gesture / UI |
|---|---|
| Select | Tap |
| Box select | Two-finger drag, or the **Select Mode** toggle followed by a one-finger drag |
| Select same type on screen | Double-tap |
| Command | Tap the ground, a resource or an enemy while units are selected |
| Attack-move | Long-press the ground, or the *Attack-Move* button and then a tap |
| Queue (shift-click) | Hold the **Queue** button with your thumb while tapping orders |
| Camera | One-finger drag pans, pinch zooms, a two-finger twist snaps rotation |
| Control groups | 5 squad buttons on the right edge. Long-press to assign, tap to select, double-tap to jump to the group. |
| Find idle villager | Button that cycles through idle villagers. It only selects them; there is no automation. |
| Find army / Town Hall | HUD buttons |
| Build | Builder panel, then drag a ghost onto the grid. Lines of walls or farms are drawn with a drag. |
| Production | Tap a building for its queue and tap units to add them. Long-press adds 5 (batch). Rally points can be set. |
| Shipments | A pulsing **Ship** button opens the card hand |
| Minimap | Tap to jump, drag to pan, and long-press to place a ping that allies can see |
| Formations / stances | Radial menu opened by long-pressing the selection portrait |

The layout puts actions in the bottom-right for the right thumb. The left thumb handles the
camera and minimap. An option mirrors the layout for left-handed players.

---

## 14. Monetization (initial)

- The APK build is **free with no in-app purchases**.
- If the game moves to Google Play later, only cosmetic or expansion purchases are allowed:
  - Card backs, unit skins and banners
  - Campaign packs
  - New factions as optional DLC
- Nothing sold may affect ranked balance.
