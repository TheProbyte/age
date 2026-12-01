class_name Defs
extends RefCounted
## Game data for Phase 1: the Aurelian Empire roster, which both sides use.
##
## Every number is an integer, so the deterministic sim can use the data
## directly. Units of measure:
##   time      ticks (10 per second)
##   distance  milli-tiles (1000 = one tile)
##   speed     milli-tiles per tick
##   costs     whole resources (the sim stores stockpiles x1000)
##   rates     milli-resources per tick per villager

# --- Entity kinds -------------------------------------------------------------
const K_UNIT := 0
const K_BUILDING := 1
const K_RESOURCE := 2
const K_TREASURE := 3
const K_SOCKET := 4

## Socket e_type values: 0..TRIBES-1 are native lodge sockets, this is rail.
const SOCKET_RAIL := 100
const SOCKET_WELL := 101

# --- Stances ------------------------------------------------------------------
const ST_AGGRESSIVE := 0
const ST_DEFENSIVE := 1 ## chases only a short way from its post
const ST_STAND := 2 ## never moves to attack; fires at what's in range
const STANCE_NAMES: Array[String] = ["Aggressive", "Defensive", "Stand Ground"]

# --- Aether, garrison, abilities -----------------------------------------------
const AETHER_RATE := 50 ## milli-aether per tick per Well Tower (0.5/s)
const SURGE_COST: Array[int] = [0, 0, 800] ## plus SURGE_AETHER aether
const SURGE_AETHER := 150
const GARRISON_MAX := 20
const GARRISON_BONUS := 3 ## extra Town Hall damage per sheltered villager
const VOLLEY_DMG := 55
const VOLLEY_RADIUS := 2500
const VOLLEY_RANGE := 9000
const VOLLEY_COOLDOWN := 400
const REPAIR_COST_PCT := 40 ## % of build cost to repair from 0 to full
const MARKET_START := 100 ## gold per 100 resources
const MARKET_STEP := 8
const DECK_SIZE := 20
const TECH_BASE := 1000 ## queue entries >= this are research, not units
## Unit queue entries pack a batch: unit type + QBATCH * (count - 1).
const QBATCH := 100


static func q_entry(ut: int, n: int) -> int:
	return ut + QBATCH * (maxi(n, 1) - 1)


static func q_unit(e: int) -> int:
	return e % QBATCH


static func q_count(e: int) -> int:
	return e / QBATCH + 1


## How many of a unit one order trains, together: Settlers in threes,
## infantry in fives, cavalry in threes, artillery one at a time.
static func batch_size(ut: int) -> int:
	var d: Dictionary = UNITS[ut]
	if d.has("batch"):
		return int(d["batch"])
	var tags := int(d["tags"])
	if tags & T_VILLAGER:
		return 3
	if tags & (T_HERO | T_ARTILLERY):
		return 1
	if tags & T_CAVALRY:
		return 3
	return 5


## Training time for a batch: a full batch is quicker per head.
## Training time for a group of n. A unit with "group_time" trains its whole
## usual group in that time (Settlers: three in 25 s).
static func batch_time(ut: int, n: int) -> int:
	var d: Dictionary = UNITS[ut]
	if d.has("group_time") and n == batch_size(ut):
		return int(d["group_time"])
	var t := int(d["time"])
	return t if n <= 1 else t * n * 4 / 5

const GAIA := 255 ## neutral: resources, native villages
const WILD := 254 ## hostile to everyone: treasure guardians

# --- Resources ----------------------------------------------------------------
const R_FOOD := 0
const R_WOOD := 1
const R_GOLD := 2
const RES_NAMES: Array[String] = ["Food", "Wood", "Gold"]

## Gather sources. Card bonuses are keyed by source.
const SRC_BERRY := 0
const SRC_HUNT := 1
const SRC_MILL := 2
const SRC_TREE := 3
const SRC_MINE := 4
const SRC_PLANT := 5
const SRC_COUNT := 6
const SRC_RES: Array[int] = [R_FOOD, R_FOOD, R_FOOD, R_WOOD, R_GOLD, R_GOLD]
## Per Settler, like Age of Empires III: hunting is the fastest food, berries
## and Mill fields 0.67/s, trees 0.5/s, mines 0.6/s, Plantations a bit slower
## than mines but never run out.
const SRC_RATE: Array[int] = [67, 100, 67, 50, 60, 55]

const TREE_WOOD := 300
const START_RES: Array[int] = [300, 250, 100]
const POP_MAX := 120
const START_VILLAGERS := 6

## Renown (XP): earned per gathered resource, per kill and per building.
const RENOWN_GATHER_DIV := 5      ## renown = gathered / 5
const RENOWN_KILL_DIV := 8        ## renown = victim cost / 8
const RENOWN_BUILD_DIV := 8
const SHIP_BASE := 160            ## renown for the first shipment
const SHIP_STEP := 110            ## each later shipment costs this much more
const SHIP_DELAY := 120           ## ticks from choosing a card to arrival

# --- Ages ---------------------------------------------------------------------
const AGE_NAMES: Array[String] = ["", "Expedition", "Colony", "Citadel"]
const MAX_AGE := 3
const AGE_COST: Array = [[0, 0, 0], [0, 0, 0], [800, 0, 0], [1200, 0, 1000]]
const AGE_TIME: Array[int] = [0, 0, 400, 600]

# --- Class tags (bitmask) -----------------------------------------------------
const T_VILLAGER := 1
const T_LINE := 2         ## line infantry
const T_SKIRM := 4        ## skirmisher (light infantry)
const T_HAND := 8         ## hand infantry (pikes)
const T_HCAV := 16        ## heavy cavalry
const T_RCAV := 32        ## ranged cavalry
const T_FART := 64        ## field artillery
const T_AART := 128       ## anti-artillery
const T_BUILDING := 256
const T_INFANTRY := 512
const T_CAVALRY := 1024
const T_ARTILLERY := 2048
const T_MILITARY := 4096
const T_BEAST := 8192
const T_LCAV := 16384     ## light cavalry (raiders)
const T_HERO := 32768

const TAG_NAMES := {
	T_VILLAGER: "Villager", T_LINE: "Line Infantry", T_SKIRM: "Skirmisher",
	T_HAND: "Hand Infantry", T_HCAV: "Heavy Cavalry", T_RCAV: "Ranged Cavalry",
	T_FART: "Field Artillery", T_AART: "Anti-Artillery", T_BUILDING: "Building",
	T_BEAST: "Beast", T_LCAV: "Light Cavalry", T_HERO: "Hero",
}

# --- Units --------------------------------------------------------------------
const U_VILLAGER := 0
const U_FUSILIER := 1
const U_CHASSEUR := 2
const U_PIKEGUARD := 3
const U_CUIRASSIER := 4
const U_DRAGOON := 5
const U_FIELD_GUN := 6
const U_LONG_GUN := 7
const U_PATHFINDER := 8
const U_ELK_LANCER := 9
const U_IRONBEARD := 10
const U_WOLF := 11
const U_BEAR := 12
const U_BANDIT := 13
const U_K_HERDER := 14
const U_K_MUSKET := 15
const U_K_BOWMAN := 16
const U_K_SABER := 17
const U_K_HORSE_ARCHER := 18
const U_K_IRONHORN := 19
const U_K_OX_GUN := 20
const U_AETHER_BATTERY := 21
const U_THUNDER_WAGON := 22
const U_IRON_LEGION := 23
const U_STORM_RIDER := 24
const U_GLOWSTAG := 25 ## Aether-touched treasure guardian
const U_CRYSTALBACK := 26 ## Aether-touched treasure guardian

