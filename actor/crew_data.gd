extends RefCounted
class_name CrewData

enum CrewState {
	IDLE,
	RESTRAINED,
	SENSORS,
	GENERATOR,
	HELM,
	SHIP_WEAPONS,
	REPAIRING,
	OVERWATCH,
	HUNKERED_DOWN,
	ACTING,
	DEAD,
}
const CREW_STATE_TO_STRING : Dictionary[CrewState, String] = {
	CrewState.IDLE: "Idle",
	CrewState.RESTRAINED: "Restrained",
	CrewState.SENSORS: "Sensors",
	CrewState.GENERATOR: "Generator",
	CrewState.HELM: "Helm",
	CrewState.SHIP_WEAPONS: "Ship Weapons",
	CrewState.REPAIRING: "Repairing",
	CrewState.OVERWATCH: "Overwatch",
	CrewState.HUNKERED_DOWN: "Hunkered Down",
	CrewState.ACTING: "Acting",
	CrewState.DEAD: "Dead",
}
static func _state_string(state : CrewState) -> String:
	return CREW_STATE_TO_STRING[state]

const STATION_TO_CREW_STATE : Dictionary[CellData.CellType, CrewData.CrewState] = {
	CellData.CellType.GENERATOR_STATION: CrewData.CrewState.GENERATOR,
	CellData.CellType.SENSORS_STATION: CrewData.CrewState.SENSORS,
	CellData.CellType.WEAPONS_STATION: CrewData.CrewState.SHIP_WEAPONS,
	CellData.CellType.HELM_STATION: CrewData.CrewState.HELM,
	CellData.CellType.AUX_SEAT: CrewData.CrewState.RESTRAINED,
}
static func _crew_state_from_station(station : CellData.CellType) -> CrewState:
	if not STATION_TO_CREW_STATE.has(station):
		return CrewState.IDLE
	return STATION_TO_CREW_STATE[station]

static func is_restrained_state(state : CrewState) -> bool:
	return state in [
		CrewState.RESTRAINED,
		CrewState.GENERATOR,
		CrewState.SENSORS,
		CrewState.HELM,
		CrewState.SHIP_WEAPONS,
	]

enum ActionType {
	PASS,
	UNSTRAP,
	MAN_SYSTEM,
	REPAIR,
	STRAP_IN,
	INTERACT, # objective
	MOVE,
	HUNKER,
	SET_OVERWATCH,
	SHOOT,
	RELOAD,
	TAKE_DAMAGE,
	DIE,
}
const ACTION_TYPE_TO_STRING : Dictionary[ActionType, String] = {
	ActionType.PASS: "Pass",
	ActionType.UNSTRAP: "Unstrap",
	ActionType.MAN_SYSTEM: "Man System",
	ActionType.REPAIR: "Repair",
	ActionType.STRAP_IN: "Strap In",
	ActionType.INTERACT: "Interact",
	ActionType.MOVE: "Move",
	ActionType.HUNKER: "Hunker",
	ActionType.SET_OVERWATCH : "Set Overwatch",
	ActionType.SHOOT: "Shoot",
	ActionType.RELOAD : "Reload",
	ActionType.TAKE_DAMAGE: "Take Damage",
	ActionType.DIE: "Die",
}
static func _action_string(action_type : ActionType) -> String:
	return ACTION_TYPE_TO_STRING[action_type]

enum ActionCostTier {
	UNAVAILABLE, # Grey/disabled: 0 AP, insufficient AP, or invalid state
	REMAINS_AP,  # Blue/Cyan: valid action that leaves AP remaining
	ENDS_TURN,   # Yellow/Amber: valid action that reduces AP to 0 (or PASS)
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
	ActionType.INTERACT: 2,
	ActionType.MOVE: 1,
	ActionType.HUNKER: 2,
	ActionType.SET_OVERWATCH : 0,
	ActionType.SHOOT: 2,
	ActionType.RELOAD : 2,
	ActionType.TAKE_DAMAGE: 2,
	ActionType.DIE: 2,
}
const ENDS_ACTIVATION : Array[ActionType] = [
	ActionType.PASS,
	ActionType.SET_OVERWATCH,
	ActionType.HUNKER,
]

