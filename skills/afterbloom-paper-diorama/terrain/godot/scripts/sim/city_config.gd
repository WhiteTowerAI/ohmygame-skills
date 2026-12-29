extends RefCounted
class_name CityConfig
## Terrain constants and the placement fields used by the grid.
const TILE_SIZE: float = 4.0
const GRID_W: int = 28
const GRID_H: int = 28
const ORIGIN_X: float = -56.0
const ORIGIN_Z: float = -56.0
const PLATEAU_Y: float = 0.0
const WATER_Y: float = -1.35
const ROAD_TOP_Y: float = 0.032

# 96x96 4-Biome Floating Continent & 6x6 Territory Sectors (Step 9A)
const CONTINENT_W: int = 96
const CONTINENT_H: int = 96
const SECTOR_SIZE: int = 16
const SECTOR_COLS: int = 6
const SECTOR_ROWS: int = 6
const SECTOR_COUNT: int = 36

const BIOME_PLAINS: int = 0
const BIOME_JUNGLE: int = 1
const BIOME_CANYON: int = 2
const BIOME_DELTA: int = 3

const BIOME_NAMES: Dictionary = {
	0: "plains",
	1: "jungle",
	2: "canyon",
	3: "delta",
}

const BIOME_LABELS: Dictionary = {
	0: "Sunlit Plains",
	1: "Deep Jungle",
	2: "Stone Canyon",
	3: "River Delta",
}

# 4-bit cardinal road neighbor flags (Godot right-handed +Y up: N = -Z, E = +X, S = +Z, W = -X)
const BIT_N: int = 1
const BIT_E: int = 2
const BIT_S: int = 4
const BIT_W: int = 8
const STARTING_COINS: int = 120
const STARTING_TIMBER: int = 16
const COAL_SALE_PRICE: int = 18
const COPPER_SALE_PRICE: int = 26
const CRYSTAL_SALE_PRICE: int = 58
const COAL_SELL_THRESHOLD: int = 8
const COPPER_SELL_THRESHOLD: int = 6
const CRYSTAL_SELL_THRESHOLD: int = 4
const PHASE_DAY_END: float = 0.48
const PHASE_DUSK_START: float = 0.48
const PHASE_DUSK_END: float = 0.62
const PHASE_NIGHT_START: float = 0.62
const PHASE_NIGHT_END: float = 0.94
const PHASE_SLEEP_START: float = 0.60
const PHASE_SLEEP_EXTENDED_START: float = 0.71
const PHASE_SLEEP_END: float = 0.95
const PHASE_DAWN_START: float = 0.94
const PHASE_DAWN_END: float = 0.03
const MAX_ERA_LEVEL: int = 5
const BUILD_STATE_COMPLETE: String = "COMPLETE"
const MINERAL_COAL: String = "coal"
const MINERAL_COPPER: String = "copper"
const MINERAL_CRYSTAL: String = "crystal"
const CLIFF_DRILLER_VEIN_RANGE_TILES: int = 3

