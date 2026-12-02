extends Control
class_name SystemHUD

@onready var crew_container: CrewContainer = $CrewContainer

@onready var radar: Radar = $RightSidebar/PanelContainer/VBoxContainer/TacticalRadar
@onready var own_status_label: RichTextLabel = $RightSidebar/PanelContainer/VBoxContainer/OwnShipStatus
@onready var enemy_status_label: RichTextLabel = $RightSidebar/PanelContainer/VBoxContainer/EnemyShipStatus
@onready var combat_log: RichTextLabel = $RightSidebar/PanelContainer/VBoxContainer/CombatLog
@onready var enemy_indicator: Control = $EnemyBorderIndicator

var own_ship : ShipData = null
var other_ship : ShipData = null
var phase_manager : PhaseManager = null
var _bound_crew : Array[CrewData] = []
var _indicator_swing_time : float = 0.0

func _ready() -> void:
	SignalBus.add_to_log.connect(_on_add_to_log)


func initialize(context : Dictionary) -> void:
	_unbind_crew_signals()

	var current_profile : Dictionary = context.get("profile_data", {})
	if OS.is_debug_build():
		print("System hud init with ship: ", current_profile.get("ship_name", "Invalid"))
	if is_instance_valid(crew_container):
		crew_container.initialize(current_profile, MatchManager.MatchState.SYSTEM_PHASE)
	elif OS.is_debug_build():
		printerr("System hud initialized without a crew container")
	# Add inside SystemHUD.initialize(context : Dictionary) right before _refresh_ship_status():
	if is_instance_valid(combat_log) and context.has("message_log"):
		combat_log.text = str(context["message_log"])
	if is_instance_valid(context.get("own_ship", null)):
		own_ship = context["own_ship"]
	elif OS.is_debug_build():
		printerr("Ivalid own ship context: ", context)
	if is_instance_valid(context.get("other_ship", null)):
		other_ship = context["other_ship"]
	elif OS.is_debug_build():
		printerr("Ivalid other ship context: ", context)
	if is_instance_valid(context.get("phase_manager", null)):
		phase_manager = context["phase_manager"]
	elif OS.is_debug_build():
		printerr("Ivalid own phase mgr context: ", context)

	# Bind state_changed on all crew (from context arrays if provided, otherwise from ship cells)
	var own_crew_list : Array = context.get("own_crew", [])
	var other_crew_list : Array = context.get("other_crew", [])
	if own_crew_list.is_empty() and own_ship != null:
		own_crew_list = _collect_crew_from_ship(own_ship)
	if other_crew_list.is_empty() and other_ship != null:
		other_crew_list = _collect_crew_from_ship(other_ship)

	_bind_crew_list(own_crew_list)
	_bind_crew_list(other_crew_list)

	_refresh_ship_status()
	_update_enemy_indicator()


func _process(delta : float) -> void:
	if not visible or not is_instance_valid(phase_manager):
		return

	radar.update_contacts(phase_manager.get_current_range_band(), phase_manager.nav_advantage)

	if is_instance_valid(enemy_indicator):
		var resolving : bool = phase_manager.is_resolving_system_phase()
		_indicator_swing_time += delta * (5.5 if resolving else 1.4)
		var view_w : float = get_viewport_rect().size.x
		var norm_adv : float = clampf(phase_manager.nav_advantage / 100.0, -1.0, 1.0)
		var swing_amp : float = 48.0 if resolving else 10.0
		var target_x : float = (view_w * 0.5) + (norm_adv * view_w * 0.34) + (sin(_indicator_swing_time) * swing_amp)
		enemy_indicator.position.x = clampf(target_x - enemy_indicator.size.x * 0.5, 48.0, view_w - 48.0 - enemy_indicator.size.x)
		enemy_indicator.position.y = 14.0
		_update_enemy_indicator(delta)

