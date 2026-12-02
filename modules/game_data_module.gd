extends RefCounted
class_name GameData


enum ItemClass {
	NO_CLASS,
	WEAPON,
	AMMO,
}



const STRING_TO_ITEM_CLASS: Dictionary[String, ItemClass] = {
	"No Class" : ItemClass.NO_CLASS,
	"Weapon" : ItemClass.WEAPON,
	"Ammo" : ItemClass.AMMO,
}

enum ItemAttribute {
	NO_ATTRIBUTE,
	CLASS,
	AMMO_CAPACITY,
	MAX_STACK,
	BASE_DAMAGE,
	BASE_PENETRATION,
	ACCURACY_MOD,
	AMMO_TYPE,
	BULK,
	ICON,
	BURST_COUNT,
	SFX_TYPE,
	COST,
}

const STRING_TO_ITEM_ATTRIBUTE: Dictionary[String, ItemAttribute] = {
	"No Attribute" : ItemAttribute.NO_ATTRIBUTE,
	"Class" : ItemAttribute.CLASS,
	"Ammo Capacity" : ItemAttribute.AMMO_CAPACITY,
	"Max Stack" : ItemAttribute.MAX_STACK,
	"Base Damage" : ItemAttribute.BASE_DAMAGE,
	"Base Penetration" : ItemAttribute.BASE_PENETRATION,
	"Accuracy Modifier" : ItemAttribute.ACCURACY_MOD,
	"Ammo Type" : ItemAttribute.AMMO_TYPE,
	"Bulk" : ItemAttribute.BULK,
	"Icon" : ItemAttribute.ICON,
	"Burst Count" : ItemAttribute.BURST_COUNT,
	"SFX Type" : ItemAttribute.SFX_TYPE,
	"Cost" : ItemAttribute.COST,
}

enum ItemType {
	NO_ITEM,
	PISTOL,
	AMMO_PISTOL,
	SMG,
	AMMO_SMG,
	SHOTGUN,
	AMMO_SHOTGUN,
	CARBINE,
	AMMO_CARBINE,
	BATTLE_RIFLE,
	AMMO_BATTLE_RIFLE
}

const STRING_TO_ITEM_TYPE: Dictionary[String, ItemType] = {
	"No Item" : ItemType.NO_ITEM,
	"Pistol": ItemType.PISTOL,
	"Pistol Ammo": ItemType.AMMO_PISTOL,
	"SMG": ItemType.SMG,
	"SMG Ammo": ItemType.AMMO_SMG,
	"Shotgun": ItemType.SHOTGUN,
	"Shotgun Ammo": ItemType.AMMO_SHOTGUN,
	"Carbine": ItemType.CARBINE,
	"Carbine Ammo": ItemType.AMMO_CARBINE,
	"Battle Rifle": ItemType.BATTLE_RIFLE,
	"BR Ammo": ItemType.AMMO_BATTLE_RIFLE
}

