extends Node
class_name InputManager

var match_manager_ref : MatchManager = null
var phase_manager_ref : PhaseManager = null
var turn_manager_ref : TurnManager = null
var grid_overlay_ref : GridOverlay = null


func initialize(match_manager : MatchManager, phase_manager : PhaseManager, turn_manager : TurnManager) -> void:
	match_manager_ref = match_manager
	phase_manager_ref = phase_manager
	turn_manager_ref = turn_manager


func bind_grid_overlay(overlay : GridOverlay) -> void:
	if is_instance_valid(grid_overlay_ref):
		if grid_overlay_ref.cell_clicked.is_connected(handle_cell_click):
			grid_overlay_ref.cell_clicked.disconnect(handle_cell_click)
		if grid_overlay_ref.cell_hovered.is_connected(handle_cell_hover):
			grid_overlay_ref.cell_hovered.disconnect(handle_cell_hover)

	grid_overlay_ref = overlay
	if is_instance_valid(grid_overlay_ref):
		grid_overlay_ref.cell_clicked.connect(handle_cell_click)
		grid_overlay_ref.cell_hovered.connect(handle_cell_hover)


func _unhandled_input(event : InputEvent) -> void:
	if not is_instance_valid(turn_manager_ref) or not is_instance_valid(phase_manager_ref):
		return
	if turn_manager_ref.turn_state in [TurnManager.TurnState.ACTION, TurnManager.TurnState.RESOLUTION]:
		return

	var cancel_pressed : bool = event.is_action_pressed("ui_cancel") or (
		event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT
	)
	if cancel_pressed and is_instance_valid(turn_manager_ref.selected_crew):
		var default_action : CrewData.ActionType = TurnManager._get_default_action_for_crew(turn_manager_ref.selected_crew)
		if turn_manager_ref.primed_action != default_action:
			turn_manager_ref.primed_action = default_action
			turn_manager_ref._refresh_selection_overlays()
			SignalBus.request_sfx.emit(GameManager.SFXType.CLICK_TAP_1)
			get_viewport().set_input_as_handled()
		elif phase_manager_ref.current_crew_state == PhaseManager.CrewState.SELECTED:
			SignalBus.select_crew.emit(null)
			get_viewport().set_input_as_handled()


func handle_cell_hover(world_coord : Vector2i, _cell : CellData) -> void:
	if not is_instance_valid(match_manager_ref) or not is_instance_valid(turn_manager_ref) or not is_instance_valid(grid_overlay_ref):
		return

	if turn_manager_ref.turn_state in [TurnManager.TurnState.ACTION, TurnManager.TurnState.RESOLUTION]:
		grid_overlay_ref.set_preview_path([])
		return

	var active_crew : CrewData = turn_manager_ref.selected_crew
	if not is_instance_valid(active_crew) or active_crew.current_cell == null:
		grid_overlay_ref.set_preview_path([])
		return

	if turn_manager_ref.primed_action == CrewData.ActionType.MOVE and grid_overlay_ref.reachable_cells.has(world_coord):
		var path : Array[Vector2i] = match_manager_ref.build_path_to(active_crew.current_cell.world_coords, world_coord)
		grid_overlay_ref.set_preview_path(path)
	else:
		grid_overlay_ref.set_preview_path([])


func handle_cell_click(world_coord : Vector2i, cell : CellData) -> void:
	if not is_instance_valid(match_manager_ref) or not is_instance_valid(phase_manager_ref) or not is_instance_valid(turn_manager_ref):
		return
	if turn_manager_ref.turn_state in [TurnManager.TurnState.ACTION, TurnManager.TurnState.RESOLUTION]:
		return

	var is_system_phase : bool = (phase_manager_ref.current_crew_state == PhaseManager.CrewState.SELECTED)
	if cell == null:
		if is_system_phase:
			SignalBus.select_crew.emit(null)
		return

	var active_crew : CrewData = turn_manager_ref.selected_crew
	var primed : CrewData.ActionType = turn_manager_ref.primed_action
	var has_active_player : bool = is_instance_valid(active_crew) and match_manager_ref.own_crew.has(active_crew)

	# 1. Targeted primed actions (REPAIR, SHOOT, INTERACT, MAN_SYSTEM, STRAP_IN) run BEFORE crew selection
	#    so clicking a manned damaged station repairs it instead of selecting the operator.
	if has_active_player and primed != CrewData.ActionType.MOVE:
		if is_instance_valid(grid_overlay_ref) and grid_overlay_ref.targetable_cells.has(world_coord):
			var path : Array[Vector2i] = match_manager_ref.build_path_to(active_crew.current_cell.world_coords, world_coord)
			turn_manager_ref.execute_crew_action(active_crew, primed, cell, path)
			return
		if is_system_phase and cell.has_living_crew() and match_manager_ref.own_crew.has(cell.crew_member) and cell.crew_member != active_crew:
			SignalBus.select_crew.emit(cell.crew_member)
			return
		SignalBus.request_sfx.emit(GameManager.SFXType.INVALID)
		return

	# 2. System Phase: clicking a friendly crew member selects or switches to them
	if is_system_phase and cell.has_living_crew() and match_manager_ref.own_crew.has(cell.crew_member):
		SignalBus.select_crew.emit(cell.crew_member)
		return

	# 3. Default MOVE click
	if has_active_player and is_instance_valid(grid_overlay_ref) and grid_overlay_ref.reachable_cells.has(world_coord):
		var path : Array[Vector2i] = match_manager_ref.build_path_to(active_crew.current_cell.world_coords, world_coord)
		turn_manager_ref.execute_crew_action(active_crew, CrewData.ActionType.MOVE, cell, path)
		return

	# 4. Clicking empty/invalid space in System Phase deselects
	if is_system_phase:
		SignalBus.select_crew.emit(null)