extends Control
class_name BoardingHud

@onready var crew_container: CrewContainer = $CrewContainer

@onready var turns_label: Label = $TopBar/TurnsRemainingLabel
@onready var objective_marker: Control = $ObjectiveMarker
@onready var objective_label: Label = $ObjectiveMarker/Label
@onready var combat_log: RichTextLabel = $RightSidebar/PanelContainer/VBoxContainer/CombatLog
@onready var withdraw_button: Button = $RightSidebar/PanelContainer/VBoxContainer/WithDrawButton
@onready var menu_button: Button = $TopBar/MenuButton

var match_manager : MatchManager = null
var phase_manager : PhaseManager = null
var objective_world_pos : Vector2 = Vector2.ZERO
var has_objective_pos : bool = false
var pulse_timer : float = 0.0

func _ready() -> void:
	var _err : Error = OK
	_err = SignalBus.add_to_log.connect(_on_add_to_log) as Error
	_err = SignalBus.request_overlay.connect(_check_can_withdraw) as Error
	_err = withdraw_button.pressed.connect(_on_withdraw_button_pressed) as Error
	_err = menu_button.pressed.connect(_on_menu_button_pressed) as Error
	

func initialize(context : Dictionary) -> void:
	var current_profile : Dictionary = context.get("profile_data", context)
	if current_profile.has("ship_name"):
		if is_instance_valid(crew_container):
			crew_container.initialize(current_profile, MatchManager.MatchState.BOARDING_PHASE)
		elif OS.is_debug_build():
			printerr("Boarding hud initialized without a crew container")
	if context.has("match_manager"):
		if is_instance_valid(context.get("match_manager", null)):
			match_manager = context.get("match_manager", null)
		elif OS.is_debug_build():
			printerr("Invalid own match mgr context: ", context)
	if context.has("phase_manager"):
		if is_instance_valid(context.get("phase_manager", null)):
			phase_manager = context["phase_manager"]
		elif OS.is_debug_build():
			printerr("Invalid own phase mgr context: ", context)

	_locate_objective()
	_refresh_turns_label()

func _locate_objective() -> void:
	has_objective_pos = false
	if not is_instance_valid(match_manager) or not is_instance_valid(phase_manager):
		return

	var target_ship : ShipData = phase_manager.disabled_ship
	if target_ship == null:
		return

	var is_attacking : bool = (target_ship == match_manager.other_ship)
	objective_label.text = "CAPTURE OBJECTIVE" if is_attacking else "DEFEND OBJECTIVE"

	for cell : CellData in target_ship.cells:
		if cell.cell_type == CellData.CellType.OBJECTIVE:
			objective_world_pos = match_manager.world_to_local_pos(cell.world_coords)
			has_objective_pos = true
			break

func _process(delta : float) -> void:
	if not visible:
		return
	_refresh_turns_label()

	objective_marker.visible = has_objective_pos
	if not has_objective_pos:
		return

	pulse_timer += delta * 4.5
	objective_marker.modulate.a = 0.65 + 0.35 * sin(pulse_timer)

	# Convert objective world position into viewport coordinates and clamp to screen margins
	var screen_pos : Vector2 = get_viewport().get_canvas_transform() * objective_world_pos
	var view_rect : Rect2 = get_viewport_rect().grow(-48.0)
	objective_marker.position = screen_pos.clamp(view_rect.position, view_rect.end)
	

func _refresh_turns_label() -> void:
	if not is_instance_valid(phase_manager):
		return
	var is_defending : bool = (phase_manager.disabled_ship == match_manager.own_ship)
	if is_defending:
		turns_label.text = "Backup Arrives In: %d Turns" % phase_manager.boarding_turns_remaining
	else:
		turns_label.text = "Enemy Reinforcements In: %d Turns" % phase_manager.boarding_turns_remaining

func _on_add_to_log(entry : String) -> void:
	combat_log.append_text(entry + "\n")


func _check_can_withdraw(overlay_type : UIManager.OverlayType, _context : Dictionary = {}) -> void:
	if not is_instance_valid(phase_manager) or not overlay_type == UIManager.OverlayType.BOARDING_ACTION:
		return
	withdraw_button.visible = phase_manager.can_player_withdraw_from_boarding()

func _on_withdraw_button_pressed() -> void:
	SignalBus.request_boarding_withdraw.emit()

func _on_menu_button_pressed() -> void:
	SignalBus.back_pressed.emit()