static var ITEM_DATA : Dictionary[ItemType, Dictionary] = {
	ItemType.NO_ITEM					: {
		ItemAttribute.CLASS				: ItemClass.NO_CLASS,
		ItemAttribute.AMMO_CAPACITY		: 0,
		ItemAttribute.MAX_STACK			: 0,
		ItemAttribute.BASE_DAMAGE		: 0.0,
		ItemAttribute.BASE_PENETRATION	: 0.0,
		ItemAttribute.ACCURACY_MOD		: 0.0,
		ItemAttribute.AMMO_TYPE			: ItemType.NO_ITEM,
		ItemAttribute.BULK				: 0.0,
		ItemAttribute.ICON				: null,
		ItemAttribute.BURST_COUNT		: 0,
		ItemAttribute.SFX_TYPE			: GameManager.SFXType.NONE,
		ItemAttribute.COST				: 0.0,
	},
	ItemType.PISTOL					: {
		ItemAttribute.CLASS				: ItemClass.WEAPON,
		ItemAttribute.AMMO_CAPACITY		: 7,
		ItemAttribute.MAX_STACK			: 1,
		ItemAttribute.BASE_DAMAGE		: 25.0,
		ItemAttribute.BASE_PENETRATION	: 30.0,
		ItemAttribute.ACCURACY_MOD		: 0.6,
		ItemAttribute.AMMO_TYPE			: ItemType.AMMO_PISTOL,
		ItemAttribute.BULK				: 5.0,
		ItemAttribute.ICON				: preload("res://ui/equipment/pistol.png"),
		ItemAttribute.BURST_COUNT		: 1,
		ItemAttribute.SFX_TYPE			: GameManager.SFXType.PDC_SHORT,
		ItemAttribute.COST				: 700.0,
	},
	ItemType.AMMO_PISTOL			: {
		ItemAttribute.CLASS				: ItemClass.AMMO,
		ItemAttribute.AMMO_CAPACITY		: 0,
		ItemAttribute.MAX_STACK			: 70,
		ItemAttribute.BASE_DAMAGE		: 0.0,
		ItemAttribute.BASE_PENETRATION	: 0.0,
		ItemAttribute.ACCURACY_MOD		: 0.0,
		ItemAttribute.AMMO_TYPE			: ItemType.NO_ITEM,
		ItemAttribute.BULK				: 0.1,
		ItemAttribute.ICON				: preload("res://ui/equipment/pistol_ammo.png"),
		ItemAttribute.BURST_COUNT		: 0,
		ItemAttribute.SFX_TYPE			: GameManager.SFXType.NONE,
		ItemAttribute.COST				: 0.7,
	},
	ItemType.SMG					: {
		ItemAttribute.CLASS				: ItemClass.WEAPON,
		ItemAttribute.AMMO_CAPACITY		: 30,
		ItemAttribute.MAX_STACK			: 1,
		ItemAttribute.BASE_DAMAGE		: 17.0,
		ItemAttribute.BASE_PENETRATION	: 15.0,
		ItemAttribute.ACCURACY_MOD		: 0.4,
		ItemAttribute.AMMO_TYPE			: ItemType.AMMO_SMG,
		ItemAttribute.BULK				: 15.0,
		ItemAttribute.ICON				: preload("res://ui/equipment/smg.png"),
		ItemAttribute.BURST_COUNT		: 3,
		ItemAttribute.SFX_TYPE			: GameManager.SFXType.PDC_LONG,
		ItemAttribute.COST				: 2000.0,
	},
	ItemType.AMMO_SMG				: {
		ItemAttribute.CLASS				: ItemClass.AMMO,
		ItemAttribute.AMMO_CAPACITY		: 0,
		ItemAttribute.MAX_STACK			: 270,
		ItemAttribute.BASE_DAMAGE		: 0.0,
		ItemAttribute.BASE_PENETRATION	: 0.0,
		ItemAttribute.ACCURACY_MOD		: 0.0,
		ItemAttribute.AMMO_TYPE			: ItemType.NO_ITEM,
		ItemAttribute.BULK				: 0.05,
		ItemAttribute.ICON				: preload("res://ui/equipment/smg_ammo.png"),
		ItemAttribute.BURST_COUNT		: 0,
		ItemAttribute.SFX_TYPE			: GameManager.SFXType.NONE,
		ItemAttribute.COST				: 0.6,
	},
	ItemType.SHOTGUN				: {
		ItemAttribute.CLASS				: ItemClass.WEAPON,
		ItemAttribute.AMMO_CAPACITY		: 8,
		ItemAttribute.MAX_STACK			: 1,
		ItemAttribute.BASE_DAMAGE		: 75.0,
		ItemAttribute.BASE_PENETRATION	: 5.0,
		ItemAttribute.ACCURACY_MOD		: 0.2,
		ItemAttribute.AMMO_TYPE			: ItemType.AMMO_SHOTGUN,
		ItemAttribute.BULK				: 35.0,
		ItemAttribute.ICON				: preload("res://ui/equipment/shotgun.png"),
		ItemAttribute.BURST_COUNT		: 1,
		ItemAttribute.SFX_TYPE			: GameManager.SFXType.PDC_SHORT,
		ItemAttribute.COST				: 700.0,
	},
	ItemType.AMMO_SHOTGUN			: {
		ItemAttribute.CLASS				: ItemClass.AMMO,
		ItemAttribute.AMMO_CAPACITY		: 0,
		ItemAttribute.MAX_STACK			: 40,
		ItemAttribute.BASE_DAMAGE		: 0.0,
		ItemAttribute.BASE_PENETRATION	: 0.0,
		ItemAttribute.ACCURACY_MOD		: 0.0,
		ItemAttribute.AMMO_TYPE			: ItemType.NO_ITEM,
		ItemAttribute.BULK				: 0.15,
		ItemAttribute.ICON				: preload("res://ui/equipment/shotgun_ammo.png"),
		ItemAttribute.BURST_COUNT		: 0,
		ItemAttribute.SFX_TYPE			: GameManager.SFXType.NONE,
		ItemAttribute.COST				: 0.5,
	},
	ItemType.CARBINE				: {
		ItemAttribute.CLASS				: ItemClass.WEAPON,
		ItemAttribute.AMMO_CAPACITY		: 30,
		ItemAttribute.MAX_STACK			: 1,
		ItemAttribute.BASE_DAMAGE		: 45.0,
		ItemAttribute.BASE_PENETRATION	: 60.0,
		ItemAttribute.ACCURACY_MOD		: 0.9,
		ItemAttribute.AMMO_TYPE			: ItemType.AMMO_CARBINE,
		ItemAttribute.BULK				: 25.0,
		ItemAttribute.ICON				: preload("res://ui/equipment/carbine.png"),
		ItemAttribute.BURST_COUNT		: 2,
		ItemAttribute.SFX_TYPE			: GameManager.SFXType.PDC_SHORT,
		ItemAttribute.COST				: 3000.0,
	},
	ItemType.AMMO_CARBINE			: {
		ItemAttribute.CLASS				: ItemClass.AMMO,
		ItemAttribute.AMMO_CAPACITY		: 0,
		ItemAttribute.MAX_STACK			: 120,
		ItemAttribute.BASE_DAMAGE		: 0.0,
		ItemAttribute.BASE_PENETRATION	: 0.0,
		ItemAttribute.ACCURACY_MOD		: 0.0,
		ItemAttribute.AMMO_TYPE			: ItemType.NO_ITEM,
		ItemAttribute.BULK				: 0.07,
		ItemAttribute.ICON				: preload("res://ui/equipment/carbine_ammo.png"),
		ItemAttribute.BURST_COUNT		: 0,
		ItemAttribute.SFX_TYPE			: GameManager.SFXType.NONE,
		ItemAttribute.COST				: 1.0,
	},
	ItemType.BATTLE_RIFLE			: {
		ItemAttribute.CLASS				: ItemClass.WEAPON,
		ItemAttribute.AMMO_CAPACITY		: 20,
		ItemAttribute.MAX_STACK			: 1,
		ItemAttribute.BASE_DAMAGE		: 60,
		ItemAttribute.BASE_PENETRATION	: 80.0,
		ItemAttribute.ACCURACY_MOD		: 0.8,
		ItemAttribute.AMMO_TYPE			: ItemType.AMMO_BATTLE_RIFLE,
		ItemAttribute.BULK				: 45.0,
		ItemAttribute.ICON				: preload("res://ui/equipment/battle_rifle.png"),
		ItemAttribute.BURST_COUNT		: 1,
		ItemAttribute.SFX_TYPE			: GameManager.SFXType.PDC_SHORT,
		ItemAttribute.COST				: 7000.0,
	},
	ItemType.AMMO_BATTLE_RIFLE		: {
		ItemAttribute.CLASS				: ItemClass.AMMO,
		ItemAttribute.AMMO_CAPACITY		: 0,
		ItemAttribute.MAX_STACK			: 100,
		ItemAttribute.BASE_DAMAGE		: 0.0,
		ItemAttribute.BASE_PENETRATION	: 0.0,
		ItemAttribute.ACCURACY_MOD		: 0.0,
		ItemAttribute.AMMO_TYPE			: ItemType.NO_ITEM,
		ItemAttribute.BULK				: 0.8,
		ItemAttribute.ICON				: preload("res://ui/equipment/battle_rifle_ammo.png"),
		ItemAttribute.BURST_COUNT		: 0,
		ItemAttribute.SFX_TYPE			: GameManager.SFXType.NONE,
		ItemAttribute.COST				: 1.5,
	},
}