## atk: damage per hit. rng: attack range (0 = melee contact).
## cd: ticks between attacks. mdmg: melee damage ranged units use up close.
## mult: tag -> percent damage vs targets that carry that tag.
## rr / mr: ranged / melee resistance in percent.
const UNITS: Array[Dictionary] = [
	{
		"name": "Settler", "short": "Settler", "tags": T_VILLAGER, "hp": 150,
		"speed": 185, "radius": 260, "cost": [100, 0, 0], "pop": 1, "time": 105, "group_time": 250,
		"atk": 6, "rng": 0, "cd": 15, "mdmg": 6, "mult": {T_BUILDING: 50},
		"rr": 0, "mr": 0, "los": 7000, "age": 1,
		"desc": "Gathers resources and constructs buildings.",
	},
	{
		"name": "Fusilier", "short": "Fusilier", "tags": T_LINE | T_INFANTRY | T_MILITARY,
		"hp": 160, "speed": 170, "radius": 260, "cost": [75, 0, 25], "pop": 1, "time": 250,
		"atk": 21, "rng": 6000, "cd": 30, "mdmg": 15, "mult": {T_HCAV: 250, T_RCAV: 150, T_LCAV: 150, T_HAND: 130, T_BUILDING: 55},
		"rr": 20, "mr": 0, "los": 9000, "age": 2,
		"desc": "Line infantry. Strong vs cavalry. Weak vs skirmishers and artillery.",
	},
	{
		"name": "Chasseur", "short": "Chasseur", "tags": T_SKIRM | T_INFANTRY | T_MILITARY,
		"hp": 125, "speed": 178, "radius": 260, "cost": [60, 0, 45], "pop": 1, "time": 270,
		"atk": 16, "rng": 8000, "cd": 30, "mdmg": 8,
		"mult": {T_LINE: 300, T_HAND: 250, T_HCAV: 60, T_RCAV: 60, T_BUILDING: 55},
		"rr": 20, "mr": 0, "los": 10000, "age": 2,
		"desc": "Skirmisher. Shreds infantry. Weak vs cavalry.",
	},
	{
		"name": "Pikeguard", "short": "Pikeguard", "tags": T_HAND | T_INFANTRY | T_MILITARY,
		"hp": 125, "speed": 180, "radius": 260, "cost": [50, 30, 0], "pop": 1, "time": 200,
		"atk": 14, "rng": 0, "cd": 15, "mdmg": 14,
		"mult": {T_HCAV: 300, T_RCAV: 200, T_LCAV: 250, T_BUILDING: 150, T_ARTILLERY: 150},
		"rr": 0, "mr": 0, "los": 8000, "age": 1,
		"desc": "Hand infantry. Strong vs cavalry and buildings. Weak vs ranged infantry.",
	},
	{
		"name": "Cuirassier", "short": "Cuirassier", "tags": T_HCAV | T_CAVALRY | T_MILITARY,
		"hp": 320, "speed": 290, "radius": 380, "cost": [120, 0, 80], "pop": 2, "time": 300,
		"atk": 26, "rng": 0, "cd": 15, "mdmg": 26,
		"mult": {T_SKIRM: 200, T_ARTILLERY: 250, T_VILLAGER: 150, T_LCAV: 150, T_BUILDING: 80},
		"rr": 25, "mr": 0, "los": 9000, "age": 2,
		"desc": "Heavy cavalry. Crushes skirmishers and artillery. Weak vs pikes and line infantry.",
	},
	{
		"name": "Dragoon", "short": "Dragoon", "tags": T_RCAV | T_CAVALRY | T_MILITARY,
		"hp": 280, "speed": 280, "radius": 380, "cost": [100, 100, 0], "pop": 2, "time": 300,
		"atk": 22, "rng": 6000, "cd": 25, "mdmg": 14,
		"mult": {T_HCAV: 300, T_HAND: 200, T_ARTILLERY: 150, T_BUILDING: 55},
		"rr": 10, "mr": 30, "los": 10000, "age": 2,
		"desc": "Ranged cavalry. Strong vs heavy cavalry. Weak vs infantry.",
	},
	{
		"name": "Field Gun", "short": "Field Gun", "tags": T_FART | T_ARTILLERY | T_MILITARY,
		"hp": 260, "speed": 125, "radius": 420, "cost": [0, 150, 150], "pop": 3, "time": 400,
		"atk": 45, "rng": 11000, "cd": 50, "mdmg": 6,
		"mult": {T_INFANTRY: 300, T_CAVALRY: 70, T_BUILDING: 200},
		"rr": 70, "mr": 0, "los": 12000, "age": 3,
		"desc": "Field artillery. Blasts infantry and buildings. Helpless vs cavalry.",
	},
	{
		"name": "Long Gun", "short": "Long Gun", "tags": T_AART | T_ARTILLERY | T_MILITARY,
		"hp": 300, "speed": 115, "radius": 420, "cost": [0, 200, 150], "pop": 3, "time": 450,
		"atk": 55, "rng": 12000, "cd": 50, "mdmg": 6,
		"mult": {T_ARTILLERY: 400, T_INFANTRY: 60, T_CAVALRY: 60, T_BUILDING: 180},
		"rr": 70, "mr": 0, "los": 13000, "age": 3,
		"desc": "Anti-artillery. Destroys enemy guns and batters buildings. Weak vs troops.",
	},
	{
		"name": "Pathfinder", "short": "Pathfinder", "tags": T_HERO, "hp": 700,
		"speed": 230, "radius": 300, "cost": [0, 0, 0], "pop": 0, "time": 0,
		"atk": 22, "rng": 6000, "cd": 25, "mdmg": 18, "mult": {T_BEAST: 300, T_BUILDING: 50},
		"rr": 30, "mr": 20, "los": 13000, "age": 99,
		"desc": "Your hero. Scouts, claims treasures and builds Trading Lodges. Knocked out instead of killed - a friendly unit nearby revives them.",
	},
	{
		"name": "Elk Lancer", "short": "Elk Lancer", "tags": T_LCAV | T_CAVALRY | T_MILITARY,
		"hp": 210, "speed": 320, "radius": 380, "cost": [90, 0, 70], "pop": 2, "time": 300,
		"atk": 17, "rng": 0, "cd": 12, "mdmg": 17,
		"mult": {T_VILLAGER: 250, T_RCAV: 200, T_ARTILLERY: 250, T_SKIRM: 150, T_BUILDING: 60},
		"rr": 15, "mr": 10, "los": 11000, "age": 2,
		"desc": "Antlered Nomad raider. Fastest unit. Hunts villagers, artillery and dragoons. Weak vs pikes and line infantry.",
	},
	{
		"name": "Ironbeard Gunner", "short": "Ironbeard", "tags": T_LINE | T_INFANTRY | T_MILITARY,
		"hp": 230, "speed": 160, "radius": 280, "cost": [90, 0, 60], "pop": 1, "time": 280,
		"atk": 26, "rng": 6500, "cd": 32, "mdmg": 18,
		"mult": {T_HCAV: 200, T_LCAV: 180, T_RCAV: 150, T_HAND: 130, T_BUILDING: 60},
		"rr": 30, "mr": 10, "los": 9000, "age": 2,
		"desc": "Hillforge mountain musketeer. Tough, hits hard. Strong vs cavalry. Weak vs skirmishers.",
	},
	{
		"name": "Wolf", "short": "Wolf", "tags": T_BEAST, "hp": 90,
		"speed": 260, "radius": 260, "cost": [40, 0, 0], "pop": 0, "time": 0,
		"atk": 9, "rng": 0, "cd": 10, "mdmg": 9, "mult": {},
		"rr": 0, "mr": 0, "los": 5000, "age": 99, "desc": "Treasure guardian.",
	},
	{
		"name": "Grizzly", "short": "Grizzly", "tags": T_BEAST, "hp": 450,
		"speed": 190, "radius": 360, "cost": [120, 0, 0], "pop": 0, "time": 0,
		"atk": 24, "rng": 0, "cd": 15, "mdmg": 24, "mult": {},
		"rr": 10, "mr": 10, "los": 5000, "age": 99, "desc": "Treasure guardian.",
	},
	{
		"name": "Bandit", "short": "Bandit", "tags": T_LINE | T_INFANTRY, "hp": 130,
		"speed": 170, "radius": 260, "cost": [0, 0, 60], "pop": 0, "time": 0,
		"atk": 14, "rng": 6000, "cd": 30, "mdmg": 10, "mult": {},
		"rr": 10, "mr": 0, "los": 5000, "age": 99, "desc": "Treasure guardian.",
	},
	{
		"name": "Herder", "short": "Herder", "tags": T_VILLAGER, "hp": 150,
		"speed": 185, "radius": 260, "cost": [100, 0, 0], "pop": 1, "time": 105, "group_time": 250,
		"atk": 6, "rng": 0, "cd": 15, "mdmg": 6, "mult": {T_BUILDING: 50},
		"rr": 0, "mr": 0, "los": 7000, "age": 1,
		"desc": "Kossar worker. Gathers resources and raises yurts.",
	},
	{
		"name": "Steppe Musketeer", "short": "Musketeer", "tags": T_LINE | T_INFANTRY | T_MILITARY,
		"hp": 135, "speed": 178, "radius": 260, "cost": [70, 20, 0], "pop": 1, "time": 230,
		"atk": 18, "rng": 6000, "cd": 30, "mdmg": 13,
		"mult": {T_HCAV: 200, T_RCAV: 150, T_LCAV: 150, T_HAND: 120, T_BUILDING: 55},
		"rr": 15, "mr": 0, "los": 9000, "age": 1,
		"desc": "Cheap line infantry, available early. Strong vs cavalry. Weak vs skirmishers.",
	},
	{
		"name": "Steppe Archer", "short": "Archer", "tags": T_SKIRM | T_INFANTRY | T_MILITARY,
		"hp": 100, "speed": 185, "radius": 260, "cost": [45, 45, 0], "pop": 1, "time": 240,
		"atk": 14, "rng": 8500, "cd": 26, "mdmg": 7,
		"mult": {T_LINE: 300, T_HAND: 250, T_HCAV: 60, T_RCAV: 60, T_LCAV: 60, T_BUILDING: 45},
		"rr": 15, "mr": 0, "los": 10000, "age": 2,
		"desc": "Skirmisher with a recurve bow. Shreds infantry. Weak vs cavalry.",
	},
	{
		"name": "Saber Rider", "short": "Saber", "tags": T_LCAV | T_CAVALRY | T_MILITARY,
		"hp": 190, "speed": 320, "radius": 380, "cost": [80, 0, 50], "pop": 2, "time": 270,
		"atk": 15, "rng": 0, "cd": 11, "mdmg": 15,
		"mult": {T_VILLAGER: 250, T_RCAV: 150, T_ARTILLERY: 250, T_SKIRM: 150, T_BUILDING: 60},
		"rr": 15, "mr": 10, "los": 11000, "age": 2,
		"desc": "Light raider. Hunts villagers, skirmishers and guns. Weak vs line infantry.",
	},
	{
		"name": "Horse Archer", "short": "H. Archer", "tags": T_RCAV | T_CAVALRY | T_MILITARY,
		"hp": 245, "speed": 300, "radius": 380, "cost": [90, 70, 0], "pop": 2, "time": 300,
		"atk": 18, "rng": 7000, "cd": 22, "mdmg": 12,
		"mult": {T_HCAV: 280, T_HAND: 200, T_ARTILLERY: 150, T_BUILDING: 45},
		"rr": 10, "mr": 30, "los": 11000, "age": 2,
		"desc": "Ranged cavalry. Strong vs heavy cavalry. Weak vs infantry.",
	},
	{
		"name": "Ironhorn Lancer", "short": "Ironhorn", "tags": T_HCAV | T_CAVALRY | T_MILITARY,
		"hp": 360, "speed": 285, "radius": 400, "cost": [130, 0, 100], "pop": 2, "time": 330,
		"atk": 28, "rng": 0, "cd": 15, "mdmg": 28,
		"mult": {T_SKIRM: 200, T_ARTILLERY: 250, T_VILLAGER: 150, T_LCAV: 150, T_BUILDING: 80},
		"rr": 25, "mr": 0, "los": 9000, "age": 2,
		"desc": "Heavy horned cavalry. Crushes skirmishers and guns. Weak vs line infantry and horse archers.",
	},
	{
		"name": "War-Ox Gun", "short": "Ox Gun", "tags": T_FART | T_ARTILLERY | T_MILITARY,
		"hp": 280, "speed": 165, "radius": 440, "cost": [0, 140, 140], "pop": 3, "time": 380,
		"atk": 40, "rng": 10000, "cd": 45, "mdmg": 6,
		"mult": {T_INFANTRY: 300, T_CAVALRY: 70, T_BUILDING: 200},
		"rr": 70, "mr": 0, "los": 11000, "age": 3,
		"desc": "Ox-drawn field gun. Faster than other artillery. Blasts infantry and buildings.",
	},
	{
		"name": "Aether Battery", "short": "Aether Battery", "tags": T_FART | T_ARTILLERY | T_MILITARY,
		"hp": 320, "speed": 130, "radius": 430, "cost": [0, 150, 150], "aether": 60, "pop": 3, "time": 400,
		"atk": 50, "rng": 11000, "cd": 40, "mdmg": 8,
		"mult": {T_INFANTRY: 250, T_CAVALRY: 150, T_BUILDING: 250},
		"rr": 70, "mr": 0, "los": 12000, "age": 3, "glow": true,
		"desc": "Aether-charged gun. Strong against everything; needs Aether.",
	},
	{
		"name": "Thunder Wagon", "short": "Thunder Wagon", "tags": T_FART | T_ARTILLERY | T_MILITARY,
		"hp": 300, "speed": 210, "radius": 440, "cost": [60, 120, 120], "aether": 60, "pop": 3, "time": 380,
		"atk": 38, "rng": 9000, "cd": 32, "mdmg": 8,
		"mult": {T_CAVALRY: 250, T_INFANTRY: 200, T_BUILDING: 200},
		"rr": 60, "mr": 10, "los": 11000, "age": 3, "glow": true,
		"desc": "Fast aether cart. Arcs lightning at cavalry and infantry; needs Aether.",
	},
	{
		"name": "Iron Legionnaire", "short": "Legionnaire", "tags": T_LINE | T_INFANTRY | T_MILITARY,
		"hp": 260, "speed": 180, "radius": 270, "cost": [0, 0, 0], "pop": 1, "time": 200,
		"atk": 26, "rng": 6500, "cd": 26, "mdmg": 20,
		"mult": {T_HCAV: 200, T_LCAV: 200, T_RCAV: 150, T_BUILDING: 80},
		"rr": 35, "mr": 10, "los": 9000, "age": 99, "glow": true,
		"desc": "Aether-armored soldier born of the Surge.",
	},
	{
		"name": "Storm Rider", "short": "Storm Rider", "tags": T_HCAV | T_CAVALRY | T_MILITARY,
		"hp": 330, "speed": 300, "radius": 390, "cost": [0, 0, 0], "pop": 1, "time": 200,
		"atk": 26, "rng": 0, "cd": 13, "mdmg": 26,
		"mult": {T_SKIRM: 200, T_ARTILLERY: 250, T_VILLAGER: 150, T_LCAV: 150, T_BUILDING: 100},
		"rr": 30, "mr": 10, "los": 10000, "age": 99, "glow": true,
		"desc": "Lightning-crowned rider born of the Surge.",
	},
	{
		"name": "Glowstag", "short": "Glowstag", "tags": T_BEAST, "hp": 620,
		"speed": 240, "radius": 340, "cost": [160, 0, 0], "pop": 0, "time": 0,
		"atk": 30, "rng": 0, "cd": 14, "mdmg": 30, "mult": {T_VILLAGER: 150},
		"rr": 25, "mr": 15, "los": 5500, "age": 99, "glow": true,
		"desc": "An Aether-touched stag guarding an ancient shrine.",
	},
	{
		"name": "Crystalback", "short": "Crystalback", "tags": T_BEAST, "hp": 1100,
		"speed": 175, "radius": 430, "cost": [260, 0, 0], "pop": 0, "time": 0,
		"atk": 42, "rng": 0, "cd": 16, "mdmg": 42, "mult": {},
		"rr": 35, "mr": 25, "los": 5500, "age": 99, "glow": true,
		"desc": "A great bear with Aether crystals in its back. It guards the richest relics.",
	},
]

