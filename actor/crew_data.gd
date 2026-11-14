extends RefCounted
class_name CrewData

enum CrewState {
	IDLE,
	RESTRAINED,
	OVERWATCH,
	HUNKERED_DOWN,
	ACTING,
	DEAD,
}
enum ActionType {
	PASS,
	UNSTRAP,
	MAN_SYSTEM,
	REPAIR,
	STRAP_IN,
	MOVE,
	HUNKER,
	SET_OVERWATCH,
	SHOOT,
	RELOAD,
	TAKE_DAMAGE,
	DIE,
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
const BASE_HEALTH : float = 50.0
const BASE_SKILL_POINTS : float = 160.0
const MAX_ACTION_POINTS : int = 2
const ACTION_POINT_COST : Dictionary[ActionType, int] = {
	ActionType.PASS: 0,
	ActionType.UNSTRAP: 1,
	ActionType.MAN_SYSTEM: 2,
	ActionType.REPAIR: 2,
	ActionType.STRAP_IN: 1,
	ActionType.MOVE: 1,
	ActionType.HUNKER: 2,
	ActionType.SET_OVERWATCH : 0,
	ActionType.SHOOT: 2,
	ActionType.RELOAD : 2,
	ActionType.TAKE_DAMAGE: 2,
	ActionType.DIE: 2,
}

var current_state : CrewState =  CrewState.IDLE
var current_action :  ActionType = ActionType.PASS
var current_action_points : int = 2
var current_cell : CellData = null
var line_of_sight_targets : Array[CrewData] = []
var max_health : float = BASE_HEALTH
var current_health : float = 0.0
var current_item : GameData.ItemType = GameData.ItemType.NO_ITEM
var current_ammo : int = 0
var current_kills : Array[CrewData] = []

var stats : Dictionary[StatType, Variant] = {
	StatType.HEALTH: 0.0, # current/max modifies effectiveness
	StatType.AGILITY: 0.0, # move distance and initiative
	StatType.MARKSMANSHIP: 0.0, # boarding phase shot chance mod
	StatType.MECHANICAL: 0.0, # repair modifier (combine with the system skill)
	StatType.GENERATORS: 0.0, # how much extra power when manning generator station to ship systems, encompases engine skill
	StatType.SENSORS: 0.0, # Scanning, ECM, ECCM, guidance effectiveness
	StatType.HELMESMANSHIP: 0.0, # navigaion advantage (combined with power to engines)
	StatType.SHIP_WEAPONS: 0.0, # ship weapons effectiveness
}
var name : String = ""
var id : String = ""
var level : int = 0
var xp : float = 0.0
var inventory : Dictionary[GameData.ItemType, int] = {
	GameData.ItemType.PISTOL : 1,
	GameData.ItemType.AMMO_PISTOL : 70,
}


static func generate() -> CrewData:
	var crew_member : CrewData = CrewData.new()
	crew_member.name = GameData.generate_crew_name()
	crew_member.id = crew_member.name + "_" + HelperModule.get_random_string(16)
	crew_member.level = 1
	crew_member.xp = 0.0
	var stat_list : Array[StatType] = crew_member.stats.keys().duplicate()
	stat_list.shuffle()
	var remaining_skill_points : float = BASE_SKILL_POINTS
	var remaining_stat_types : int = stat_list.size()
	for stat_type : StatType in stat_list:
		var stat_value : float = (remaining_skill_points / remaining_stat_types) * randf()
		crew_member.stats[stat_type] = stat_value
		remaining_skill_points -= stat_value
		remaining_stat_types -= 1
	while remaining_skill_points > 0.0:
		var stat_type : StatType = stat_list.pick_random()
		var stat_value : float = minf(remaining_skill_points, 1.0)
		crew_member.stats[stat_type] += stat_value
		remaining_skill_points -= stat_value
	crew_member.initialize_health()
	crew_member.equip_item()
	crew_member.reload_current_item()
	return crew_member

static func deserialize(data : Dictionary) -> CrewData:
	var crew_member : CrewData = CrewData.new()
	crew_member.id = data.get("id", HelperModule.get_random_string(16))
	crew_member.level = data.get("level", 1)
	crew_member.xp = data.get("xp", 0.0)
	var stat_list : Array[StatType] = crew_member.stats.keys().duplicate()
	for stat_type : StatType in stat_list:
		crew_member.stats[stat_type] = data.get("stats", {}).get(stat_type, BASE_SKILL_POINTS / stat_list.size())			
	crew_member.initialize_health()
	var serialized_inventory : Dictionary  = data.get("inventory", {})
	var deserialized_inventory : Dictionary[GameData.ItemType, int]
	var weapon : GameData.ItemType = GameData.ItemType.PISTOL
	for _item : int in serialized_inventory.keys():
		if GameData.is_valid_enum(GameData.EnumType.ItemType, _item):
			var item_type : GameData.ItemType = _item as GameData.ItemType
			deserialized_inventory[item_type] = GameData.ITEM_DATA[item_type][GameData.ItemAttribute.MAX_STACK] # refill ammo
			if GameData.ITEM_DATA[item_type][GameData.ItemAttribute.AMMO_TYPE] != GameData.ItemType.NO_ITEM:
				weapon = item_type
				
