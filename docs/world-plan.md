# Verdant: world pass plan

Decisions (agreed):
- **Terrain affects gameplay:** hills, cliffs and ramps, rivers with fords and bridges.
- **Named map types** chosen in New Campaign (each with its own layout rules and biome).
- **Water stays scenery** for now (no docks or boats).
- **Mostly real, a little magic:** real frontier wildlife and land, with a few Aether
  touches (glowing wells, Aether-touched beasts guarding the richest treasures).

Each stage ships as its own update, with screenshots and tests.

## Stage 1: Terrain and maps

Progress: **Stage 1 shipped in v0.13.0-v0.14.0; Stage 2 in v0.15.0.** Stage 3 is under
way: rebuilt animals shipped in v0.15.2, settler variety in v0.15.3, architecture by
faction and Age with damage states in v0.15.4. Stage 4 (animation and atmosphere)
shipped in v0.15.5, Stage 5 (phone performance) in v0.15.6.

### 1a. Simulation (deterministic, tested) - done
- A height grid (integer levels 0–3) alongside the tile grid.
- Cliffs: tiles between levels that block movement; ramps where levels meet gently.
- Rivers: deep water (impassable) with fords (passable, units move at 60%) and bridges.
- High ground: +2 tiles of sight for units standing on it (no damage bonus, as in AoE3).
- Pathing, formations, building placement and the AI all respect cliffs and fords.
- Fair generation without mirroring: each side is checked for equal resources near
  the base, equal walking distance to the middle and to the enemy, and a reachable
  ramp; a map that fails is regenerated.

### 1b. Rendering - done
- A terrain mesh that follows the heights, rock cliff faces, gentle slopes.
- Rivers with flowing water, shore foam, fords as shallow rippled water, wooden and
  stone bridges.
- Forest edges that are ragged and natural, with clearings and undergrowth.

### 1c. Map types (New Campaign "Land" chips become map choices) - done
| Map | Biome | Layout |
|---|---|---|
| Verdant Expanse | Verdant | Rolling hills, two lakes, scattered woods, central meadow (the default) |
| River Crossing | Verdant | A river between the bases with three fords and a bridge, forested banks |
| Highlands | Verdant | Each base on a plateau with two ramps; gold in the valleys |
| Great Lakes | Verdant | Large lakes split the map into lanes; berry groves along the shores |
| Great Prairie | Prairie | Open and gently rolling, little wood, big bison herds |
| Frozen Pass | Frost | A mountain spine down the middle with two passes; moose and pines |

Top-down previews of every map type are rendered for approval before 1c is built.

### 1d. Scenery - done
- Grass tufts, flowers, fallen logs, stumps, fences, shoreline reeds, paths between
  villages.
- Trees per biome: oak and birch (Verdant), lone cottonwoods (Prairie), snowy pines and
  dead trees (Frost).

## Stage 2: Wildlife - done
- Game animals per biome, each with its own food amount: elk and turkey (Verdant),
  bison (Prairie), moose and caribou (Frost).
- Herds that graze, drift together, scatter when one is shot and regroup.
- Roaming predators: wolf packs that patrol, bears in berry groves.
- Aether-touched guardians (a glowing stag, a crystal-backed bear) on the richest
  treasures.
- Background life with no gameplay effect: rabbits, jumping fish, birds landing and
  taking off, butterflies.

## Stage 3: Models
- Four-legged animals rebuilt with proper bodies and gaits (walk, trot, graze, flee,
  fall). - done (v0.15.2)
- Settler variety: men and women, hats and clothing colours. - done (v0.15.3)
- Faction architecture: Aurelian timber, stone and slate; Kossar logs, felt and carved
  gables. - done (v0.15.4)
- Buildings that look grander in each Age. - done (v0.15.4)
- Damage states: smoke below half health, fire below a quarter. - done (v0.15.4)

## Stage 4: Animation and atmosphere
- Combat: musket reload, bayonet thrust, cannon recoil with crew, a real gallop.
  - done (v0.15.5)
- Buildings: turning windmill sails, chimney smoke, flags, builders hammering.
  - done (v0.15.5)
- Water ripples and shore foam; stronger wind in trees and fields. - done (v0.15.5)
- Optional: a slow dawn-to-dusk light drift and weather per biome (rain in Verdant,
  snowfall in Frost), cosmetic only and off on low graphics. - done (v0.15.5)

## Stage 5: Phone performance
- Simpler distant models, flat stand-ins for far trees, per-detail quality settings.
  - done (v0.15.6): low-detail models when zoomed far out, low-detail shadow
    stand-ins, per-look Settler batches, per-detail settings, 3D resolution.
- Target: a steady 60 fps on a Pixel 10 Pro XL with two full armies on screen.
  - Settings > Performance test measures it on the phone.
