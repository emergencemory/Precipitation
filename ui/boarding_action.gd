extends MarginContainer
class_name BoardingAction

const COLOR_REMAINS_AP : Color = Color(0.65, 0.90, 1.0, 1.0)
const COLOR_ENDS_TURN : Color = Color(1.0, 0.88, 0.35, 1.0)
const COLOR_PRIMED : Color = Color(0.45, 1.0, 0.55, 1.0)
const COLOR_DISABLED : Color = Color(0.55, 0.55, 0.55, 0.65)


const HOTKEY_TO_ACTION : Dictionary[StringName, CrewData.ActionType] = {
	&"man_station": CrewData.ActionType.MAN_SYSTEM,
	&"repair": CrewData.ActionType.REPAIR,
	&"unstrap": CrewData.ActionType.UNSTRAP,
	&"strap_in": CrewData.ActionType.STRAP_IN,
	&"overwatch": CrewData.ActionType.SET_OVERWATCH,
	&"prime_shoot": CrewData.ActionType.SHOOT,
	&"prime_move": CrewData.ActionType.MOVE,
	&"reload": CrewData.ActionType.RELOAD,
	&"interact": CrewData.ActionType.INTERACT,
	&"pass": CrewData.ActionType.PASS,
	&"hunker": CrewData.ActionType.HUNKER,
}

const ACTION_TO_HOTKEY : Dictionary[CrewData.ActionType, StringName] = {
	CrewData.ActionType.MAN_SYSTEM: &"man_station",
	CrewData.ActionType.REPAIR: &"repair",
	CrewData.ActionType.UNSTRAP: &"unstrap",
	CrewData.ActionType.STRAP_IN: &"strap_in",
	CrewData.ActionType.SET_OVERWATCH: &"overwatch",
	CrewData.ActionType.SHOOT: &"prime_shoot",
	CrewData.ActionType.MOVE: &"prime_move",
	CrewData.ActionType.RELOAD: &"reload",
	CrewData.ActionType.INTERACT: &"interact",
	CrewData.ActionType.PASS: &"pass",
	CrewData.ActionType.HUNKER: &"hunker",
}

const ACTION_FALLBACK_LABELS : Dictionary[CrewData.ActionType, String] = {
	CrewData.ActionType.UNSTRAP: "Unbuckle",
	CrewData.ActionType.INTERACT: "Objective",
	CrewData.ActionType.MOVE: "Move",
	CrewData.ActionType.SHOOT: "Attack",
	CrewData.ActionType.SET_OVERWATCH: "Overwatch",
	CrewData.ActionType.HUNKER: "Hunker",
	CrewData.ActionType.RELOAD: "Reload",
	CrewData.ActionType.REPAIR: "Repair",
	CrewData.ActionType.MAN_SYSTEM: "Man Station",
	CrewData.ActionType.STRAP_IN: "Buckle",
	CrewData.ActionType.PASS: "Skip",
}

# Actions that execute immediately without needing a second grid click
const INSTANT_SELF_ACTIONS : Array[CrewData.ActionType] = [
	CrewData.ActionType.UNSTRAP,
	CrewData.ActionType.STRAP_IN,
	CrewData.ActionType.MAN_SYSTEM,
	CrewData.ActionType.RELOAD,
	CrewData.ActionType.SET_OVERWATCH,
	CrewData.ActionType.HUNKER,
	CrewData.ActionType.PASS,
]

# Actions hidden during System Phase vs Boarding Phase
const BOARDING_ONLY_ACTIONS : Array[CrewData.ActionType] = [
	CrewData.ActionType.SHOOT,
	CrewData.ActionType.SET_OVERWATCH,
	CrewData.ActionType.HUNKER,
	CrewData.ActionType.INTERACT,
]

const SYSTEM_ONLY_ACTIONS : Array[CrewData.ActionType] = [
	CrewData.ActionType.MAN_SYSTEM,
	CrewData.ActionType.STRAP_IN,
]