	crew_member.inventory = deserialized_inventory
	crew_member.equip_item(weapon)
	crew_member.reload_current_item()
	return crew_member

func serialize() -> Dictionary:
	var crew_dict : Dictionary = {}
	crew_dict["id"] = id
	crew_dict["level"] = level
	crew_dict["xp"] = xp
	crew_dict["stats"] = stats
	crew_dict["inventory"] = inventory
	return crew_dict



func can_take_action(action_type : ActionType, target_cell : CellData) -> bool:
	if current_state == CrewState.DEAD or not is_instance_valid(current_cell) or not is_instance_valid(target_cell):
		return false
	if action_type in [ActionType.PASS, ActionType.TAKE_DAMAGE, ActionType.DIE]:
		return true
	if (current_state == CrewState.ACTING or current_action_points <= 0):
		return false
	if current_state == CrewState.RESTRAINED and not action_type in [ActionType.UNSTRAP, ActionType.MAN_SYSTEM]:
		return false
	if current_state != CrewState.RESTRAINED and action_type == ActionType.UNSTRAP:
		return false
	if action_type == ActionType.RELOAD and not can_reload_current_item():
		return false
	#TODO check valid path
	if action_type == ActionType.MOVE and (target_cell == current_cell or is_instance_valid(target_cell.crew_member) or target_cell.cell_type in [CellData.CellType.WALL, CellData.CellType.EMPTY] or target_cell.cover_type == CellData.CoverType.HIGH):
		return false
	
	if action_type == ActionType.SHOOT and (line_of_sight_targets.is_empty() or not is_instance_valid(target_cell.crew_member) or not line_of_sight_targets.has(target_cell.crew_member) or target_cell.crew_member == self):
		return false
	return true

func take_action(action_type : ActionType, _target_cell : CellData) -> void:
	current_action_points -= ACTION_POINT_COST[action_type]
	current_action = action_type
	if action_type == ActionType.PASS or action_type == ActionType.TAKE_DAMAGE:
		return
	elif action_type == ActionType.SET_OVERWATCH:
		current_state = CrewState.OVERWATCH
	elif action_type == ActionType.HUNKER:
		current_state = CrewState.HUNKERED_DOWN
	elif action_type == ActionType.DIE:
		current_state = CrewState.DEAD
	else:
		current_state = CrewState.ACTING



func resolve_action(action_type : ActionType, target_cell : CellData, context : Dictionary = {}) -> void:
	current_action = ActionType.PASS
	if current_state == CrewState.DEAD or not is_instance_valid(current_cell) or not is_instance_valid(target_cell):
		return
	if action_type == ActionType.TAKE_DAMAGE:
		var killed : bool = take_damage(context)
		if killed:
			take_action(ActionType.DIE, target_cell)
		else:
			if current_state != CrewState.RESTRAINED:
				current_state = CrewState.IDLE
	elif action_type in [ActionType.STRAP_IN, ActionType.MAN_SYSTEM]:
		current_state = CrewState.RESTRAINED
	elif action_type in [ActionType.UNSTRAP, ActionType.SHOOT, ActionType.MOVE, ActionType.REPAIR, ActionType.RELOAD]:
		if action_type == ActionType.RELOAD:
			reload_current_item()
		current_state = CrewState.IDLE
	else:
		if OS.is_debug_build():
			printerr("Unexpected action type: " + str(action_type) + " to resolve for crew member: " + id + " current state: " + str(current_state))
	

func take_damage(context : Dictionary = {}) -> bool:
	var killed : bool = false
	var damage : float = context.get("damage", 0.0)
	current_health -= damage
	if current_health <= 0:
		killed = true
		current_health = 0.0

	return killed

func equip_item(item_type : GameData.ItemType = GameData.ItemType.PISTOL) -> void:
	current_item = item_type

func reload_current_item() -> void:
	var ammo_type : GameData.ItemType = GameData.ITEM_DATA[current_item][GameData.ItemAttribute.AMMO_TYPE]
	var ammo_capacity : int = GameData.ITEM_DATA[current_item][GameData.ItemAttribute.AMMO_CAPACITY]
	var to_load : int = ammo_capacity - current_ammo
	for item : GameData.ItemType in inventory:
		if item == ammo_type:
			var total_ammo : int = inventory[item]
			var ammo_to_load : int = min(total_ammo, to_load)
			inventory[item] -= ammo_to_load
			current_ammo += ammo_to_load
			if inventory[item] <= 0:
				var success : bool = inventory.erase(item)
				if OS.is_debug_build() and not success:
					printerr("Failed to remove item from inventory: " + GameData.convert_enum_to_string(GameData.EnumType.ItemType, item))
			break

func can_reload_current_item() -> bool:
	var ammo_type : GameData.ItemType = GameData.ITEM_DATA[current_item][GameData.ItemAttribute.AMMO_TYPE]
	if ammo_type == GameData.ItemType.NO_ITEM:
		return false
	for item : GameData.ItemType in inventory:
		if item == ammo_type:
			if inventory[item] <= 0:
				var success : bool = inventory.erase(item)
				if OS.is_debug_build() and not success:
					printerr("Failed to remove item from inventory: " + GameData.convert_enum_to_string(GameData.EnumType.ItemType, item))
				return false
			return true
	return false

func initialize_health() -> void:
	max_health = stats[StatType.HEALTH] + BASE_HEALTH
	current_health = max_health


#var health : float = 0.0 
#var agility : float = 0.0 
#var marksmanship : float = 0.0 
#var mechanical : float = 0.0 
#var generators : float = 0.0 
#var sensors : float = 0.0 
#var helmsmanship : float = 0.0 
#var ship_weapons : float = 0.0 