enum StatType {
	HEALTH,
	AGILITY,
	MARKSMANSHIP,
	MECHANICAL,
	GENERATORS,
	SENSORS,
	HELMESMANSHIP,
	SHIP_WEAPONS,
}

const STRING_TO_STAT_TYPE : Dictionary[String, StatType] = {
	"Health"		: StatType.HEALTH,
	"Agility"		: StatType.AGILITY,
	"Marksmanship"	: StatType.MARKSMANSHIP,
	"Mechanical"	: StatType.MECHANICAL,
	"Generators"	: StatType.GENERATORS,
	"Sensors"		: StatType.SENSORS,
	"Helmesmanship": StatType.HELMESMANSHIP,
	"Ship Weapons": StatType.SHIP_WEAPONS,
}

enum EnumType {
	ItemClass,
	ItemAttribute,
	ItemType,
	StatType,
}

const STRING_TO_ENUM_ARRAY : Array[Dictionary] = [
	STRING_TO_ITEM_CLASS,
	STRING_TO_ITEM_ATTRIBUTE,
	STRING_TO_ITEM_TYPE,
	STRING_TO_STAT_TYPE,
]
 
static var enum_to_string_array : Array[Dictionary] = []
	#ResourceType_to_string_dict,

static func initialize_enum_to_string_array() -> void:
	for dictionary : Dictionary in STRING_TO_ENUM_ARRAY:
		enum_to_string_array.append(invert_dictionary(dictionary))