# --- Buildings ----------------------------------------------------------------
const B_TOWN_HALL := 0
const B_HOUSE := 1
const B_MILL := 2
const B_PLANTATION := 3
const B_BARRACKS := 4
const B_STABLE := 5
const B_FOUNDRY := 6
const B_OUTPOST := 7
const B_LODGE := 8
const B_STATION := 9
const B_VILLAGE := 10
const B_ARSENAL := 11
const B_MARKET := 12
const B_WELL_TOWER := 13
const B_WALL := 14
## Longest wall a single order can lay (tiles).
const WALL_MAX := 40

## Melee resistance of buildings without their own "mr" (percent).
const BUILDING_MR := 30

const BUILDINGS: Array[Dictionary] = [
	{
		"name": "Town Hall", "size": 4, "hp": 2600, "cost": [0, 600, 400], "time": 900,
		"pop": 10, "age": 1, "trains": [U_VILLAGER], "atk": 16, "rng": 7000, "cd": 20,
		"rr": 30, "mr": 50, "desc": "Trains Settlers and advances Ages. Fires on nearby enemies. Lose it and you have 60 seconds to raise a new one.",
	},
	{
		"name": "House", "size": 2, "hp": 800, "cost": [0, 100, 0], "time": 200, "pop": 10,
		"age": 1, "trains": [], "rr": 30, "desc": "Shelter that raises your population limit.",
	},
	{
		"name": "Mill", "size": 3, "hp": 1500, "cost": [0, 200, 0], "time": 280, "pop": 0,
		"age": 1, "trains": [], "src": SRC_MILL, "rr": 30, "desc": "Settlers gather food here forever.",
	},
	{
		"name": "Plantation", "size": 3, "hp": 1500, "cost": [0, 300, 0], "time": 320, "pop": 0,
		"age": 2, "trains": [], "src": SRC_PLANT, "rr": 30, "desc": "Settlers gather gold here forever.",
	},
	{
		"name": "Barracks", "size": 3, "hp": 2400, "cost": [0, 200, 0], "time": 320, "pop": 0,
		"age": 1, "trains": [U_PIKEGUARD, U_FUSILIER, U_CHASSEUR], "rr": 30,
		"desc": "Trains infantry.",
	},
	{
		"name": "Stable", "size": 3, "hp": 2400, "cost": [0, 250, 0], "time": 360, "pop": 0,
		"age": 2, "trains": [U_DRAGOON, U_CUIRASSIER], "rr": 30, "desc": "Trains cavalry.",
	},
	{
		"name": "Foundry", "size": 3, "hp": 2600, "cost": [0, 300, 150], "time": 420, "pop": 0,
		"age": 3, "trains": [U_FIELD_GUN, U_LONG_GUN], "rr": 30, "desc": "Casts artillery.",
	},
	{
		"name": "Outpost", "size": 2, "hp": 900, "cost": [0, 100, 50], "time": 220, "pop": 0,
		"age": 1, "trains": [], "atk": 12, "rng": 8000, "cd": 20, "rr": 40, "mr": 40,
		"desc": "Watchtower that fires on nearby enemies.",
	},
	{
		"name": "Trading Lodge", "size": 2, "hp": 1400, "cost": [0, 200, 0], "time": 250, "pop": 0,
		"age": 1, "trains": [], "socket": "native", "rr": 30,
		"desc": "Allies you with a native tribe: trains their warriors and grants a bonus. Build next to a native village.",
	},
	{
		"name": "Rail Station", "size": 2, "hp": 1600, "cost": [0, 200, 0], "time": 250, "pop": 0,
		"age": 1, "trains": [], "socket": "rail", "rr": 30,
		"desc": "Earns gold and Renown every time an Aether Rail caravan passes. Build on a rail socket.",
	},
	{
		"name": "Native Village", "size": 3, "hp": 99999, "cost": [0, 0, 0], "time": 1, "pop": 0,
		"age": 99, "trains": [], "rr": 100, "desc": "A free-folk settlement. Build a Trading Lodge beside it.",
	},
	{
		"name": "Arsenal", "size": 3, "hp": 2200, "cost": [0, 300, 0], "time": 340, "pop": 0,
		"age": 2, "trains": [], "rr": 30, "desc": "Researches Veteran and Guard upgrades for your army.",
	},
	{
		"name": "Market", "size": 3, "hp": 2000, "cost": [0, 250, 0], "time": 300, "pop": 0,
		"age": 1, "trains": [], "rr": 30, "desc": "Buy and sell resources for gold. Researches gathering techs.",
	},
	{
		"name": "Well Tower", "size": 2, "hp": 1800, "cost": [0, 200, 200], "time": 300, "pop": 0,
		"age": 3, "trains": [], "socket": "well", "rr": 40,
		"desc": "Draws Aether from a well. Aether powers special units and the Aether Surge.",
	},
	{
		"name": "Palisade", "size": 1, "hp": 700, "cost": [0, 8, 0], "time": 30, "pop": 0,
		"age": 1, "trains": [], "rr": 50, "wall": true,
		"desc": "Wall, laid as a line (8 wood per tile). Select a stretch between two posts to turn it into a gate.",
	},
]
## Buildings a Settler can construct, in command-card order.
const BUILD_MENU: Array[int] = [B_HOUSE, B_MILL, B_BARRACKS, B_MARKET, B_OUTPOST, B_WALL, B_LODGE, B_STATION,
	B_PLANTATION, B_STABLE, B_ARSENAL, B_FOUNDRY, B_WELL_TOWER]