@onready var action_container : HBoxContainer = $PanelContainer/VBoxContainer/ActionContainer
@onready var unbuckle : Button = $PanelContainer/VBoxContainer/ActionContainer/Unbuckle
@onready var objective : Button = $PanelContainer/VBoxContainer/ActionContainer/Objective
@onready var move : Button = $PanelContainer/VBoxContainer/ActionContainer/Move
@onready var attack : Button = $PanelContainer/VBoxContainer/ActionContainer/Attack
@onready var overwatch : Button = $PanelContainer/VBoxContainer/ActionContainer/Overwatch
@onready var hunker_down : Button = $PanelContainer/VBoxContainer/ActionContainer/HunkerDown
@onready var reload : Button = $PanelContainer/VBoxContainer/ActionContainer/Reload
@onready var repair : Button = $PanelContainer/VBoxContainer/ActionContainer/Repair
@onready var helm : Button = $PanelContainer/VBoxContainer/ActionContainer/Helm
@onready var buckle : Button = $PanelContainer/VBoxContainer/ActionContainer/Buckle
@onready var skip : Button = $PanelContainer/VBoxContainer/ActionContainer/Skip

var debug_lose : Button = null
var debug_win : Button = null

var button_to_action : Dictionary[Button, CrewData.ActionType] = {}
var _base_button_texts : Dictionary[Button, String] = {}
var bound_crew : CrewData = null
var bound_ship : ShipData = null
var adjacent_cells : Array[CellData] = []
var current_primed_action : CrewData.ActionType = CrewData.ActionType.MOVE
var current_system_state : PhaseManager.SystemState = PhaseManager.SystemState.NONE


func _ready() -> void:
	button_to_action = {
		unbuckle: CrewData.ActionType.UNSTRAP,
		objective: CrewData.ActionType.INTERACT,
		move: CrewData.ActionType.MOVE,
		attack: CrewData.ActionType.SHOOT,
		overwatch: CrewData.ActionType.SET_OVERWATCH,
		hunker_down: CrewData.ActionType.HUNKER,
		reload: CrewData.ActionType.RELOAD,
		repair: CrewData.ActionType.REPAIR,
		helm: CrewData.ActionType.MAN_SYSTEM,
		buckle: CrewData.ActionType.STRAP_IN,
		skip: CrewData.ActionType.PASS,
	}

	for btn : Button in button_to_action:
		var action_type : CrewData.ActionType = button_to_action[btn]
		var initial_text : String = btn.text.strip_edges()
		if initial_text.is_empty():
			initial_text = ACTION_FALLBACK_LABELS.get(action_type, CrewData._action_string(action_type))
		_base_button_texts[btn] = initial_text
		btn.pressed.connect(_on_action_button_pressed.bind(action_type))
		btn.mouse_entered.connect(_set_ap_label_visible.bind(btn, true))
		btn.mouse_exited.connect(_set_ap_label_visible.bind(btn, false))
		_set_ap_label_visible(btn, false)

	var settings_node : Node = get_node_or_null("/root/GlobalSettings")
	if is_instance_valid(settings_node) and settings_node.has_signal("input_mode_changed"):
		settings_node.input_mode_changed.connect(_on_input_mode_changed)


func initialize(context : Dictionary = {}) -> void:
	_unbind_crew()

	var crew_data : Variant = context.get("crew_data", null)
	if not crew_data is CrewData:
		visible = false
		return

	bound_crew = crew_data
	bound_ship = context.get("own_ship", null)
	adjacent_cells.assign(context.get("adjacent_cells", []))
	current_primed_action = context.get("primed_action", CrewData.ActionType.MOVE)
	current_system_state = context.get("system_state", PhaseManager.SystemState.BOARDING)

	bound_crew.ap_changed.connect(_on_crew_updated)
	bound_crew.state_changed.connect(_on_crew_updated)
	bound_crew.ammo_changed.connect(_on_crew_updated_ammo)

	visible = true
	_refresh_buttons()