const WALL_MINERAL_META: Dictionary = {
	"coal": {
		"id": "coal",
		"label": "Anthracite Coal",
		"sale_price": COAL_SALE_PRICE,
		"sell_threshold": COAL_SELL_THRESHOLD,
		"era_required": 3,
		"default_vein_amount": 1200,
		"preferred_elev": 2,
	},
	"copper": {
		"id": "copper",
		"label": "Verdigris Copper",
		"sale_price": COPPER_SALE_PRICE,
		"sell_threshold": COPPER_SELL_THRESHOLD,
		"era_required": 3,
		"default_vein_amount": 1000,
		"preferred_elev": 2,
	},
	"crystal": {
		"id": "crystal",
		"label": "Aether Crystal",
		"sale_price": CRYSTAL_SALE_PRICE,
		"sell_threshold": CRYSTAL_SELL_THRESHOLD,
		"era_required": 4,
		"default_vein_amount": 600,
		"preferred_elev": 3,
	},
}
const CATALOG: Dictionary = {
	"road": {
		"id": "road",
		"name": "Flagstone Road",
		"category": "infrastructure",
		"footprint": Vector2i(1, 1),
		"rotatable": false,
		"cost_coins": 2,
		"cost_timber": 0,
		"protected": false,
		"era_required": 1,
	},
	"waystation": {
		"id": "waystation",
		"name": "Waystation Market",
		"category": "civic",
		"footprint": Vector2i(2, 2),
		"rotatable": true,
		"cost_coins": 0,
		"cost_timber": 0,
		"protected": true,
		"era_required": 1,
	},
	"cottage": {
		"id": "cottage",
		"name": "Limestone Cottage",
		"category": "housing",
		"footprint": Vector2i(2, 2),
		"rotatable": true,
		"cost_coins": 20,
		"cost_timber": 6,
		"protected": false,
		"era_required": 1,
	},
	"timber_camp": {
		"id": "timber_camp",
		"name": "Forester's Timber Camp",
		"category": "production",
		"footprint": Vector2i(2, 2),
		"rotatable": true,
		"cost_coins": 25,
		"cost_timber": 8,
		"protected": false,
		"era_required": 1,
	},
	"meadow_farm": {
		"id": "meadow_farm",
		"name": "Valley Meadow Farm",
		"category": "production",
		"footprint": Vector2i(3, 2),
		"rotatable": true,
		"cost_coins": 30,
		"cost_timber": 8,
		"protected": false,
		"era_required": 1,
	},
	"bridge": {
		"id": "bridge",
		"name": "Stone Arch Bridge",
		"category": "infrastructure",
		"footprint": Vector2i(1, 1),
		"rotatable": false,
		"cost_coins": 6,
		"cost_timber": 2,
		"protected": false,
		"era_required": 2,
	},
	"windmill": {
		"id": "windmill",
		"name": "Valley Windmill",
		"category": "artisan",
		"footprint": Vector2i(2, 2),
		"rotatable": true,
		"cost_coins": 45,
		"cost_timber": 12,
		"protected": false,
		"era_required": 2,
	},
	"bakery": {
		"id": "bakery",
		"name": "Hearthstone Bakery",
		"category": "artisan",
		"footprint": Vector2i(2, 2),
		"rotatable": true,
		"cost_coins": 55,
		"cost_timber": 14,
		"protected": false,
		"era_required": 2,
	},
	"garden_plaza": {
		"id": "garden_plaza",
		"name": "Fountain Square",
		"category": "civic",
		"footprint": Vector2i(2, 2),
		"rotatable": true,
		"cost_coins": 40,
		"cost_timber": 8,
		"protected": false,
		"era_required": 2,
	},
	"builders_yard": {
		"id": "builders_yard",
		"name": "Builder's Yard",
		"category": "civic",
		"footprint": Vector2i(2, 2),
		"rotatable": true,
		"cost_coins": 30,
		"cost_timber": 10,
		"protected": false,
		"era_required": 1,
	},
	"clinic": {
		"id": "clinic",
		"name": "Village Clinic",
		"category": "civic",
		"footprint": Vector2i(2, 2),
		"rotatable": true,
		"cost_coins": 45,
		"cost_timber": 10,
		"protected": false,
		"era_required": 2,
	},
	"school_primary": {
		"id": "school_primary",
		"name": "Primary School",
		"category": "education",
		"footprint": Vector2i(2, 2),
		"rotatable": true,
		"cost_coins": 35,
		"cost_timber": 10,
		"protected": false,
		"era_required": 1,
	},
	"school_junior": {
		"id": "school_junior",
		"name": "Junior School",
		"category": "education",
		"footprint": Vector2i(2, 2),
		"rotatable": true,
		"cost_coins": 55,
		"cost_timber": 14,
		"protected": false,
		"era_required": 2,
	},
	"research_institute": {
		"id": "research_institute",
		"name": "Research Institute",
		"category": "research",
		"footprint": Vector2i(2, 2),
		"rotatable": true,
		"cost_coins": 70,
		"cost_timber": 16,
		"protected": false,
		"era_required": 2,
	},
	"town_hall": {
		"id": "town_hall",
		"name": "Valley Town Hall",
		"category": "civic",
		"footprint": Vector2i(3, 2),
		"rotatable": true,
		"cost_coins": 95,
		"cost_timber": 22,
		"protected": false,
		"era_required": 3,
	},
	"school_senior": {
		"id": "school_senior",
		"name": "Senior High School",
		"category": "education",
		"footprint": Vector2i(3, 2),
		"rotatable": true,
		"cost_coins": 85,
		"cost_timber": 20,
		"protected": false,
		"era_required": 3,
	},
	"university": {
		"id": "university",
		"name": "Valley University",
		"category": "education",
		"footprint": Vector2i(3, 3),
		"rotatable": true,
		"cost_coins": 150,
		"cost_timber": 32,
		"protected": false,
		"era_required": 4,
	},
	"stone_quarry": {
		"id": "stone_quarry",
		"name": "Stone Quarry",
		"category": "production",
		"footprint": Vector2i(2, 2),
		"rotatable": true,
		"cost_coins": 22,
		"cost_timber": 6,
		"protected": false,
		"era_required": 1,
	},
	"sawmill": {
		"id": "sawmill",
		"name": "Timber Sawmill",
		"category": "production",
		"footprint": Vector2i(2, 2),
		"rotatable": true,
		"cost_coins": 36,
		"cost_timber": 10,
		"protected": false,
		"era_required": 2,
	},
	"iron_mine": {
		"id": "iron_mine",
		"name": "Iron Ore Mine",
		"category": "production",
		"footprint": Vector2i(2, 2),
		"rotatable": true,
		"cost_coins": 42,
		"cost_timber": 10,
		"protected": false,
		"era_required": 2,
	},
	"flowerbed": {
		"id": "flowerbed",
		"name": "Wildflower Bed",
		"category": "beautification",
		"footprint": Vector2i(1, 1),
		"rotatable": false,
		"cost_coins": 6,
		"cost_timber": 1,
		"protected": false,
		"era_required": 1,
	},
	"street_lantern": {
		"id": "street_lantern",
		"name": "Street Lantern",
		"category": "beautification",
		"footprint": Vector2i(1, 1),
		"rotatable": false,
		"cost_coins": 10,
		"cost_timber": 2,
		"protected": false,
		"era_required": 1,
	},
	"fire_station": {
		"id": "fire_station",
		"name": "Fire Station",
		"category": "civic",
		"footprint": Vector2i(2, 2),
		"rotatable": true,
		"cost_coins": 32,
		"cost_timber": 10,
		"protected": false,
		"era_required": 1,
	},
	"police_station": {
		"id": "police_station",
		"name": "Police Station",
		"category": "civic",
		"footprint": Vector2i(2, 2),
		"rotatable": true,
		"cost_coins": 45,
		"cost_timber": 10,
		"protected": false,
		"era_required": 2,
	},
	"hospital": {
		"id": "hospital",
		"name": "Valley Hospital",
		"category": "civic",
		"footprint": Vector2i(3, 2),
		"rotatable": true,
		"cost_coins": 85,
		"cost_timber": 12,
		"protected": false,
		"era_required": 3,
	},
	"cliff_driller": {
		"id": "cliff_driller",
		"name": "Cliffside Bore Rig",
		"category": "industry",
		"footprint": Vector2i(2, 2),
		"rotatable": true,
		"cost_coins": 42,
		"cost_timber": 14,
		"protected": false,
		"era_required": 3,
	},
	"sweeper_station": {
		"id": "sweeper_station",
		"name": "Street Sweeper Station",
		"category": "civic",
		"footprint": Vector2i(2, 2),
		"rotatable": true,
		"cost_coins": 20,
		"cost_timber": 10,
		"protected": false,
		"era_required": 1,
	},
	"market_stall": {
		"id": "market_stall",
		"name": "General Market Stall",
		"category": "commerce",
		"footprint": Vector2i(2, 2),
		"rotatable": true,
		"cost_coins": 24,
		"cost_timber": 8,
		"protected": false,
		"era_required": 1,
	},
	"teahouse": {
		"id": "teahouse",
		"name": "Cozy Teahouse",
		"category": "commerce",
		"footprint": Vector2i(2, 2),
		"rotatable": true,
		"cost_coins": 42,
		"cost_timber": 10,
		"protected": false,
		"era_required": 2,
	},
	"trading_post": {
		"id": "trading_post",
		"name": "Guild Trading Post",
		"category": "commerce",
		"footprint": Vector2i(2, 2),
		"rotatable": true,
		"cost_coins": 65,
		"cost_timber": 10,
		"protected": false,
		"era_required": 3,
	},
	"bathhouse": {
		"id": "bathhouse",
		"name": "Ghibli Bathhouse",
		"category": "commerce",
		"footprint": Vector2i(3, 2),
		"rotatable": true,
		"cost_coins": 95,
		"cost_timber": 14,
		"protected": false,
		"era_required": 3,
	},
	"power_coal": {
		"id": "power_coal",
		"name": "Coal Power Plant",
		"category": CATEGORY_UTILITIES,
		"footprint": Vector2i(3, 2),
		"rotatable": true,
		"cost_coins": 110,
		"cost_timber": 14,
		"protected": false,
		"era_required": 3,
	},
	"power_solar": {
		"id": "power_solar",
		"name": "Solar Collector Hall",
		"category": CATEGORY_UTILITIES,
		"footprint": Vector2i(3, 2),
		"rotatable": true,
		"cost_coins": 140,
		"cost_timber": 10,
		"protected": false,
		"era_required": 4,
	},
	"hover_pad": {
		"id": "hover_pad", "name": "Hovercar Pad", "category": "civic",
		"footprint": Vector2i(1,1), "rotatable": false, "cost_coins": 35,
		"cost_timber": 4, "cost_stone": 6, "cost_iron": 4, "resident_beds": 0,
		"era_required": 5, "tech_required": "applied_robotics",
	},
	"transit_terminal": {
		"id": "transit_terminal",
		"name": "Grand Transit Terminal",
		"category": "civic",
		"footprint": Vector2i(4, 4),
		"rotatable": false,
		"cost_coins": 220,
		"cost_timber": 12,
		"protected": false,
		"era_required": 5,
	},
	"glasshouse": {
		"id": "glasshouse",
		"name": "Glasshouse Gallery",
		"category": "civic",
		"footprint": Vector2i(4, 4),
		"rotatable": false,
		"cost_coins": 180,
		"cost_timber": 12,
		"protected": false,
		"era_required": 5,
	},
	"air_cleaner": {
		"id": "air_cleaner",
		"name": "Air Cleaner",
		"category": CATEGORY_UTILITIES,
		"footprint": Vector2i(3, 3),
		"rotatable": false,
		"cost_coins": 145,
		"cost_timber": 8,
		"protected": false,
		"era_required": 5,
	},
	"wind_turbine": {
		"id": "wind_turbine",
		"name": "Wind Turbine",
		"category": CATEGORY_UTILITIES,
		"footprint": Vector2i(2, 2),
		"rotatable": false,
		"cost_coins": 190,
		"cost_timber": 10,
		"protected": false,
		"era_required": 5,
	},
	"fusion_plant": {
		"id": "fusion_plant",
		"name": "Fusion Plant",
		"category": CATEGORY_UTILITIES,
		"footprint": Vector2i(4, 4),
		"rotatable": false,
		"cost_coins": 520,
		"cost_timber": 16,
		"protected": false,
		"era_required": 5,
	},
	"augmentation_clinic": {
		"id": "augmentation_clinic",
		"name": "Augmentation Clinic",
		"category": "civic",
		"footprint": Vector2i(3, 3),
		"rotatable": false,
		"cost_coins": 160,
		"cost_timber": 10,
		"protected": false,
		"era_required": 5,
	},
	"robotics_factory": {
		"id": "robotics_factory",
		"name": "Robotics Factory",
		"category": "industry",
		"footprint": Vector2i(3, 3),
		"rotatable": false,
		"cost_coins": 200,
		"cost_timber": 14,
		"protected": false,
		"era_required": 5,
	},
	"energy_storage": {
		"id": "energy_storage",
		"name": "Energy Storage Tower",
		"category": CATEGORY_UTILITIES,
		"footprint": Vector2i(2, 2),
		"rotatable": false,
		"cost_coins": 160,
		"cost_timber": 6,
		"protected": false,
		"era_required": 5,
	},
	"power_pylon": {
		"id": "power_pylon",
		"name": "Power Relay Pylon",
		"category": CATEGORY_UTILITIES,
		"footprint": Vector2i(1, 1),
		"rotatable": false,
		"cost_coins": 16,
		"cost_timber": 2,
		"protected": false,
		"era_required": 3,
	},
	"water_pump": {
		"id": "water_pump",
		"name": "Riverside Water Pump",
		"category": CATEGORY_UTILITIES,
		"footprint": Vector2i(2, 2),
		"rotatable": true,
		"cost_coins": 65,
		"cost_timber": 12,
		"protected": false,
		"era_required": 3,
	},
	"water_tower": {
		"id": "water_tower",
		"name": "Elevated Water Tower",
		"category": CATEGORY_UTILITIES,
		"footprint": Vector2i(1, 1),
		"rotatable": false,
		"cost_coins": 35,
		"cost_timber": 6,
		"protected": false,
		"era_required": 3,
	},
	"wifi_tower": {
		"id": "wifi_tower",
		"name": "Wireless Mesh Spire",
		"category": CATEGORY_UTILITIES,
		"footprint": Vector2i(1, 1),
		"rotatable": false,
		"cost_coins": 75,
		"cost_timber": 4,
		"protected": false,
		"era_required": 4,
	},
	"repair_shop": {
		"id": "repair_shop",
		"name": "Grid Repair Shop",
		"category": CATEGORY_UTILITIES,
		"footprint": Vector2i(2, 2),
		"rotatable": true,
		"cost_coins": 60,
		"cost_timber": 12,
		"protected": false,
		"era_required": 3,
	},
	"air_monitor": {
		"id": "air_monitor",
		"name": "Air Quality Monitor",
		"category": CATEGORY_UTILITIES,
		"footprint": Vector2i(1, 1),
		"rotatable": false,
		"cost_coins": 22,
		"cost_timber": 4,
		"protected": false,
		"era_required": 3,
	},
	"mixed_tower": {
		"id": "mixed_tower",
		"name": "Mixed-Use High-Rise",
		"category": CATEGORY_HOUSING,
		"footprint": Vector2i(2, 2),
		"rotatable": true,
		"cost_coins": 110,
		"cost_timber": 12,
		"protected": false,
		"era_required": 3,
	},
	"bus_depot": {
		"id": "bus_depot",
		"name": "Minibus Depot",
		"category": "civic",
		"footprint": Vector2i(2, 2),
		"rotatable": true,
		"cost_coins": 55,
		"cost_timber": 12,
		"protected": false,
		"era_required": 2,
	},
	"bus_stop": {
		"id": "bus_stop",
		"name": "Bus Stop",
		"category": "civic",
		"footprint": Vector2i(1, 1),
		"rotatable": false,
		"cost_coins": 14,
		"cost_timber": 4,
		"protected": false,
		"era_required": 2,
	},
	"garden_plot": {
		"id": "garden_plot",
		"name": "Soil Plot",
		"category": "homestead",
		"footprint": Vector2i(1, 1),
		"rotatable": false,
		"cost_coins": 4,
		"cost_timber": 0,
		"protected": false,
		"era_required": 1,
	},
	"pasture_plot": {
		"id": "pasture_plot",
		"name": "Pasture Fence",
		"category": "homestead",
		"footprint": Vector2i(1, 1),
		"rotatable": false,
		"cost_coins": 6,
		"cost_timber": 2,
		"protected": false,
		"era_required": 1,
	},
	"irrigation_pipe": {
		"id": "irrigation_pipe",
		"name": "Irrigation Pipe",
		"category": "homestead",
		"footprint": Vector2i(1, 1),
		"rotatable": false,
		"cost_coins": 5,
		"cost_timber": 0,
		"protected": false,
		"era_required": 1,
	},
	"irrigation_sprinkler": {
		"id": "irrigation_sprinkler",
		"name": "Garden Sprinkler",
		"category": "homestead",
		"footprint": Vector2i(1, 1),
		"rotatable": false,
		"cost_coins": 14,
		"cost_timber": 1,
		"protected": false,
		"era_required": 1,
	},
}
static func get_entry(item_id: String) -> Dictionary:
	return CATALOG.get(item_id, {})

static func get_rotated_footprint(item_id: String, rot_steps: int) -> Vector2i:
	var entry: Dictionary = CATALOG.get(item_id, {})
	if entry.is_empty():
		return Vector2i(1, 1)
	var fp: Vector2i = entry.get("footprint", Vector2i(1, 1))
	if posmod(rot_steps, 2) == 1:
		return Vector2i(fp.y, fp.x)
	return fp


static func era_to_roman(era: int) -> String:
	match era:
		1:
			return "I"
		2:
			return "II"
		3:
			return "III"
		4:
			return "IV"
		5:
			return "V"
		_:
			return str(era)


static func get_biome_name(biome_id: int) -> String:
	return str(BIOME_NAMES.get(biome_id, "plains"))


static func get_biome_label(biome_id: int) -> String:
	return str(BIOME_LABELS.get(biome_id, "Sunlit Plains"))


static func get_wall_mineral_meta(kind: String) -> Dictionary:
	var rec: Variant = WALL_MINERAL_META.get(kind, {})
	if rec is Dictionary:
		return (rec as Dictionary).duplicate(true)
	return {}
const CATEGORY_HOUSING: String = "housing"
const CATEGORY_UTILITIES: String = "utilities"