# --- Technologies ---------------------------------------------------------------
## at: building that researches it. requires: tech index. tribe: lodge tribe.
const TECHS: Array[Dictionary] = [
	{"name": "Veteran Infantry", "at": B_ARSENAL, "age": 2, "cost": [200, 0, 150], "time": 280,
		"buff": {"tags": T_INFANTRY, "hp": 15, "atk": 15}, "desc": "Infantry +15% HP and attack"},
	{"name": "Veteran Cavalry", "at": B_ARSENAL, "age": 2, "cost": [200, 0, 200], "time": 280,
		"buff": {"tags": T_CAVALRY, "hp": 15, "atk": 15}, "desc": "Cavalry +15% HP and attack"},
	{"name": "Guard Infantry", "at": B_ARSENAL, "age": 3, "requires": 0, "cost": [400, 0, 300], "time": 380,
		"buff": {"tags": T_INFANTRY, "hp": 20, "atk": 20}, "desc": "Infantry +20% HP and attack"},
	{"name": "Guard Cavalry", "at": B_ARSENAL, "age": 3, "requires": 1, "cost": [400, 0, 400], "time": 380,
		"buff": {"tags": T_CAVALRY, "hp": 20, "atk": 20}, "desc": "Cavalry +20% HP and attack"},
	{"name": "Paper Cartridges", "at": B_ARSENAL, "age": 2, "cost": [150, 0, 150], "time": 240,
		"buff": {"tags": T_LINE | T_SKIRM, "hp": 0, "atk": 15}, "desc": "Musket and bow infantry +15% attack"},
	{"name": "Gunnery Drill", "at": B_ARSENAL, "age": 3, "cost": [0, 200, 300], "time": 300,
		"buff": {"tags": T_ARTILLERY, "hp": 10, "atk": 20}, "desc": "Artillery +10% HP, +20% attack"},
	{"name": "Tracking Hounds", "at": B_MARKET, "age": 1, "cost": [100, 100, 0], "time": 200,
		"gather": {SRC_HUNT: 15, SRC_BERRY: 10}, "desc": "+15% hunting, +10% berries"},
	{"name": "Steel Axes", "at": B_MARKET, "age": 1, "cost": [150, 0, 50], "time": 220,
		"gather": {SRC_TREE: 15}, "desc": "+15% woodcutting"},
	{"name": "Seed Drill", "at": B_MILL, "age": 1, "cost": [0, 200, 50], "time": 220,
		"gather": {SRC_MILL: 15}, "desc": "Mill farming +15%"},
	{"name": "Placer Mining", "at": B_MARKET, "age": 2, "cost": [250, 150, 0], "time": 260,
		"gather": {SRC_MINE: 20}, "desc": "+20% gold mining"},
	{"name": "Antler Lances", "at": B_LODGE, "tribe": 0, "age": 2, "cost": [150, 0, 150], "time": 240,
		"buff": {"tags": T_LCAV, "hp": 10, "atk": 25}, "desc": "Light cavalry +25% attack, +10% HP"},
	{"name": "Herd Lore", "at": B_LODGE, "tribe": 0, "age": 1, "cost": [100, 100, 0], "time": 200,
		"gather": {SRC_HUNT: 15}, "desc": "+15% hunting"},
	{"name": "Masterwork Barrels", "at": B_LODGE, "tribe": 1, "age": 2, "cost": [0, 150, 200], "time": 260,
		"buff": {"tags": T_ARTILLERY | T_LINE, "hp": 0, "atk": 15}, "desc": "Artillery and line infantry +15% attack"},
	{"name": "Deep Veins", "at": B_LODGE, "tribe": 1, "age": 1, "cost": [100, 100, 0], "time": 200,
		"gather": {SRC_MINE: 15}, "desc": "+15% gold mining"},
	{"name": "Crop Rotation", "at": B_MILL, "age": 2, "requires": 8, "cost": [0, 300, 150], "time": 280,
		"gather": {SRC_MILL: 20}, "desc": "Mill farming +20%"},
	{"name": "Fertilizer", "at": B_MILL, "age": 3, "requires": 14, "cost": [0, 500, 300], "time": 320,
		"gather": {SRC_MILL: 25}, "desc": "Mill farming +25%"},
	{"name": "Irrigation", "at": B_PLANTATION, "age": 2, "cost": [0, 250, 100], "time": 260,
		"gather": {SRC_PLANT: 15}, "desc": "Plantation +15%"},
	{"name": "Terraced Rows", "at": B_PLANTATION, "age": 3, "requires": 16, "cost": [0, 450, 250], "time": 320,
		"gather": {SRC_PLANT: 20}, "desc": "Plantation +20%"},
	{"name": "Bow Saws", "at": B_MARKET, "age": 2, "requires": 7, "cost": [200, 0, 150], "time": 260,
		"gather": {SRC_TREE: 20}, "desc": "Woodcutting +20%"},
	{"name": "Lumber Mills", "at": B_MARKET, "age": 3, "requires": 18, "cost": [350, 0, 300], "time": 320,
		"gather": {SRC_TREE: 25}, "desc": "Woodcutting +25%"},
	{"name": "Rifled Hunting", "at": B_MARKET, "age": 2, "requires": 6, "cost": [0, 150, 150], "time": 240,
		"gather": {SRC_HUNT: 20, SRC_BERRY: 15}, "desc": "Hunting +20%, berries +15%"},
	{"name": "Deep Shafts", "at": B_MARKET, "age": 3, "requires": 9, "cost": [350, 350, 0], "time": 320,
		"gather": {SRC_MINE: 25}, "desc": "Gold mining +25%"},
	{"name": "Sturdy Settlers", "at": B_TOWN_HALL, "age": 1, "cost": [100, 100, 0], "time": 200,
		"buff": {"tags": T_VILLAGER, "hp": 30, "atk": 30}, "desc": "Settlers +30% HP and attack"},
	{"name": "Town Watch", "at": B_TOWN_HALL, "age": 1, "cost": [0, 150, 50], "time": 200,
		"bstat": {"types": [B_TOWN_HALL, B_OUTPOST], "hp": 0, "atk": 30}, "desc": "Town Hall and Outpost attack +30%"},
	{"name": "Stone Halls", "at": B_TOWN_HALL, "age": 2, "cost": [0, 250, 200], "time": 280,
		"bstat": {"types": [B_TOWN_HALL], "hp": 40, "atk": 20}, "desc": "Town Hall +40% HP, +20% attack"},
	{"name": "Blockhouse", "at": B_OUTPOST, "age": 2, "cost": [0, 200, 100], "time": 240,
		"bstat": {"types": [B_OUTPOST], "hp": 60, "atk": 50}, "desc": "Outposts become Blockhouses: +60% HP, +50% attack"},
	{"name": "Veteran Pikeguards", "at": B_BARRACKS, "unit": U_PIKEGUARD, "age": 2, "cost": [150, 0, 150], "time": 240,
		"buff": {"tags": 0, "unit": U_PIKEGUARD, "hp": 20, "atk": 20}, "desc": "Pikeguards +20% HP and attack"},
	{"name": "Guard Pikeguards", "at": B_BARRACKS, "unit": U_PIKEGUARD, "age": 3, "requires": 26, "cost": [300, 0, 300], "time": 300,
		"buff": {"tags": 0, "unit": U_PIKEGUARD, "hp": 25, "atk": 25}, "desc": "Pikeguards +25% HP and attack"},
	{"name": "Veteran Fusiliers", "at": B_BARRACKS, "unit": U_FUSILIER, "age": 2, "cost": [150, 0, 150], "time": 240,
		"buff": {"tags": 0, "unit": U_FUSILIER, "hp": 20, "atk": 20}, "desc": "Fusiliers +20% HP and attack"},
	{"name": "Guard Fusiliers", "at": B_BARRACKS, "unit": U_FUSILIER, "age": 3, "requires": 28, "cost": [300, 0, 300], "time": 300,
		"buff": {"tags": 0, "unit": U_FUSILIER, "hp": 25, "atk": 25}, "desc": "Fusiliers +25% HP and attack"},
	{"name": "Veteran Chasseurs", "at": B_BARRACKS, "unit": U_CHASSEUR, "age": 2, "cost": [150, 0, 150], "time": 240,
		"buff": {"tags": 0, "unit": U_CHASSEUR, "hp": 20, "atk": 20}, "desc": "Chasseurs +20% HP and attack"},
	{"name": "Guard Chasseurs", "at": B_BARRACKS, "unit": U_CHASSEUR, "age": 3, "requires": 30, "cost": [300, 0, 300], "time": 300,
		"buff": {"tags": 0, "unit": U_CHASSEUR, "hp": 25, "atk": 25}, "desc": "Chasseurs +25% HP and attack"},
	{"name": "Veteran Steppe Musketeers", "at": B_BARRACKS, "unit": U_K_MUSKET, "age": 2, "cost": [150, 0, 150], "time": 240,
		"buff": {"tags": 0, "unit": U_K_MUSKET, "hp": 20, "atk": 20}, "desc": "Steppe Musketeers +20% HP and attack"},
	{"name": "Guard Steppe Musketeers", "at": B_BARRACKS, "unit": U_K_MUSKET, "age": 3, "requires": 32, "cost": [300, 0, 300], "time": 300,
		"buff": {"tags": 0, "unit": U_K_MUSKET, "hp": 25, "atk": 25}, "desc": "Steppe Musketeers +25% HP and attack"},
	{"name": "Veteran Steppe Archers", "at": B_BARRACKS, "unit": U_K_BOWMAN, "age": 2, "cost": [150, 0, 150], "time": 240,
		"buff": {"tags": 0, "unit": U_K_BOWMAN, "hp": 20, "atk": 20}, "desc": "Steppe Archers +20% HP and attack"},
	{"name": "Guard Steppe Archers", "at": B_BARRACKS, "unit": U_K_BOWMAN, "age": 3, "requires": 34, "cost": [300, 0, 300], "time": 300,
		"buff": {"tags": 0, "unit": U_K_BOWMAN, "hp": 25, "atk": 25}, "desc": "Steppe Archers +25% HP and attack"},
	{"name": "Veteran Dragoons", "at": B_STABLE, "unit": U_DRAGOON, "age": 2, "cost": [150, 0, 150], "time": 240,
		"buff": {"tags": 0, "unit": U_DRAGOON, "hp": 20, "atk": 20}, "desc": "Dragoons +20% HP and attack"},
	{"name": "Guard Dragoons", "at": B_STABLE, "unit": U_DRAGOON, "age": 3, "requires": 36, "cost": [300, 0, 300], "time": 300,
		"buff": {"tags": 0, "unit": U_DRAGOON, "hp": 25, "atk": 25}, "desc": "Dragoons +25% HP and attack"},
	{"name": "Veteran Cuirassiers", "at": B_STABLE, "unit": U_CUIRASSIER, "age": 2, "cost": [150, 0, 150], "time": 240,
		"buff": {"tags": 0, "unit": U_CUIRASSIER, "hp": 20, "atk": 20}, "desc": "Cuirassiers +20% HP and attack"},
	{"name": "Guard Cuirassiers", "at": B_STABLE, "unit": U_CUIRASSIER, "age": 3, "requires": 38, "cost": [300, 0, 300], "time": 300,
		"buff": {"tags": 0, "unit": U_CUIRASSIER, "hp": 25, "atk": 25}, "desc": "Cuirassiers +25% HP and attack"},
	{"name": "Veteran Saber Riders", "at": B_STABLE, "unit": U_K_SABER, "age": 2, "cost": [150, 0, 150], "time": 240,
		"buff": {"tags": 0, "unit": U_K_SABER, "hp": 20, "atk": 20}, "desc": "Saber Riders +20% HP and attack"},
	{"name": "Guard Saber Riders", "at": B_STABLE, "unit": U_K_SABER, "age": 3, "requires": 40, "cost": [300, 0, 300], "time": 300,
		"buff": {"tags": 0, "unit": U_K_SABER, "hp": 25, "atk": 25}, "desc": "Saber Riders +25% HP and attack"},
	{"name": "Veteran Horse Archers", "at": B_STABLE, "unit": U_K_HORSE_ARCHER, "age": 2, "cost": [150, 0, 150], "time": 240,
		"buff": {"tags": 0, "unit": U_K_HORSE_ARCHER, "hp": 20, "atk": 20}, "desc": "Horse Archers +20% HP and attack"},
	{"name": "Guard Horse Archers", "at": B_STABLE, "unit": U_K_HORSE_ARCHER, "age": 3, "requires": 42, "cost": [300, 0, 300], "time": 300,
		"buff": {"tags": 0, "unit": U_K_HORSE_ARCHER, "hp": 25, "atk": 25}, "desc": "Horse Archers +25% HP and attack"},
	{"name": "Veteran Ironhorn Lancers", "at": B_STABLE, "unit": U_K_IRONHORN, "age": 2, "cost": [150, 0, 150], "time": 240,
		"buff": {"tags": 0, "unit": U_K_IRONHORN, "hp": 20, "atk": 20}, "desc": "Ironhorn Lancers +20% HP and attack"},
	{"name": "Guard Ironhorn Lancers", "at": B_STABLE, "unit": U_K_IRONHORN, "age": 3, "requires": 44, "cost": [300, 0, 300], "time": 300,
		"buff": {"tags": 0, "unit": U_K_IRONHORN, "hp": 25, "atk": 25}, "desc": "Ironhorn Lancers +25% HP and attack"},
	{"name": "Veteran Field Guns", "at": B_FOUNDRY, "unit": U_FIELD_GUN, "age": 2, "cost": [0, 150, 200], "time": 240,
		"buff": {"tags": 0, "unit": U_FIELD_GUN, "hp": 20, "atk": 20}, "desc": "Field Guns +20% HP and attack"},
	{"name": "Guard Field Guns", "at": B_FOUNDRY, "unit": U_FIELD_GUN, "age": 3, "requires": 46, "cost": [0, 300, 400], "time": 300,
		"buff": {"tags": 0, "unit": U_FIELD_GUN, "hp": 25, "atk": 25}, "desc": "Field Guns +25% HP and attack"},
	{"name": "Veteran Long Guns", "at": B_FOUNDRY, "unit": U_LONG_GUN, "age": 2, "cost": [0, 150, 200], "time": 240,
		"buff": {"tags": 0, "unit": U_LONG_GUN, "hp": 20, "atk": 20}, "desc": "Long Guns +20% HP and attack"},
	{"name": "Guard Long Guns", "at": B_FOUNDRY, "unit": U_LONG_GUN, "age": 3, "requires": 48, "cost": [0, 300, 400], "time": 300,
		"buff": {"tags": 0, "unit": U_LONG_GUN, "hp": 25, "atk": 25}, "desc": "Long Guns +25% HP and attack"},
	{"name": "Veteran War-Ox Guns", "at": B_FOUNDRY, "unit": U_K_OX_GUN, "age": 2, "cost": [0, 150, 200], "time": 240,
		"buff": {"tags": 0, "unit": U_K_OX_GUN, "hp": 20, "atk": 20}, "desc": "War-Ox Guns +20% HP and attack"},
	{"name": "Guard War-Ox Guns", "at": B_FOUNDRY, "unit": U_K_OX_GUN, "age": 3, "requires": 50, "cost": [0, 300, 400], "time": 300,
		"buff": {"tags": 0, "unit": U_K_OX_GUN, "hp": 25, "atk": 25}, "desc": "War-Ox Guns +25% HP and attack"},
	{"name": "Stone Walls", "at": B_TOWN_HALL, "age": 2, "cost": [0, 200, 200], "time": 300,
		"bstat": {"types": [B_WALL], "hp": 150, "atk": 0}, "walls": true, "desc": "Palisades become stone walls: +150% HP"},
]
## Tech indices that make a unit line "Veteran" / "Guard" (for visuals).
const TECH_VET_INF := 0
const TECH_VET_CAV := 1
const TECH_GUARD_INF := 2
const TECH_GUARD_CAV := 3