static func ends_unit_activation(action_type : ActionType) -> bool:
	return action_type in ENDS_ACTIVATION

static func is_turn_ending_action(action_type : ActionType) -> bool:
	return action_type in ENDS_ACTIVATION or ACTION_POINT_COST[action_type] >= MAX_ACTION_POINTS

static func _provokes_overwatch(action : ActionType) -> bool:
	return action in [ActionType.SHOOT, ActionType.MOVE, ActionType.INTERACT, ActionType.REPAIR, ActionType.MAN_SYSTEM, ActionType.UNSTRAP, ActionType.STRAP_IN]

var current_state : CrewState =  CrewState.IDLE:
	set(value):
		if current_state == value:
			return
		current_state = value
		state_changed.emit(current_state)
		#if OS.is_debug_build():
		#	print(crew_name + " state from " + _state_string(current_state) + " to " + _state_string(value))
		current_state = value
var current_action :  ActionType = ActionType.PASS:
	set(value):
		if OS.is_debug_build():
			print(crew_name + " action from " + _action_string(current_action) + " to " + _action_string(value))
		current_action = value

static var _next_overwatch_order_id : int = 1
var overwatch_order_id : int = -1

var current_action_points : int = MAX_ACTION_POINTS:
	set(value):
		if current_action_points == value:
			return
		current_action_points = value
		ap_changed.emit(current_action_points)

var current_cell : CellData = null
var line_of_sight_targets : Array[CrewData] = []
var max_health : float = BASE_HEALTH
var current_health : float = 0.0
var current_item : GameData.ItemType = GameData.ItemType.NO_ITEM
var current_ammo : int = 0
var has_objective : bool = false
var current_kills : Array[CrewData] = []
#var current_encumberance : float = 0.0

var stats : Dictionary[GameData.StatType, float] = {
	GameData.StatType.HEALTH: 0.0, # current/max modifies effectiveness
	GameData.StatType.AGILITY: 0.0, # move distance and initiative
	GameData.StatType.MARKSMANSHIP: 0.0, # boarding phase shot chance mod
	GameData.StatType.MECHANICAL: 0.0, # repair modifier (combine with the system skill)
	GameData.StatType.GENERATORS: 0.0, # how much extra power when manning generator station to ship systems, encompases engine skill
	GameData.StatType.SENSORS: 0.0, # Scanning, ECM, ECCM, guidance effectiveness
	GameData.StatType.HELMESMANSHIP: 0.0, # navigaion advantage (combined with power to engines)
	GameData.StatType.SHIP_WEAPONS: 0.0, # ship weapons effectiveness
}
var crew_name : String = ""
var id : String = ""
var portrait_index : int = 0
var level : int = 0
var xp : float = 0.0

#var inventory : Dictionary[GameData.ItemType, int] = {
#	GameData.ItemType.PISTOL : 1,
#	GameData.ItemType.AMMO_PISTOL : 70,
#}
signal state_changed(new_state : CrewState)
signal ap_changed(current_ap : int)
signal ammo_changed(current_ammo : int, max_ammo : int)
signal damaged(amount : float)
signal died


static func generate(_level : int = 1) -> CrewData:
	var crew_member : CrewData = CrewData.new()
	crew_member.crew_name = GameData.generate_crew_name()
	crew_member.id = crew_member.crew_name + "_" + HelperModule.get_random_string(16)
	crew_member.level = _level
	crew_member.xp = 0.0
	crew_member.portrait_index = HelperModule.deterministic_randi(0, GameData.PORTRAIT_ARRAY.size() - 1, crew_member.id)
	var stat_dict : Dictionary[GameData.StatType, float] = crew_member.stats.duplicate()
	crew_member.stats = generate_stats(stat_dict, crew_member.level)
	crew_member.initialize_health()
	crew_member.equip_item()
	crew_member.reload_current_item()
	#crew_member.calc_encumberance()
	return crew_member