static func invert_dictionary(dictionary: Dictionary) -> Dictionary:
	var inverted: Dictionary = {}
	for key : Variant in dictionary.keys():
		var value : Variant = dictionary[key]
		inverted[value] = key
	return inverted

static func normalize_enum(value : Variant) -> Variant:
	if value is String:
		var string_value : String = value
		string_value = string_value#.to_snake_case()
		for string_to_enum_dict : Dictionary in STRING_TO_ENUM_ARRAY:
			if string_to_enum_dict.get(string_value, null) != null:
				value = string_to_enum_dict[string_value]
				break

	elif value is Array:
		var value_array : Array = value
		var new_csv_array : Array = []
		var err : Error = new_csv_array.resize(value_array.size()) as Error
		if not err == OK:
			if OS.is_debug_build():
				printerr("⛔ERROR: Failed to resize new_csv_array to size: ", value_array.size(), " with error: ", err)
		var i : int = 0
		for item : Variant in value_array:
			item = normalize_enum(item)
			new_csv_array[i] = item
			i += 1
		value = new_csv_array
	elif value is Dictionary:
		var value_dict : Dictionary = value
		var new_csv_dict : Dictionary = {}
		for key : Variant in value_dict.keys():
			var normalized_key : Variant = normalize_enum(key)
			new_csv_dict[normalized_key] = normalize_enum(value[key])
		value = new_csv_dict
	return value

static func is_valid_enum(enum_type: EnumType, value : Variant) -> bool:
	if not value is int or value < 0:
		if OS.is_debug_build():
			printerr("⛔ERROR: Value is not an int or is negative for enum conversion: " + str(value))
			print_stack()
		return false
	if enum_type < 0 or enum_type >= STRING_TO_ENUM_ARRAY.size():
		if OS.is_debug_build():
			printerr("⛔ERROR: Invalid enum type: " + str(enum_type))
			print_stack()
		return false
	var enum_dict : Dictionary = STRING_TO_ENUM_ARRAY[enum_type]
	if not value < enum_dict.size():
		if OS.is_debug_build():
			printerr("⛔ERROR: Invalid value for enum type: " + str(enum_type) + ", value: " + str(value))
			print_stack()
		return false
	return true