# --- Native tribes --------------------------------------------------------------
const TRIBES: Array[Dictionary] = [
	{"name": "Antlered Nomads", "unit": U_ELK_LANCER, "gather": {SRC_HUNT: 15},
		"desc": "Trains Elk Lancers. +15% hunting."},
	{"name": "Hillforge Guild", "unit": U_IRONBEARD, "gather": {SRC_MINE: 15},
		"desc": "Trains Ironbeard Gunners. +15% gold mining."},
]

# --- Treasures ----------------------------------------------------------------
## guards: [[unit type, count], ...]  reward: same effect keys as cards, plus
## "renown" (amount).
const TREASURES: Array[Dictionary] = [
	{"name": "Abandoned Wagon", "guards": [[U_WOLF, 2]], "res": [0, 120, 0], "desc": "120 Wood"},
	{"name": "Trapper's Cache", "guards": [[U_WOLF, 2]], "res": [120, 0, 0], "desc": "120 Food"},
	{"name": "Bandit Hoard", "guards": [[U_BANDIT, 3]], "res": [0, 0, 150], "desc": "150 Gold"},
	{"name": "Ancient Shrine", "guards": [[U_GLOWSTAG, 1], [U_WOLF, 2]], "renown": 200, "desc": "200 Renown"},
	{"name": "Lost Settlers", "guards": [[U_BANDIT, 2], [U_WOLF, 1]], "units": [[U_VILLAGER, 2]], "desc": "2 Settlers"},
	{"name": "Relic of the Ancients", "guards": [[U_CRYSTALBACK, 1], [U_BEAR, 1], [U_BANDIT, 1]],
		"gather": {SRC_BERRY: 8, SRC_HUNT: 8, SRC_MILL: 8, SRC_TREE: 8, SRC_MINE: 8, SRC_PLANT: 8}, "desc": "+8% all gathering"},
]