func _can_accept_hud_hotkeys() -> bool:
	if not visible or not is_inside_tree():
		return false
	var parent_hud : CanvasItem = get_parent() as CanvasItem
	if is_instance_valid(parent_hud) and not parent_hud.visible:
		return false
	return true


func _unhandled_input(event : InputEvent) -> void:
	if not _can_accept_hud_hotkeys() or not is_instance_valid(bound_crew):
		return

	for action_name : StringName in HOTKEY_TO_ACTION:
		if event.is_action_pressed(action_name):
			var action_type : CrewData.ActionType = HOTKEY_TO_ACTION[action_name]
			if _is_action_button_available(action_type):
				_on_action_button_pressed(action_type)
			else:
				SignalBus.request_sfx.emit(GameManager.SFXType.INVALID)
			get_viewport().set_input_as_handled()
			return


func _is_action_button_available(action_type : CrewData.ActionType) -> bool:
	for btn : Button in button_to_action:
		if button_to_action[btn] == action_type:
			return btn.visible and not btn.disabled
	return false


func _unbind_crew() -> void:
	if is_instance_valid(bound_crew):
		if bound_crew.ap_changed.is_connected(_on_crew_updated):
			bound_crew.ap_changed.disconnect(_on_crew_updated)
		if bound_crew.state_changed.is_connected(_on_crew_updated):
			bound_crew.state_changed.disconnect(_on_crew_updated)
		if bound_crew.ammo_changed.is_connected(_on_crew_updated_ammo):
			bound_crew.ammo_changed.disconnect(_on_crew_updated_ammo)
	bound_crew = null
	bound_ship = null
	adjacent_cells.clear()


func _on_input_mode_changed() -> void:
	if is_instance_valid(bound_crew) and visible:
		_refresh_buttons()


func _on_crew_updated(_val : Variant) -> void:
	_refresh_buttons()


func _on_crew_updated_ammo(_cur : int, _max : int) -> void:
	_refresh_buttons()


func _on_action_button_pressed(action_type : CrewData.ActionType) -> void:
	if not is_instance_valid(bound_crew):
		return

	SignalBus.request_sfx.emit(GameManager.SFXType.CLICK_TAP_1)

	if action_type in INSTANT_SELF_ACTIONS:
		SignalBus.execute_crew_action_requested.emit(action_type)
	else:
		current_primed_action = action_type
		SignalBus.prime_crew_action_requested.emit(action_type)
		_refresh_buttons()


func _get_hotkey_display(action_name : StringName) -> String:
	var use_controller : bool = (GlobalSettings.current_control_mode == GlobalSettings.ControlMode.CONTROLLER)
	var binding_dict : Dictionary[String, Array] = (
		GlobalSettings.controller_inputs
		if use_controller else
		GlobalSettings.mouse_keyboard_inputs
	)
	var tokens : Array = binding_dict.get(String(action_name), [])
	if tokens.is_empty():
		return ""
	var ev : InputEvent = GlobalSettings.create_input_event_from_string(str(tokens[0]))
	if ev == null:
		return ""
	return GlobalSettings.format_event_display_string(ev)


func _format_button_label(base_label : String, action_type : CrewData.ActionType, is_primed : bool) -> String:
	if is_primed:
		var cancel_key : String = _get_hotkey_display(&"cancel")
		if not cancel_key.is_empty():
			return "%s [Cancel: %s]" % [base_label, cancel_key]

	var hotkey_name : StringName = ACTION_TO_HOTKEY.get(action_type, &"")
	if hotkey_name != &"":
		var key_str : String = _get_hotkey_display(hotkey_name)
		if not key_str.is_empty():
			return "%s [%s]" % [base_label, key_str]
	return base_label


