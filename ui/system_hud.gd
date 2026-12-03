extends Control
class_name SystemHUD

const PULSE_MODIFIER : float = 0.5

@onready var crew_container: CrewContainer = $CrewContainer
@onready var menu_button: Button = $TopBar/MenuButton
@onready var radar: Radar = $RightSidebar/PanelContainer/VBoxContainer/TacticalRadar
@onready var own_status_label: RichTextLabel = $RightSidebar/PanelContainer/VBoxContainer/OwnShipStatus
@onready var enemy_status_label: RichTextLabel = $RightSidebar/PanelContainer/VBoxContainer/EnemyShipStatus
@onready var combat_log: RichTextLabel = $RightSidebar/PanelContainer/VBoxContainer/CombatLog
#TODO update enemy ship hud marker
#margin_px = -28.0—inset 28px inside the screen edge—and set indicator.rotation = enemy_bearing_rad + PI * 0.5 on SignalBus.tactical_kinematics_updated.)

@onready var enemy_indicator: Control = $EnemyBorderIndicator

var own_ship : ShipData = null
var other_ship : ShipData = null
var phase_manager : PhaseManager = null
var _bound_crew : Array[CrewData] = []
#var _indicator_swing_time : float = 0.0
var dim_overlay : bool = true

var _own_weap_status : String = "[NONE SELECTED]"
var _enemy_weap_status : String = "[NONE SELECTED]"

func _ready() -> void:
	var _err : Error = OK
	_err = SignalBus.add_to_log.connect(_on_add_to_log) as Error
	_err = SignalBus.weapon_cooldown_updated.connect(_on_weapon_cooldown_updated) as Error
	_err = menu_button.pressed.connect(_on_menu_button_pressed) as Error

func _on_weapon_cooldown_updated(
	own_progress : float,
	own_ready : bool,
	own_weapon : ShipData.ShipWeaponType,
	enemy_progress : float,
	enemy_ready : bool,
	enemy_weapon : ShipData.ShipWeaponType
) -> void:
	var own_pct : int = roundi(own_progress * 100.0)
	var enemy_pct : int = roundi(enemy_progress * 100.0)
	var own_w_name : String = ShipData.ShipWeaponType.keys()[own_weapon]
	var enemy_w_name : String = ShipData.ShipWeaponType.keys()[enemy_weapon]
	
	_own_weap_status = "[color=#66ff88]READY[/color]" if own_ready else "%d%% (%s)" % [own_pct, own_w_name]
	_enemy_weap_status = "[color=#ff6666]FIRING (%s)[/color]" % enemy_w_name if enemy_ready else "%d%% (%s)" % [enemy_pct, enemy_w_name]
	_refresh_ship_status()

func initialize(context : Dictionary) -> void:
	_unbind_crew_signals()
	if is_instance_valid(combat_log) and context.has("message_log"):
		combat_log.text = str(context["message_log"])

	var current_profile : Dictionary = context.get("profile_data", context)
	if current_profile.has("ship_name"):

		if is_instance_valid(crew_container):
			crew_container.initialize(current_profile, MatchManager.MatchState.SYSTEM_PHASE)
		elif OS.is_debug_build():
			printerr("System hud initialized without a crew container")
	# Add inside SystemHUD.initialize(context : Dictionary) right before _refresh_ship_status():
	if context.has("own_ship"):
		if is_instance_valid(context.get("own_ship", null)):
			own_ship = context["own_ship"]
		elif OS.is_debug_build():
			printerr("Invalid own ship context: ", context)
	if context.has("other_ship"):
		if is_instance_valid(context.get("other_ship", null)):
			other_ship = context["other_ship"]
		elif OS.is_debug_build():
			printerr("Invalid other ship context: ", context)
	if context.has("phase_manager"):
		if is_instance_valid(context.get("phase_manager", null)):
			phase_manager = context["phase_manager"]
		elif OS.is_debug_build():
			printerr("Invalid own phase mgr context: ", context)
	if context.has("own_crew"):
		var own_crew_list : Array = context.get("own_crew", [])
		if own_crew_list.is_empty() and own_ship != null:
			own_crew_list = _collect_crew_from_ship(own_ship)
			_bind_crew_list(own_crew_list)

	if context.has("other_crew"):
		var other_crew_list : Array = context.get("other_crew", [])

		if other_crew_list.is_empty() and other_ship != null:
			other_crew_list = _collect_crew_from_ship(other_ship)
			_bind_crew_list(other_crew_list)

	_refresh_ship_status()
	_update_enemy_indicator()


func _process(delta : float) -> void:
	if not visible or not is_instance_valid(phase_manager):
		return

	var enemy_range_pref : ShipData.RangeBand = other_ship.helm_range_order if is_instance_valid(other_ship) else ShipData.RangeBand.MID
	radar.update_contacts(phase_manager.get_current_range_band(), phase_manager.nav_advantage, enemy_range_pref)
	_update_enemy_indicator()
	if dim_overlay:
		enemy_indicator.modulate.a -= delta * PULSE_MODIFIER
		if enemy_indicator.modulate.a <= 0.3:
			dim_overlay = false
			enemy_indicator.modulate.a = 0.3
	else:
		enemy_indicator.modulate.a += delta * PULSE_MODIFIER
		if enemy_indicator.modulate.a >= 1.0:
			dim_overlay = true
			enemy_indicator.modulate.a = 1.0

func _update_enemy_indicator() -> void:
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

	var view_size : Vector2 = get_viewport_rect().size
	var screen_center : Vector2 = view_size * 0.5
	var margin_px : float = 28.0
	var half_bounds : Vector2 = Vector2(
		maxf(32.0, screen_center.x - margin_px),
		maxf(32.0, screen_center.y - margin_px)
	)

	# Ship faces RIGHT (0.0 rad): 0 = right edge, -PI/2 = top edge, +PI/2 = bottom edge, PI = left edge
	var bearing : float = phase_manager.enemy_bearing_rad
	var dir : Vector2 = Vector2.from_angle(bearing)
	var tx : float = absf(half_bounds.x / dir.x) if absf(dir.x) > 0.0001 else INF
	var ty : float = absf(half_bounds.y / dir.y) if absf(dir.y) > 0.0001 else INF
	var edge_point : Vector2 = screen_center + dir * minf(tx, ty)

	enemy_indicator.pivot_offset = enemy_indicator.size * 0.5
	enemy_indicator.position = edge_point - enemy_indicator.pivot_offset
	enemy_indicator.rotation = bearing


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
	if ship == own_ship:
		lines.append("Weapon Charge: %s" % (_own_weap_status))
	else:
		lines.append("Weapon Charge: %s" % (_enemy_weap_status))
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

func _on_menu_button_pressed() -> void:
	SignalBus.back_pressed.emit()