# --- Aether Rail ----------------------------------------------------------------
const RAIL_CARTS := 3
const RAIL_SPEED := 160 ## milli-tiles per tick
const RAIL_GOLD: Array[int] = [0, 30, 45, 65] ## per pass, by route level
const RAIL_RENOWN: Array[int] = [0, 12, 18, 26]
const RAIL_LEVEL_NAMES: Array[String] = ["", "Wagon Road", "Steam Rail", "Aether Express"]
const RAIL_UPGRADE_COST: Array = [[0, 0, 0], [0, 0, 0], [0, 400, 200], [0, 700, 600]]

# --- Resource nodes -----------------------------------------------------------
const N_BERRY := 0
const N_DEER := 1 ## elk
const N_MINE := 2
const N_TURKEY := 3
const N_BISON := 4
const N_MOOSE := 5
const N_CARIBOU := 6

## Game animals (src SRC_HUNT) each carry their own food, as in AoE3:
## turkey 200, elk and caribou 300, moose 400, bison 800.
const NODES: Array[Dictionary] = [
	{"name": "Berry Bush", "src": SRC_BERRY, "amount": 350, "size": 1, "blocks": true},
	{"name": "Elk", "src": SRC_HUNT, "amount": 300, "size": 1, "blocks": false},
	{"name": "Gold Mine", "src": SRC_MINE, "amount": 3000, "size": 2, "blocks": true},
	{"name": "Turkey", "src": SRC_HUNT, "amount": 200, "size": 1, "blocks": false},
	{"name": "Bison", "src": SRC_HUNT, "amount": 800, "size": 1, "blocks": false},
	{"name": "Moose", "src": SRC_HUNT, "amount": 400, "size": 1, "blocks": false},
	{"name": "Caribou", "src": SRC_HUNT, "amount": 300, "size": 1, "blocks": false},
]