static func convert_enum_to_string(enum_type: EnumType, enum_value : Variant) -> String:
	if enum_type < 0 or enum_type >= enum_to_string_array.size():
		if OS.is_debug_build():
			printerr("⛔ERROR: Invalid enum type: " + str(enum_type))
		return ""
	var dictionary : Dictionary = enum_to_string_array[enum_type]
	if not dictionary.has(enum_value):
		if OS.is_debug_build():
			printerr("⛔ERROR: Enum value not found in dictionary for type: " + str(enum_type) + ", value: " + str(enum_value) + ", allowed values: " + str(dictionary.keys()) + " and strings " + str(dictionary.values()))
			print_stack()
		return ""
	return dictionary[enum_value]

const PROFILE_TEMPLATE : Dictionary = {
	"profile_id" : "",
	"ship_name" : "",
	"crew" : [],
	"inventory" : {
		ItemType.PISTOL : 99,
		ItemType.SMG : 3,
		ItemType.CARBINE : 2,
		ItemType.SHOTGUN : 1,
		ItemType.BATTLE_RIFLE :1,
	},
	"money" : 1000.0,
	"created_at" : 0.0,
	"saved_at" : 0.0,
	"stats" : {
		"wins" : 0,
		"losses" : 0,
		"lost_crew" : [],
	}
}

const CREW_FIRST_NAMES : Array = [
	"Amos", "Naomi", "Alex", "James", "Roberta", "Josephus", "Camina", "Klaes", "Clarissa", "Anderson",
	"Silas", "Garrick", "Marcus", "Nathaniel", "Vance", "Kael", "Tarek", "Rourke", "Cassian", "Mercer",
	"Dev", "Orson", "Theron", "Gabriel", "Darius", "Soren", "Zane", "Wade", "Conrad", "Jonas",
	"Knox", "Kane", "Jax", "Sterling", "Ridley", "Dax", "Vanya", "Astrid", "Kira", "Sabine",
	"Mara", "Oksana", "Belen", "Tycho", "Vector", "Cross", "Kepler", "Rook", "Pike", "Harlan",
	"Tobin", "Severin", "Aurelian", "Cyras", "Mordain", "Caius", "Valerius", "Thaddeus", "Corvus", "Bram",
	"Dorian", "Elias", "Ephraim", "Felix", "Gideon", "Hadrian", "Hector", "Ignatius", "Jasper", "Julian",
	"Kellan", "Lucius", "Malcolm", "Magnus", "Orin", "Percival", "Quentin", "Rowan", "Samson", "Theodore",
	"Ulric", "Victor", "Wallace", "Xander", "Zachary", "Ambrose", "Belisard", "Callum", "Draker", "Evander"
]

const CREW_LAST_NAMES : Array = [
	"Vance", "Holden", "Chen", "Nagata", "Volkov", "Mercer", "Cross", "Krenshaw", "Vane", "Tycho",
	"Sterling", "Stryker", "Apex", "Vector", "Ironclad", "Coldwell", "Richter", "Carver", "Theron", "Brand",
	"Voss", "Frost", "Varga", "Solano", "Petrov", "Sinclair", "Calder", "Blackwood", "Hayes", "Novak",
	"Karr", "Drake", "Briggs", "Hale", "Thorne", "Steele", "Vex", "Rasmussen", "Proctor", "Graves",
	"Stern", "Kepler", "Castellan", "Kovacs", "O'Reilly", "Sovereign", "Kildare", "Bane", "Hawke", "Stroud",
	"Vanderbilt", "Ironwood", "Riggs", "Hardy", "Corvus", "Ashford", "Drummer", "Stanton", "Davenport", "Brunner",
	"Kaelen", "Blackwell", "Ironmark", "Steelwind", "Voidwright", "Ethercoil", "Fluxward", "Coreman", "Drivewright", "Hullmark",
	"Aftward", "Vectorborne", "Gridwell", "Relayman", "Thruster", "Burnside", "Riftward", "Gimbal", "Inertial", "Bulkhead"
]