static func generate_stats(stat_dict : Dictionary[GameData.StatType, float], _level : int = 1) -> Dictionary[GameData.StatType, float]:
	var stat_list : Array[GameData.StatType] = stat_dict.keys().duplicate()
	stat_list.shuffle()
	var remaining_skill_points : float = BASE_SKILL_POINTS
	var remaining_stat_types : int = stat_list.size()
	for stat_type : GameData.StatType in stat_list:
		var stat_value : float = (remaining_skill_points / remaining_stat_types) * randf()
		stat_dict[stat_type] = stat_value
		remaining_skill_points -= stat_value
		remaining_stat_types -= 1
	while remaining_skill_points > 0.0:
		var stat_type : GameData.StatType = stat_list.pick_random()
		var stat_value : float = minf(remaining_skill_points, 1.0)
		stat_dict[stat_type] += stat_value
		remaining_skill_points -= stat_value
	return stat_dict

static func deserialize(data : Dictionary) -> CrewData:
	var crew_member : CrewData = CrewData.new()
	crew_member.id = data.get("id", GameData.generate_crew_name()  + "_" +  HelperModule.get_random_string(16))
	crew_member.crew_name = crew_member.id.get_slice("_", 0)
	crew_member.level = data.get("level", 1)
	crew_member.xp = data.get("xp", 0.0)
	crew_member.portrait_index = HelperModule.deterministic_randi(0, GameData.PORTRAIT_ARRAY.size() - 1, crew_member.id)
	var _stat_dict : Variant = data.get("stats", {})
	var stat_parse_failed : bool = false
	if _stat_dict is Dictionary:
		var stat_dict : Dictionary = _stat_dict
		for _stat_type : Variant in stat_dict:
			if GameData.is_valid_enum(GameData.EnumType.StatType, _stat_type):
				var stat_type : GameData.StatType = _stat_type
				var _value : Variant = stat_dict[_stat_type]
				if _value is float:
					var value : float = _value
					crew_member.stats[stat_type] = value
				else:
					stat_parse_failed = true
					break
			else:
				stat_parse_failed = true
				break
			#crew_member.stats[stat_type] = data.get("stats", {}).get(stat_type, BASE_SKILL_POINTS / stat_list.size())			
	else:
		stat_parse_failed = true
	if stat_parse_failed:
		if OS.is_debug_build():
			printerr("Stat parse failed for " + crew_member.id)
		crew_member.stats = generate_stats(crew_member.stats, crew_member.level)
	crew_member.initialize_health()
	#var serialized_inventory : Dictionary  = data.get("inventory", {})
	#var deserialized_inventory : Dictionary[GameData.ItemType, int]
	var weapon : GameData.ItemType = data.get("current_item", GameData.ItemType.PISTOL)
	#for _item : int in serialized_inventory.keys():
	#	if GameData.is_valid_enum(GameData.EnumType.ItemType, _item):
	#		var item_type : GameData.ItemType = _item as GameData.ItemType
	#		deserialized_inventory[item_type] = GameData.ITEM_DATA[item_type][GameData.ItemAttribute.MAX_STACK] # refill ammo
	#		if GameData.ITEM_DATA[item_type][GameData.ItemAttribute.AMMO_TYPE] != GameData.ItemType.NO_ITEM:
	#			weapon = item_type
				
	#crew_member.inventory = deserialized_inventory
	crew_member.equip_item(weapon)
	crew_member.reload_current_item()
	#crew_member.calc_encumberance()
	return crew_member

func serialize() -> Dictionary:
	var crew_dict : Dictionary = {}
	crew_dict["id"] = id
	crew_dict["level"] = level
	crew_dict["xp"] = xp
	crew_dict["stats"] = stats
	crew_dict["current_item"] = current_item
	#crew_dict["inventory"] = inventory
	return crew_dict

func reset_state() -> void:
	initialize_health()
	reload_current_item()

	current_state =  CrewState.IDLE
	current_action  = ActionType.PASS

	current_action_points = 2
	current_cell = null
	has_objective = false
	current_kills = []