## True for animals that are hunted (shot first, then butchered).
static func is_hunt(node_type: int) -> bool:
	return int(NODES[node_type]["src"]) == SRC_HUNT

# --- Capital cards ------------------------------------------------------------
## Effects: res [f,w,g] | units [[type, n], ...] | gather {src: pct}
##          buff {"tags": mask, "hp": pct, "atk": pct} | bld_hp pct
const CARDS: Array[Dictionary] = [
	{"name": "Provisions", "age": 1, "res": [300, 0, 0], "desc": "300 Food"},
	{"name": "Timber Barge", "age": 1, "res": [0, 300, 0], "desc": "300 Wood"},
	{"name": "Colonists", "age": 1, "units": [[U_VILLAGER, 3]], "desc": "3 Settlers"},
	{"name": "Royal Hunt", "age": 1, "gather": {SRC_HUNT: 15, SRC_BERRY: 15}, "desc": "+15% hunting and berry gathering"},
	{"name": "Surveyed Forests", "age": 1, "gather": {SRC_TREE: 15}, "desc": "+15% woodcutting"},
	{"name": "Pike Levy", "age": 1, "units": [[U_PIKEGUARD, 5]], "desc": "5 Pikeguards"},
	{"name": "Lumber Fleet", "age": 2, "res": [0, 600, 0], "desc": "600 Wood"},
	{"name": "Royal Treasury", "age": 2, "res": [0, 0, 500], "desc": "500 Gold"},
	{"name": "Fusilier Company", "age": 2, "units": [[U_FUSILIER, 5]], "desc": "5 Fusiliers"},
	{"name": "Dragoon Troop", "age": 2, "units": [[U_DRAGOON, 3]], "desc": "3 Dragoons"},
	{"name": "Bayonet Drill", "age": 2, "buff": {"tags": T_INFANTRY, "hp": 15, "atk": 15}, "desc": "Infantry +15% HP and attack"},
	{"name": "Mill Charters", "age": 2, "gather": {SRC_MILL: 20, SRC_PLANT: 20}, "desc": "+20% Mill and Plantation gathering"},
	{"name": "Settler Wagon Train", "age": 2, "units": [[U_VILLAGER, 5]], "desc": "5 Settlers"},
	{"name": "Crown Gold", "age": 3, "res": [0, 0, 1000], "desc": "1000 Gold"},
	{"name": "Founders' Gift", "age": 3, "units": [[U_FIELD_GUN, 2]], "desc": "2 Field Guns"},
	{"name": "Cuirassier Squadron", "age": 3, "units": [[U_CUIRASSIER, 4]], "desc": "4 Cuirassiers"},
	{"name": "Fortified Masonry", "age": 3, "bld_hp": 40, "desc": "Buildings +40% HP"},
	{"name": "Veteran Drill", "age": 3, "buff": {"tags": T_MILITARY, "hp": 20, "atk": 20}, "desc": "All military +20% HP and attack"},
	# Kossar Hosts (18+)
	{"name": "Herder Families", "age": 1, "units": [[U_K_HERDER, 3]], "desc": "3 Herders"},
	{"name": "Steppe Hunt", "age": 1, "gather": {SRC_HUNT: 20, SRC_BERRY: 10}, "desc": "+20% hunting, +10% berries"},
	{"name": "Musket Levy", "age": 1, "units": [[U_K_MUSKET, 5]], "desc": "5 Steppe Musketeers"},
	{"name": "Khan's Tribute", "age": 2, "res": [0, 0, 500], "desc": "500 Gold"},
	{"name": "Saber Band", "age": 2, "units": [[U_K_SABER, 4]], "desc": "4 Saber Riders"},
	{"name": "Horse Archer Troop", "age": 2, "units": [[U_K_HORSE_ARCHER, 3]], "desc": "3 Horse Archers"},
	{"name": "Hardy Steppe Horses", "age": 2, "buff": {"tags": T_CAVALRY, "hp": 15, "atk": 10}, "desc": "Cavalry +15% HP, +10% attack"},
	{"name": "Herder Clans", "age": 2, "units": [[U_K_HERDER, 5]], "desc": "5 Herders"},
	{"name": "Silk Road Gold", "age": 3, "res": [0, 0, 1000], "desc": "1000 Gold"},
	{"name": "War-Ox Train", "age": 3, "units": [[U_K_OX_GUN, 2]], "desc": "2 War-Ox Guns"},
	{"name": "Ironhorn Host", "age": 3, "units": [[U_K_IRONHORN, 4]], "desc": "4 Ironhorn Lancers"},
	{"name": "Stockade Walls", "age": 3, "bld_hp": 40, "desc": "Buildings +40% HP"},
	{"name": "Kurultai Veterans", "age": 3, "buff": {"tags": T_MILITARY, "hp": 18, "atk": 18}, "desc": "All military +18% HP and attack"},
	# Shared (31-32)
	{"name": "Hunting Dogs", "age": 1, "gather": {SRC_HUNT: 10, SRC_BERRY: 10}, "desc": "+10% hunting and berries"},
	{"name": "Coin Purse", "age": 1, "res": [0, 0, 150], "desc": "150 Gold"},
	# Aurelian pool extras (33-42)
	{"name": "Militia Muster", "age": 1, "units": [[U_PIKEGUARD, 3]], "desc": "3 Pikeguards"},
	{"name": "Pike Reserves", "age": 2, "units": [[U_PIKEGUARD, 8]], "desc": "8 Pikeguards"},
	{"name": "Chasseur Company", "age": 2, "units": [[U_CHASSEUR, 5]], "desc": "5 Chasseurs"},
	{"name": "Cuirassier Escort", "age": 2, "units": [[U_CUIRASSIER, 2]], "desc": "2 Cuirassiers"},
	{"name": "Royal Gunners", "age": 3, "buff": {"tags": T_ARTILLERY, "hp": 20, "atk": 20}, "desc": "Artillery +20% HP and attack"},
	{"name": "Long Gun Battery", "age": 3, "units": [[U_LONG_GUN, 2]], "desc": "2 Long Guns"},
	{"name": "Dragoon Squadron", "age": 3, "units": [[U_DRAGOON, 5]], "desc": "5 Dragoons"},
	{"name": "Imperial Supply", "age": 3, "res": [600, 600, 0], "desc": "600 Food, 600 Wood"},
	{"name": "Aether Charter", "age": 3, "aether": 150, "desc": "150 Aether"},
	{"name": "Masons' Guild", "age": 2, "bld_hp": 20, "desc": "Buildings +20% HP"},
	# Kossar pool extras (43-52)
	{"name": "Saber Scouts", "age": 1, "units": [[U_K_SABER, 2]], "desc": "2 Saber Riders"},
	{"name": "Archer Band", "age": 2, "units": [[U_K_BOWMAN, 5]], "desc": "5 Steppe Archers"},
	{"name": "Musket Host", "age": 2, "units": [[U_K_MUSKET, 8]], "desc": "8 Steppe Musketeers"},
	{"name": "Ironhorn Escort", "age": 2, "units": [[U_K_IRONHORN, 2]], "desc": "2 Ironhorn Lancers"},
	{"name": "Steppe Gunners", "age": 3, "buff": {"tags": T_ARTILLERY, "hp": 20, "atk": 20}, "desc": "Artillery +20% HP and attack"},
	{"name": "Horse Archer Host", "age": 3, "units": [[U_K_HORSE_ARCHER, 5]], "desc": "5 Horse Archers"},
	{"name": "Steppe Supply", "age": 3, "res": [600, 600, 0], "desc": "600 Food, 600 Wood"},
	{"name": "Thunder Charter", "age": 3, "aether": 150, "desc": "150 Aether"},
	{"name": "Herd Migration", "age": 2, "gather": {SRC_HUNT: 15, SRC_MILL: 10}, "desc": "+15% hunting, +10% Mill"},
	{"name": "Felt Walls", "age": 2, "bld_hp": 20, "desc": "Buildings +20% HP"},
]