const PORTRAIT_ARRAY : Array[String] = [
	"res://ui/portraits/male_0.png",
	"res://ui/portraits/male_1.png",
	"res://ui/portraits/male_2.png",
	"res://ui/portraits/male_3.png",
	"res://ui/portraits/male_4.png",
	"res://ui/portraits/male_5.png",
	"res://ui/portraits/male_6.png",
	"res://ui/portraits/male_7.png",
	"res://ui/portraits/male_8.png",
	"res://ui/portraits/male_9.png",
	"res://ui/portraits/male_10.png",
	"res://ui/portraits/male_11.png",
	"res://ui/portraits/male_12.png",
	"res://ui/portraits/male_13.png",
	"res://ui/portraits/male_14.png",
	"res://ui/portraits/male_15.png",
	"res://ui/portraits/male_16.png",
	"res://ui/portraits/male_17.png",
	"res://ui/portraits/male_18.png",
	"res://ui/portraits/male_19.png",
	"res://ui/portraits/male_20.png",
	"res://ui/portraits/male_21.png",
	"res://ui/portraits/male_22.png",
	"res://ui/portraits/male_23.png",
	"res://ui/portraits/male_24.png",
	"res://ui/portraits/male_25.png",
	"res://ui/portraits/male_26.png",
	"res://ui/portraits/female_0.png",
	"res://ui/portraits/female_1.png",
	"res://ui/portraits/female_2.png",
	"res://ui/portraits/female_3.png",
	"res://ui/portraits/female_4.png",
	"res://ui/portraits/female_5.png",
	"res://ui/portraits/female_6.png",
]

const SHIP_PREFIX : Array = [
	"Aegis", "Apex", "Archon", "Astro", "Astra", "Boreas", "Centauri", "Cerberus", "Chrono", "Cobalt",
	"Vector", "Dawn", "Eclipse", "Hyperion", "Iron", "Leviathan", "Zenith", "Obsidian", "Orion", "Nova",
	"Polaris", "Sol", "Stellar", "Tempest", "Vanguard", "Void", "Helios", "Titan", "Spectre", "Phantom",
	"Dread", "Talon", "Nebula", "Quantum", "Pulsar", "Crimson", "Solar", "Celestial", "Kinetic", "Thermal",
	"Inertial", "Null", "Prime", "Alpha", "Omega", "Atlas", "Hermes", "Prometheus", "Valiant", "Resolute",
	"Defiant", "Dauntless", "Endeavour", "Intrepid", "Vengeance", "Thunder", "Shadow", "Ghost", "Rogue", "Ironclad",
	"Hard", "Cold", "Steel", "Ashen", "Ebon", "Gale", "Frost", "Storm", "Grit", "Forge",
	"Corrid", "Trench", "Bastion", "Sentinel", "Warden", "Bulwark", "Vigil", "Beacon", "Flux", "Parallax"
]

const SHIP_SUFFIX_JOINED : Array = [
	"wing", "runner", "breaker", "forge", "star", "spire", "borne", "rider", "spear", "claw",
	"reach", "crest", "craft", "scout", "vanguard", "ward", "strike", "pulse", "bound", "lance",
	"blade", "keep", "hold", "drift", "vector", "weaver", "walker", "shaper", "seeker", "chaser",
	"hammer", "anvil", "hull", "core", "burn", "drive", "spark", "line", "mark", "trail",
	"ship", "vessel", "hauler", "miner", "freighter", "cutter", "skiff", "corvette", "frigate", "cruiser",
	"titan", "bastion", "bulwark", "station", "array", "platform", "outpost", "relay", "terminal", "hub",
	"complex", "depot", "vault", "dock", "yard", "foundry", "refinery", "furnace", "engine", "rig",
	"barge", "tender", "dredge", "tug", "spike", "shield", "ram", "breacher", "infiltrator", "interceptor"
]

