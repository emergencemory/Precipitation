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

@onready var action_container: HBoxContainer = $PanelContainer/VBoxContainer/ActionContainer
@onready var unbuckle: Button = $PanelContainer/VBoxContainer/ActionContainer/Unbuckle
@onready var objective: Button = $PanelContainer/VBoxContainer/ActionContainer/Objective
@onready var move: Button = $PanelContainer/VBoxContainer/ActionContainer/Move
@onready var attack: Button = $PanelContainer/VBoxContainer/ActionContainer/Attack
@onready var overwatch: Button = $PanelContainer/VBoxContainer/ActionContainer/Overwatch
@onready var hunker_down: Button = $PanelContainer/VBoxContainer/ActionContainer/HunkerDown
@onready var reload: Button = $PanelContainer/VBoxContainer/ActionContainer/Reload
@onready var repair: Button = $PanelContainer/VBoxContainer/ActionContainer/Repair
@onready var helm: Button = $PanelContainer/VBoxContainer/ActionContainer/Helm
@onready var buckle: Button = $PanelContainer/VBoxContainer/ActionContainer/Buckle
@onready var skip: Button = $PanelContainer/VBoxContainer/ActionContainer/Skip

#@onready var vbox: VBoxContainer = $PanelContainer/VBoxContainer
var debug_lose : Button = null
var debug_win : Button = null

var button_to_action : Dictionary[Button, CrewData.ActionType] = {}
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
		btn.pressed.connect(_on_action_button_pressed.bind(action_type))
		btn.mouse_entered.connect(_set_ap_label_visible.bind(btn, true))
		btn.mouse_exited.connect(_set_ap_label_visible.bind(btn, false))
		_set_ap_label_visible(btn, false)
	
	#if OS.is_debug_build():
	#	debug_lose = Button.new()
	#	debug_lose.text = "Debug lose / draw"
	#	debug_lose.pressed.connect(SignalBus.debug_lose.emit)
	#	action_container.add_child(debug_lose)
	#	debug_win = Button.new()
	#	debug_win.text = "Debug win / draw"
	#	debug_win.pressed.connect(SignalBus.debug_win.emit)
	#	action_container.add_child(debug_win)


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



func _unhandled_input(event : InputEvent) -> void:
	if not is_visible_in_tree() or not is_instance_valid(bound_crew):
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

func _refresh_buttons() -> void:
	if not is_instance_valid(bound_crew):
		visible = false
		return

	var is_boarding : bool = (current_system_state == PhaseManager.SystemState.BOARDING)

	# Update the Man Station button label to match the station tile under the crew member
	if bound_crew.current_cell != null and ShipData.CELL_TO_SYSTEM_TYPE.has(bound_crew.current_cell.cell_type):
		var sys_type : ShipData.SystemType = ShipData.CELL_TO_SYSTEM_TYPE[bound_crew.current_cell.cell_type]
		helm.text = "Man " + ShipData.SystemType.keys()[sys_type].capitalize()
	else:
		helm.text = "Man Station"

	for btn : Button in button_to_action:
		var action_type : CrewData.ActionType = button_to_action[btn]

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

		var cost_label : Label = _get_button_cost_label(btn)
		if is_instance_valid(cost_label):
			if tier == CrewData.ActionCostTier.ENDS_TURN or CrewData.is_turn_ending_action(action_type):
				cost_label.text = "Ends Turn"
			else:
				cost_label.text = "1 AP"

		if tier == CrewData.ActionCostTier.UNAVAILABLE:
			btn.modulate = COLOR_DISABLED
		elif action_type == current_primed_action and not (action_type in INSTANT_SELF_ACTIONS):
			btn.modulate = COLOR_PRIMED
		elif tier == CrewData.ActionCostTier.ENDS_TURN:
			btn.modulate = COLOR_ENDS_TURN
		else:
			btn.modulate = COLOR_REMAINS_AP

	# Update the Repair button cue once per refresh
	if CrewData.is_restrained_state(bound_crew.current_state) and bound_crew.current_action_points > 0:
		var near_damaged_system : bool = bound_crew.is_damaged_system_cell(bound_crew.current_cell, bound_ship)
		for adj : CellData in adjacent_cells:
			if bound_crew.is_damaged_system_cell(adj, bound_ship):
				near_damaged_system = true
				break
		if near_damaged_system:
			repair.text = "Repair (Unbuckle)"
			repair.tooltip_text = "Unbuckle first (1 AP) to reach damaged panels."
		else:
			repair.text = "Repair"
			repair.tooltip_text = ""
	else:
		repair.text = "Repair"
		repair.tooltip_text = ""


func _get_button_cost_label(button : Button) -> Label:
	for sub_child : Node in button.get_children():
		if sub_child is Label:
			return sub_child as Label
	return null


func _set_ap_label_visible(button : Button, is_visible : bool) -> void:
	var cost_label : Label = _get_button_cost_label(button)
	if is_instance_valid(cost_label):
		cost_label.visible = is_visible