func can_take_action(action_type : ActionType, target_cell : CellData) -> bool:
	if current_state == CrewState.DEAD or not is_instance_valid(current_cell):# or not is_instance_valid(target_cell):
		return false
	if action_type in [ActionType.PASS, ActionType.TAKE_DAMAGE, ActionType.DIE]:
		return true
	if (current_state == CrewState.ACTING or current_action_points <= 0):
		return false
	if action_type in [ActionType.STRAP_IN, ActionType.MAN_SYSTEM]:
		return not CrewData.is_restrained_state(current_state)
	if action_type == ActionType.UNSTRAP:
		return CrewData.is_restrained_state(current_state)
	if action_type == ActionType.RELOAD:
		return can_reload_current_item()
	if not is_instance_valid(target_cell):
		return false
	var is_adjacent_or_same : bool = current_cell.world_coords.distance_to(target_cell.world_coords) <= 1.5
	match action_type:
		ActionType.MOVE:
			return target_cell != current_cell and not is_instance_valid(target_cell.crew_member) and target_cell.is_walkable()
		ActionType.SHOOT:
			return current_ammo > 0 and is_instance_valid(target_cell.crew_member) and line_of_sight_targets.has(target_cell.crew_member) and target_cell.crew_member != self
		ActionType.REPAIR:
			return is_adjacent_or_same and ShipData.CELL_TO_SYSTEM_TYPE.has(target_cell.cell_type)
		ActionType.STRAP_IN, ActionType.MAN_SYSTEM:
			return is_adjacent_or_same and target_cell.has_restraint() and (target_cell.crew_member == null or target_cell.crew_member == self)
		ActionType.INTERACT:
			return is_adjacent_or_same and target_cell.cell_type == CellData.CellType.OBJECTIVE

	return true

#TODO use this
func _is_on_or_orthogonal(target_cell : CellData) -> bool:
	var delta : Vector2i = (target_cell.world_coords - current_cell.world_coords).abs()
	return (delta.x + delta.y) <= 1

func take_action(action_type : ActionType, _target_cell : CellData) -> void:
	if action_type == ActionType.PASS:
		current_action = ActionType.PASS
		return

	# Any active command overrides prior OVERWATCH or HUNKERED_DOWN stances
	if current_state in [CrewState.OVERWATCH, CrewState.HUNKERED_DOWN]:
		current_state = CrewState.IDLE
		overwatch_order_id = -1

	if is_turn_ending_action(action_type):
		current_action_points = 0
	else:
		current_action_points = maxi(0, current_action_points - ACTION_POINT_COST[action_type])

	if _provokes_overwatch(action_type):
		current_action = action_type
		current_state = CrewState.ACTING
		return

	# Non-provoking instant actions finalize immediately
	current_action = ActionType.PASS
	match action_type:
		ActionType.RELOAD:
			reload_current_item()
		ActionType.HUNKER:
			current_state = CrewState.HUNKERED_DOWN
		ActionType.SET_OVERWATCH:
			current_state = CrewState.OVERWATCH
			overwatch_order_id = _next_overwatch_order_id
			_next_overwatch_order_id += 1
			
#from turn manager
func interrupt_action() -> void:
	current_action = ActionType.PASS
	if current_state == CrewState.ACTING:
		current_state = CrewState.IDLE


func resolve_action(action_type : ActionType, target_cell : CellData, context : Dictionary = {}) -> void:
	current_action = ActionType.PASS
	if current_state == CrewState.DEAD or not is_instance_valid(current_cell):
		return
	 # or not is_instance_valid(target_cell) or action_type == ActionType.PASS
	match action_type:
		ActionType.TAKE_DAMAGE:
			var killed : bool = take_damage(context)
			if killed:
				take_action(ActionType.DIE, target_cell)
			else:
				if current_state != CrewState.RESTRAINED:
					current_state = CrewState.IDLE
		ActionType.STRAP_IN:
			current_state = CrewState.RESTRAINED
		ActionType.MAN_SYSTEM:
			current_state = _crew_state_from_station(target_cell.cell_type)
		ActionType.RELOAD:
			reload_current_item()
			current_state = CrewState.IDLE
		ActionType.SHOOT:
			current_ammo = maxi(0, current_ammo - 1)
			current_state = CrewState.IDLE
			overwatch_order_id = -1 # redundant?
		ActionType.UNSTRAP, ActionType.INTERACT, ActionType.MOVE:
			current_state = CrewState.IDLE
		ActionType.REPAIR:
			current_state = CrewState.REPAIRING
		ActionType.PASS:
			return
		_:
			if OS.is_debug_build():
				printerr("Unexpected action type: " + _action_string(action_type) + " to resolve for crew member: " + id + " current state: " + str(current_state))