const SHIP_SUFFIX_SPACED : Array = [
	" Heavy", " Class", " Protocol", " Prime", " Station", " Array", " Carrier", " Vanguard", " Runner", " Dreadnought",
	" Cruiser", " Frigate", " Corvette", " Cutter", " Hauler", " Rig", " Sentinel", " Platform", " Outpost", " Facility",
	" Hub", " Complex", " Terminal", " Bastion", " Citadel", " Relay", " Beacon", " Vector", " Apex", " Initiative",
	" Dynamics", " Corp", " Logistics", " Transport", " Interceptor", " Breacher", " Dread", " Titan", " Freighter", " Miner",
	" Dredge", " Barge", " Tender", " Skiff", " Vessel", " Craft", " Strike", " Force", " Armada", " Squadron",
	" Division", " Fleet", " Wing", " Command", " Core", " System", " Network", " Grid", " Matrix", " Engine",
	" Reactor", " Vault", " Depot", " Dock", " Drydock", " Yard", " Foundry", " Refinery", " Furnace", " Sanctum"
]

const BASE_ENCUMBERANCE_CAP : float = 100.0
#const BASE_XP_TO_LEVEL : float = 100.0
const MAX_CREW : int = 8
const BASE_MONEY_REWARD : float = 10000.0
const BASE_XP_REWARD : float = 100.0
const REROLL_CREW_COST : float = 1000.0


static func generate_crew_name() -> String: 
	var first_name : String = CREW_FIRST_NAMES.pick_random()
	var last_name : String  = CREW_LAST_NAMES.pick_random()
	return first_name + " " + last_name


static func get_portrait_texture(index : int) -> Texture2D:
	if index < 0 or index >= PORTRAIT_ARRAY.size():
		if OS.is_debug_build():
			printerr("Portrait index out of bounds: " + str(index))
		return null
	var portrait_path : String = PORTRAIT_ARRAY[index]
	var portrait_texture : Variant  = load(portrait_path)
	if portrait_texture is Texture2D:
		return portrait_texture
	else:
		if OS.is_debug_build():
			printerr("Invalid portrait texture for index: " + str(index))
	return null

# _ = Empty, W = Wall, F = Floor, L = Low Cover, H = High Cover
const BLUE_SHIP_STRUCTURE : Array[String] = [
	"_WWWWWWW__WWWW_________", # 0..22
	"WWFFFFFWWWWFFW_________", # 23..45
	"WFFFFFFFFFWFFWWWWWWWW__", # 46..68
	"WFFFFFFFFFWFFFWFFFFFWWW", # 69..91
	"WFFHHFFFFFFFFFFFFFFFFFW", # 92..114
	"WFFHHFFFFFFFFFFFLLLFFFW", # 115..137
	"WFFFFFFFFFWFFFWFFFFFWWW", # 138..160
	"WFFFFFFFFFWFFWWWWWWWW__", # 161..183
	"WWFFFFFWWWWFFW_________", # 184..206
	"_WWWWWWW__WWWW_________", # 207..229
]

# _ = None, G = Generator, W = Weapons, S = Sensors, H = Helm, A = Aux Seat, O = Objective, D = Door
const BLUE_SHIP_CELLS : Array[String] = [
	"___________DD__________", # 0..22   (11:D, 12:D)
	"__A_O_A________________", # 23..45  (25:A, 27:O, 29:A)
	"_A_____A_A_____________", # 46..68  (47:A, 54:A, 55:A)
	"_________A_A_A___W_____", # 69..91  (78:A, 80:A, 82:A, 86:W)
	"_____________________H_", # 92..114 (113:H)
	"_______________________", # 115..137
	"_____G_____A_A_A_A_A___", # 138..160 (143:G, 149:A, 151:A, 153:A, 155:A, 157:A)
	"_A______S______________", # 161..183 (162:A, 169:S)
	"__A___A________________", # 184..206 (186:A, 190:A)
	"___________DD__________", # 207..229 (218:D, 219:D)
]