# --- Atamans: the Kossar choose a war-leader when advancing an Age. Their
# boons are lasting bonuses more often than one-off gifts.
const ATAMANS: Dictionary = {
	2: [
		{"name": "Ataman of the Herds", "gather": {SRC_HUNT: 15, SRC_BERRY: 15, SRC_MILL: 15}, "desc": "+15% food gathering"},
		{"name": "Ataman of Riders", "buff": {"tags": T_CAVALRY, "hp": 12, "atk": 12}, "desc": "Cavalry +12% HP and attack"},
		{"name": "Ataman of Raiders", "units": [[U_K_SABER, 4]], "desc": "4 Saber Riders"},
	],
	3: [
		{"name": "Ataman of Gold", "gather": {SRC_MINE: 20, SRC_PLANT: 20}, "desc": "+20% gold gathering"},
		{"name": "Ataman of Guns", "units": [[U_K_OX_GUN, 2]], "desc": "2 War-Ox Guns"},
		{"name": "Grand Ataman", "buff": {"tags": T_MILITARY, "hp": 10, "atk": 10}, "desc": "All military +10% HP and attack"},
	],
}

# --- Ministers (chosen when advancing an Age) ----------------------------------
const MINISTERS: Dictionary = {
	2: [
		{"name": "The Quartermaster", "res": [0, 600, 0], "desc": "600 Wood"},
		{"name": "The Governor", "units": [[U_VILLAGER, 5]], "desc": "5 Settlers"},
		{"name": "The Captain", "units": [[U_FUSILIER, 4]], "desc": "4 Fusiliers"},
	],
	3: [
		{"name": "The Treasurer", "res": [0, 0, 1000], "desc": "1000 Gold"},
		{"name": "The Master Founder", "units": [[U_FIELD_GUN, 1], [U_LONG_GUN, 1]], "desc": "1 Field Gun, 1 Long Gun"},
		{"name": "The Marshal", "units": [[U_CUIRASSIER, 5]], "desc": "5 Cuirassiers"},
	],
}


## Damage multiplier (percent) from an attacker's mult table vs a target's tags.
## The largest matching bonus wins; otherwise the smallest matching malus.
static func mult_vs(mult: Dictionary, target_tags: int) -> int:
	var best := -1
	var worst := 100
	for tag: int in mult:
		if target_tags & tag:
			var m: int = mult[tag]
			if m > 100:
				best = maxi(best, m)
			else:
				worst = mini(worst, m)
	return best if best > 0 else worst


static func cost_text(cost: Array) -> String:
	var parts: PackedStringArray = []
	for r in 3:
		if int(cost[r]) > 0:
			parts.append("%d %s" % [cost[r], RES_NAMES[r][0]])
	return " ".join(parts) if parts.size() > 0 else "free"


# --- Factions -----------------------------------------------------------------
const F_AURELIAN := 0
const F_KOSSAR := 1

const FACTIONS: Array[Dictionary] = [
	{
		"name": "Aurelian Empire", "villager": U_VILLAGER, "leader": "Minister",
		"desc": "Disciplined musket lines, pikes and heavy guns. A steady, defensive economy.",
		"trains": {
			B_TOWN_HALL: [U_VILLAGER],
			B_BARRACKS: [U_PIKEGUARD, U_FUSILIER, U_CHASSEUR],
			B_STABLE: [U_DRAGOON, U_CUIRASSIER],
			B_FOUNDRY: [U_FIELD_GUN, U_LONG_GUN, U_AETHER_BATTERY],
		},
		"surge_unit": U_IRON_LEGION, "surge_name": "Iron Legion",
		"deck": [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 31, 32],
		"cards": [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 31, 32,
			33, 34, 35, 36, 37, 38, 39, 40, 41, 42],
		"names": {},
	},
	{
		"name": "Kossar Hosts", "villager": U_K_HERDER, "leader": "Ataman",
		"desc": "Fast steppe cavalry, early muskets and lasting Ataman bonuses. Raid, outmaneuver, overwhelm.",
		"trains": {
			B_TOWN_HALL: [U_K_HERDER],
			B_BARRACKS: [U_K_MUSKET, U_K_BOWMAN],
			B_STABLE: [U_K_SABER, U_K_HORSE_ARCHER, U_K_IRONHORN],
			B_FOUNDRY: [U_K_OX_GUN, U_LONG_GUN, U_THUNDER_WAGON],
		},
		"surge_unit": U_STORM_RIDER, "surge_name": "Storm Riders",
		"deck": [0, 1, 18, 19, 4, 20, 6, 21, 22, 23, 24, 11, 25, 26, 27, 28, 29, 30, 31, 32],
		"cards": [0, 1, 18, 19, 4, 20, 6, 21, 22, 23, 24, 11, 25, 26, 27, 28, 29, 30, 31, 32,
			43, 44, 45, 46, 47, 48, 49, 50, 51, 52],
		"names": {
			B_TOWN_HALL: "Great Yurt", B_HOUSE: "Yurt", B_BARRACKS: "War Camp",
			B_STABLE: "Horse Corral", B_FOUNDRY: "Gun Yard",
		},
	},
]


static func is_villager(type: int) -> bool:
	return (int(UNITS[type]["tags"]) & T_VILLAGER) != 0


static func building_name(type: int, faction: int) -> String:
	var names: Dictionary = FACTIONS[clampi(faction, 0, FACTIONS.size() - 1)]["names"]
	return names.get(type, BUILDINGS[type]["name"])


static func leaders(faction: int) -> Dictionary:
	return ATAMANS if faction == F_KOSSAR else MINISTERS


static func aether_cost(type: int) -> int:
	return int(UNITS[type].get("aether", 0))