func apply_damage(amount : float) -> bool:
	current_health = maxf(0.0, current_health - amount)
	damaged.emit(amount)
	if current_state == CrewState.ACTING:
		current_action = ActionType.PASS
		current_state = CrewState.IDLE
		# reset overwatch id here too?

	if current_health <= 0.0:
		current_action = ActionType.PASS
		current_state = CrewState.DEAD
		died.emit()
		overwatch_order_id = -1
		return true
	return false

	#calc_encumberance()
func get_action_cost_tier(action_type : ActionType, target_cell : CellData = null) -> ActionCostTier:
	if current_state == CrewState.DEAD or current_action_points <= 0:
		return ActionCostTier.UNAVAILABLE
	var cost : int = ACTION_POINT_COST.get(action_type, 0)
	if current_action_points < cost:
		return ActionCostTier.UNAVAILABLE
	if target_cell != null and not can_take_action(action_type, target_cell):
		return ActionCostTier.UNAVAILABLE
	if action_type == ActionType.PASS or (current_action_points - cost) <= 0:
		return ActionCostTier.ENDS_TURN
	return ActionCostTier.REMAINS_AP
#func calc_encumberance() -> void:
#	var current_encumberance_cap : float = GameData.BASE_ENCUMBERANCE_CAP
#	current_encumberance_cap *= stats[GameData.StatType.AGILITY] / 30.0
#	current_encumberance_cap *= current_health / max_health
#
#	var current_bulk : float = 0.0
#	for item : GameData.ItemType in inventory:
#		current_bulk += GameData.ITEM_DATA[item][GameData.ItemAttribute.BULK] * inventory[item] # count
#	
#	current_encumberance = (current_bulk / current_encumberance_cap) * 100.0
	# Agility neg < 50 pos > 50
	# Health neg #/max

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
	#var ammo_type : GameData.ItemType = GameData.ITEM_DATA[current_item][GameData.ItemAttribute.AMMO_TYPE]
	var ammo_capacity : int = GameData.ITEM_DATA[current_item][GameData.ItemAttribute.AMMO_CAPACITY]
	current_ammo = ammo_capacity
	ammo_changed.emit(current_ammo, ammo_capacity)
	#var to_load : int = ammo_capacity - current_ammo
	#for item : GameData.ItemType in inventory:
	#	if item == ammo_type:
	#		var total_ammo : int = inventory[item]
	#		var ammo_to_load : int = min(total_ammo, to_load)
	#		inventory[item] -= ammo_to_load
	#		current_ammo += ammo_to_load
	#		if inventory[item] <= 0:
	#			var success : bool = inventory.erase(item)
	#			if OS.is_debug_build() and not success:
	#				printerr("Failed to remove item from inventory: " + GameData.convert_enum_to_string(GameData.EnumType.ItemType, item))
	#		break

func can_reload_current_item() -> bool:
	#var ammo_type : GameData.ItemType = GameData.ITEM_DATA[current_item][GameData.ItemAttribute.AMMO_TYPE]
	#if ammo_type == GameData.ItemType.NO_ITEM:
	#	return false
	#for item : GameData.ItemType in inventory:
	#	if item == ammo_type:
	#		if inventory[item] <= 0:
	#			var success : bool = inventory.erase(item)
	#			if OS.is_debug_build() and not success:
	#				printerr("Failed to remove item from inventory: " + GameData.convert_enum_to_string(GameData.EnumType.ItemType, item))
	#			return false
	#		return true
	var ammo_capacity : int = GameData.ITEM_DATA[current_item][GameData.ItemAttribute.AMMO_CAPACITY]
	if current_ammo < ammo_capacity:
		return true
	return false

func initialize_health() -> void:
	max_health = stats[GameData.StatType.HEALTH] + BASE_HEALTH
	current_health = max_health


#var health : float = 0.0 
#var agility : float = 0.0 
#var marksmanship : float = 0.0 
#var mechanical : float = 0.0 
#var generators : float = 0.0 
#var sensors : float = 0.0 
#var helmsmanship : float = 0.0 
#var ship_weapons : float = 0.0 