func _refresh_buttons() -> void:
	if not is_instance_valid(bound_crew):
		visible = false
		return

	var is_boarding : bool = (current_system_state == PhaseManager.SystemState.BOARDING)

	# Compute dynamic base texts for Man Station and Repair
	var man_station_base : String = _base_button_texts.get(helm, "Man Station")
	if bound_crew.current_cell != null and ShipData.CELL_TO_SYSTEM_TYPE.has(bound_crew.current_cell.cell_type):
		var sys_type : ShipData.SystemType = ShipData.CELL_TO_SYSTEM_TYPE[bound_crew.current_cell.cell_type]
		man_station_base = "Man " + ShipData.SystemType.keys()[sys_type].capitalize()

	var repair_base : String = _base_button_texts.get(repair, "Repair")
	if CrewData.is_restrained_state(bound_crew.current_state) and bound_crew.current_action_points > 0:
		var near_damaged_system : bool = bound_crew.is_damaged_system_cell(bound_crew.current_cell, bound_ship)
		for adj : CellData in adjacent_cells:
			if bound_crew.is_damaged_system_cell(adj, bound_ship):
				near_damaged_system = true
				break
		if near_damaged_system:
			repair_base = "Repair (Unbuckle)"
			repair.tooltip_text = "Unbuckle first (1 AP) to reach damaged panels."
		else:
			repair.tooltip_text = ""
	else:
		repair.tooltip_text = ""

	for btn : Button in button_to_action:
		var action_type : CrewData.ActionType = button_to_action[btn]
		var initial_text : String = btn.text.strip_edges()
		if initial_text.is_empty():
			initial_text = ACTION_FALLBACK_LABELS.get(action_type, CrewData._action_string(action_type))
		_base_button_texts[btn] = initial_text
		#btn.pressed.connect(_on_action_button_pressed.bind(action_type))
		#btn.mouse_entered.connect(_set_ap_label_visible.bind(btn, true))
		#btn.mouse_exited.connect(_set_ap_label_visible.bind(btn, false))
		_set_ap_label_visible(btn, false)

		# Hide phase-irrelevant actions
		if is_boarding and action_type in SYSTEM_ONLY_ACTIONS:
			btn.visible = false
			continue
		if not is_boarding and action_type in BOARDING_ONLY_ACTIONS:
			btn.visible = false
			continue

		btn.visible = true
		var tier : CrewData.ActionCostTier = bound_crew.get_action_cost_tier(
			action_type,
			null,
			adjacent_cells,
			bound_ship
		)
		btn.disabled = (tier == CrewData.ActionCostTier.UNAVAILABLE)

		var is_primed : bool = (
			tier != CrewData.ActionCostTier.UNAVAILABLE
			and action_type == current_primed_action
			and not (action_type in INSTANT_SELF_ACTIONS)
		)

		var base_text : String = _base_button_texts.get(btn, btn.text)
		if btn == helm:
			base_text = man_station_base
		elif btn == repair:
			base_text = repair_base
		btn.text = _format_button_label(base_text, action_type, is_primed)

		var cost_label : Label = _get_button_cost_label(btn)
		if is_instance_valid(cost_label):
			if tier == CrewData.ActionCostTier.ENDS_TURN or CrewData.is_turn_ending_action(action_type):
				cost_label.text = "Ends Turn"
			else:
				cost_label.text = "1 AP"

		if tier == CrewData.ActionCostTier.UNAVAILABLE:
			btn.modulate = COLOR_DISABLED
		elif is_primed:
			btn.modulate = COLOR_PRIMED
		elif tier == CrewData.ActionCostTier.ENDS_TURN:
			btn.modulate = COLOR_ENDS_TURN
		else:
			btn.modulate = COLOR_REMAINS_AP


func _get_button_cost_label(button : Button) -> Label:
	for sub_child : Node in button.get_children():
		if sub_child is Label:
			return sub_child as Label
	return null


func _set_ap_label_visible(button : Button, is_visible : bool) -> void:
	var cost_label : Label = _get_button_cost_label(button)
	if is_instance_valid(cost_label):
		cost_label.visible = is_visible