# _ = None, N/E/W/S
const BLUE_SHIP_SEAT_DIR : Array[String] =  [
	"_______________________", # 0..22   (11:D, 12:D)
	"__E___W________________", # 23..45  (25:A, 27:O, 29:A)
	"_S_____S_S_____________", # 46..68  (47:A, 54:A, 55:A)
	"_________W_E_S___N_____", # 69..91  (78:A, 80:A, 82:A, 86:W)
	"_____________________E_", # 92..114 (113:H)
	"_______________________", # 115..137
	"_____W_____E_N_N_N_N___", # 138..160 (143:G, 149:A, 151:A, 153:A, 155:A, 157:A)
	"_N______S______________", # 161..183 (162:A, 169:S)
	"__E___W________________", # 184..206 (186:A, 190:A)
	"_______________________", # 207..229 (218:D, 219:D)
]


# _ = Empty, W = Wall, F = Floor, L = Low Cover, H = High Cover
const GREEN_SHIP_STRUCTURE : Array[String] = [
	"_____WWWWW____WWWW_____", # 0..22
	"WWWWWWFFFW___WWFFWWW___", # 23..45
	"WFFFFFFFFW__WWFFFFFWW__", # 46..68
	"WFFFFFFFFWWWWFFFFFFFWWW", # 69..91
	"WFFHHFFFFFFFFFFLLLFFFFW", # 92..114  (95-96:H, 107-109:L)
	"WFFHHFFFFFFFFFFFFFFFFFW", # 115..137 (118-119:H)
	"WFFFFFFFFWWWWFFFFFFFWWW", # 138..160
	"WFFFFFFFFW__WWFFFFFWW__", # 161..183
	"WWWWWWFFFW___WWFFWWW___", # 184..206
	"_____WWWWW____WWWW_____", # 207..229
]

# _ = None, G = Generator, W = Weapons, S = Sensors, H = Helm, A = Aux Seat, O = objective, D = door
const GREEN_SHIP_CELLS : Array[String] = [
	"_______________DD______", # 0..22   (15-16:D)
	"_______W_______________", # 23..45  (30:W)
	"_A_A_A________A__A_____", # 46..68  (47:A, 49:A, 51:A, 60:A, 63:A)
	"________A____A_____A___", # 69..91  (77:A, 82:A, 88:A)
	"_____________________H_", # 92..114 (113:H)
	"_______________________", # 115..137
	"_____G__A____A_____A___", # 138..160 (143:G, 146:A, 151:A, 157:A)
	"_A_AO_________A___S____", # 161..183 (162:A, 164:A, 165:O, 177:A, 179:S)
	"______A_A______________", # 184..206 (190:A, 192:A)
	"_______________DD______", # 207..229 (222-223:D)
]
# _ = None, N/E/W/S
const GREEN_SHIP_SEAT_DIR : Array[String] =  [
	"_______________________", # 0..22   (15-16:D)
	"_______N_______________", # 23..45  (30:W)
	"_S_S_S________S__S_____", # 46..68  (47:A, 49:A, 51:A, 60:A, 63:A)
	"________W____E_____S___", # 69..91  (77:A, 82:A, 88:A)
	"_____________________E_", # 92..114 (113:H)
	"_______________________", # 115..137
	"_____W__W____E_____W___", # 138..160 (143:G, 146:A, 151:A, 157:A)
	"_N_N__________N___S____", # 161..183 (162:A, 164:A, 165:O, 177:A, 179:S)
	"______E_W______________", # 184..206 (190:A, 192:A)
	"_______________________", # 207..229 (222-223:D)
]


static func generate_ship_name() -> String:
	var roll : float = randf()
	if roll < (float(SHIP_SUFFIX_JOINED.size()) / (float(SHIP_SUFFIX_JOINED.size()) + float(SHIP_SUFFIX_SPACED.size()))):

		return SHIP_PREFIX.pick_random() + SHIP_SUFFIX_JOINED.pick_random()
	return SHIP_PREFIX.pick_random() + SHIP_SUFFIX_SPACED.pick_random()


#static func xp_to_level_up(level : int) -> float:
#	return (BASE_XP_TO_LEVEL * (pow(float(level), 2)))