func _update_enemy_indicator(delta : float = 0.0) -> void:
	if not is_instance_valid(enemy_indicator):
		return
	var in_active_system_phase : bool = (
		is_instance_valid(phase_manager)
		and phase_manager.current_system_state != PhaseManager.SystemState.NONE
		and phase_manager.current_system_state != PhaseManager.SystemState.BOARDING
	)
	enemy_indicator.visible = in_active_system_phase
	if not in_active_system_phase:
		return

	var resolving : bool = phase_manager.is_resolving_system_phase()
	_indicator_swing_time += delta * (5.5 if resolving else 1.4)
	var view_w : float = get_viewport_rect().size.x
	var norm_adv : float = clampf(phase_manager.nav_advantage / 100.0, -1.0, 1.0)
	var swing_amp : float = 48.0 if resolving else 10.0
	var target_x : float = (view_w * 0.5) + (norm_adv * view_w * 0.34) + (sin(_indicator_swing_time) * swing_amp)
	enemy_indicator.position.x = clampf(target_x - enemy_indicator.size.x * 0.5, 48.0, view_w - 48.0 - enemy_indicator.size.x)
	enemy_indicator.position.y = 14.0


func _collect_crew_from_ship(ship : ShipData) -> Array[CrewData]:
	var found : Array[CrewData] = []
	for cell : CellData in ship.cells:
		if is_instance_valid(cell) and is_instance_valid(cell.crew_member) and not found.has(cell.crew_member):
			found.append(cell.crew_member)
	return found


func _bind_crew_list(crew_list : Array) -> void:
	for item : Variant in crew_list:
		if item is CrewData:
			var crew : CrewData = item
			if not crew.state_changed.is_connected(_on_crew_state_changed):
				crew.state_changed.connect(_on_crew_state_changed)
			_bound_crew.append(crew)


func _unbind_crew_signals() -> void:
	for crew : CrewData in _bound_crew:
		if is_instance_valid(crew) and crew.state_changed.is_connected(_on_crew_state_changed):
			crew.state_changed.disconnect(_on_crew_state_changed)
	_bound_crew.clear()


func _on_crew_state_changed(_new_state : CrewData.CrewState) -> void:
	_refresh_ship_status()


func _refresh_ship_status() -> void:
	if own_ship != null:
		own_status_label.text = _format_ship_bbcode("YOUR SHIP", own_ship, "#55bbff")
	else:
		if OS.is_debug_build():
			printerr("No status on own null ship")
	if other_ship != null:
		enemy_status_label.text = _format_ship_bbcode("ENEMY SHIP", other_ship, "#ff6666")
	else:
		if OS.is_debug_build():
			printerr("No status on other null ship")

func _format_ship_bbcode(title : String, ship : ShipData, color_hex : String) -> String:
	var lines : Array[String] = ["[b][color=%s]%s[/color][/b]" % [color_hex, title]]
	for sys : ShipData.SystemType in [
		ShipData.SystemType.GENERATOR,
		ShipData.SystemType.SENSORS,
		ShipData.SystemType.HELM,
		ShipData.SystemType.WEAPONS,
	]:
		var sys_name : String = ShipData.SystemType.keys()[sys].capitalize()
		var hp : int = int(ship.system_hp[sys])
		var status_tag : String = _get_system_operator_tag(ship, sys, hp)
		lines.append("%s: %d%% %s" % [sys_name, hp, status_tag])
	return "\n".join(lines)


func _get_system_operator_tag(ship : ShipData, sys : ShipData.SystemType, hp : int) -> String:
	if hp <= 0:
		return "[color=#ff5555][Offline][/color]"

	var station_type : CellData.CellType = ShipData.SYSTEM_TO_CELL_TYPE.get(sys, CellData.CellType.NONE)
	var expected_state : CrewData.CrewState = CrewData.STATION_TO_CREW_STATE.get(station_type, CrewData.CrewState.IDLE)

	for cell : CellData in ship.cells:
		if cell.cell_type == station_type and cell.has_living_crew():
			if cell.crew_member.current_state == expected_state:
				return "[color=#66ff88][Manned][/color]"
			if cell.crew_member.current_state == CrewData.CrewState.REPAIRING:
				return "[color=#55bbff][Repairing][/color]"

	return "[color=#ffaa44][Unmanned][/color]"


func _on_add_to_log(entry : String) -> void:
	combat_log.append_text(entry + "\n")
	_refresh_ship_status()
