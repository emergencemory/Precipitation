extends Node
class_name InputManager

enum TouchState {
	NONE,
	HOLDING,
	LONG_PRESS,
	TWO_FINGER_GESTURE,
}

const KEYBOARD_PAN_SPEED : float = 480.0       # Screen pixels/sec before zoom compensation
const KEYBOARD_ZOOM_SPEED : float = 1.6        # Continuous zoom rate/sec when holding key/stick
const WHEEL_ZOOM_IN_FACTOR : float = 1.08
const WHEEL_ZOOM_OUT_FACTOR : float = 0.925
const LONG_PRESS_THRESHOLD : float = 0.35      # Seconds to trigger cancel/back on hold
const LONG_PRESS_MOVE_TOLERANCE_PX : float = 14.0

var match_manager_ref : MatchManager = null
var phase_manager_ref : PhaseManager = null
var turn_manager_ref : TurnManager = null
var grid_overlay_ref : GridOverlay = null

var _hovered_coord : Vector2i = WorldModule.INVALID_POS
var _move_waypoints : Array[Vector2i] = []
var _committed_path : Array[Vector2i] = []
var _waypoint_path_lengths : Array[int] = []

# Mouse hold-and-release state
var _mouse_select_down : bool = false
var _mouse_select_cancelled : bool = false

# Touch gesture state
var _touch_state : TouchState = TouchState.NONE
var _touches : Dictionary[int, Vector2] = {}
var _primary_touch_index : int = -1
var _touch_start_pos : Vector2 = Vector2.ZERO
var _last_touch_pos : Vector2 = Vector2.ZERO
var _touch_start_time : float = 0.0
var _touch_moved_past_hold : bool = false
var _prev_pinch_distance : float = 0.0
var _prev_pinch_center : Vector2 = Vector2.ZERO


func _ready() -> void:
	SignalBus.select_crew.connect(_on_select_crew)
	SignalBus.prime_crew_action_requested.connect(_on_prime_crew_action_selected)


func initialize(match_manager : MatchManager, phase_manager : PhaseManager, turn_manager : TurnManager) -> void:
	match_manager_ref = match_manager
	phase_manager_ref = phase_manager
	turn_manager_ref = turn_manager


func bind_grid_overlay(overlay : GridOverlay) -> void:
	grid_overlay_ref = overlay


func _is_tactical_view_active() -> bool:
	return is_instance_valid(match_manager_ref) and is_instance_valid(grid_overlay_ref) and grid_overlay_ref.visible


func _is_player_command_allowed() -> bool:
	if not is_instance_valid(match_manager_ref) or not is_instance_valid(turn_manager_ref) or not is_instance_valid(phase_manager_ref):
		return false
	if turn_manager_ref.turn_state in [TurnManager.TurnState.ACTION, TurnManager.TurnState.RESOLUTION]:
		return false
	if phase_manager_ref.current_crew_state == PhaseManager.CrewState.INITIATIVE_ORDER:
		if not is_instance_valid(turn_manager_ref.selected_crew) or not match_manager_ref.own_crew.has(turn_manager_ref.selected_crew):
			return false
	return true


func _process(delta : float) -> void:
	if not _is_tactical_view_active():
		return

	# 1. Accumulated keyboard / gamepad camera pan
	var pan_vec : Vector2 = _get_accumulated_pan_vector()
	if pan_vec != Vector2.ZERO:
		SignalBus.request_camera_pan.emit(pan_vec * KEYBOARD_PAN_SPEED * delta)

	# 2. Continuous keyboard / gamepad zoom (Right Stick Y or held +/- keys)
	var zoom_axis : float = Input.get_axis("zoom_out", "zoom_in")
	if absf(zoom_axis) > 0.15:
		var factor : float = 1.0 + (zoom_axis * KEYBOARD_ZOOM_SPEED * delta)
		var focal : Vector2 = (
			grid_overlay_ref.get_viewport().get_mouse_position()
			if GlobalSettings.current_control_mode not in [GlobalSettings.ControlMode.CONTROLLER, GlobalSettings.ControlMode.TOUCH] else
			grid_overlay_ref.get_viewport().get_visible_rect().size * 0.5
		)
		SignalBus.request_camera_zoom.emit(factor, focal)

	# 3. Single-finger long-press detection -> triggers cancel / back step
	if _touch_state == TouchState.HOLDING and not _touch_moved_past_hold and _touches.size() == 1:
		var held_sec : float = (Time.get_ticks_msec() / 1000.0) - _touch_start_time
		if held_sec >= LONG_PRESS_THRESHOLD:
			_touch_state = TouchState.LONG_PRESS
			if DisplayServer.is_touchscreen_available():
				Input.vibrate_handheld(40)
			_handle_cancel_action()


func _get_accumulated_pan_vector() -> Vector2:
	var raw_pan : Vector2 = Input.get_vector("pan_left", "pan_right", "pan_up", "pan_down")
	if raw_pan == Vector2.ZERO:
		return Vector2.ZERO

	# Avoid panning the camera with W/A/S/D while those same keys are stepping waypoints
	var stepping_waypoints : bool = (
		_is_player_command_allowed()
		and turn_manager_ref.primed_action == CrewData.ActionType.MOVE
		and is_instance_valid(turn_manager_ref.selected_crew)
	)
	if stepping_waypoints:
		var move_vec : Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if move_vec != Vector2.ZERO:
			# Still allow Arrow keys or Left Stick if pressed simultaneously
			var alt_x : float = Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
			var alt_y : float = Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
			if Input.is_key_pressed(KEY_LEFT): alt_x -= 1.0
			if Input.is_key_pressed(KEY_RIGHT): alt_x += 1.0
			if Input.is_key_pressed(KEY_UP): alt_y -= 1.0
			if Input.is_key_pressed(KEY_DOWN): alt_y += 1.0
			var alt_pan : Vector2 = Vector2(alt_x, alt_y)
			return alt_pan.normalized() if alt_pan.length() > 1.0 else (alt_pan if alt_pan.length() > 0.15 else Vector2.ZERO)

	return raw_pan


func _screen_pos_to_world_coord(screen_pos : Vector2) -> Vector2i:
	var canvas_xform : Transform2D = grid_overlay_ref.get_global_transform_with_canvas()
	var local_pos : Vector2 = canvas_xform.affine_inverse() * screen_pos
	return match_manager_ref.local_pos_to_world(local_pos)


func _update_hover_from_coord(new_coord : Vector2i) -> void:
	if new_coord != _hovered_coord:
		_hovered_coord = new_coord
		grid_overlay_ref.set_hovered_coord(_hovered_coord)
	var cell : CellData = match_manager_ref.get_world_cell(_hovered_coord)
	handle_cell_hover(_hovered_coord, cell)


func _unhandled_input(event : InputEvent) -> void:
	if not _is_tactical_view_active():
		return

	# Ignore synthetic mouse events generated by Emulate Mouse From Touch
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return

	# 1. Discrete mouse wheel / tap zoom_in & zoom_out
	if event is InputEventMouseButton and event.pressed:
		if event.is_action("zoom_in"):
			SignalBus.request_camera_zoom.emit(WHEEL_ZOOM_IN_FACTOR, event.position)
			get_viewport().set_input_as_handled()
			return
		elif event.is_action("zoom_out"):
			SignalBus.request_camera_zoom.emit(WHEEL_ZOOM_OUT_FACTOR, event.position)
			get_viewport().set_input_as_handled()
			return

	# 2. Touch screen press / release (1-finger tap/long-press, 2-finger pan/pinch)
	if event is InputEventScreenTouch:
		_handle_screen_touch(event as InputEventScreenTouch)
		get_viewport().set_input_as_handled()
		return

	if event is InputEventScreenDrag:
		_handle_screen_drag(event as InputEventScreenDrag)
		get_viewport().set_input_as_handled()
		return

	# 3. Mouse hover tracking (updates path/shot preview live, including while holding left-click)
	if event is InputEventMouseMotion:
		_update_hover_from_coord(_screen_pos_to_world_coord(event.position))
		return

	if not _is_player_command_allowed():
		_mouse_select_down = false
		_mouse_select_cancelled = false
		_update_tactical_previews(null, CrewData.ActionType.PASS, WorldModule.INVALID_POS, _move_waypoints)
		return

	# 4. Cancel / Right-Click
	var cancel_pressed : bool = event.is_action_pressed("cancel") or (
		event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT
	)
	if cancel_pressed:
		if _mouse_select_down:
			_mouse_select_down = false
			_mouse_select_cancelled = true
			SignalBus.request_sfx.emit(GameManager.SFXType.CLICK_TAP_1)
			get_viewport().set_input_as_handled()
			return
		if _handle_cancel_action():
			get_viewport().set_input_as_handled()
		return

	# 5. Directional 1-tile waypoint stepping when MOVE is primed
	if turn_manager_ref.primed_action == CrewData.ActionType.MOVE and is_instance_valid(turn_manager_ref.selected_crew):
		var move_dir : Vector2i = Vector2i.ZERO
		if event.is_action_pressed("move_up"):
			move_dir = Vector2i.UP
		elif event.is_action_pressed("move_down"):
			move_dir = Vector2i.DOWN
		elif event.is_action_pressed("move_left"):
			move_dir = Vector2i.LEFT
		elif event.is_action_pressed("move_right"):
			move_dir = Vector2i.RIGHT

		if move_dir != Vector2i.ZERO:
			_handle_directional_move_step(turn_manager_ref.selected_crew, move_dir)
			get_viewport().set_input_as_handled()
			return

	# 6. Execute keybind
	if event.is_action_pressed("execute") and is_instance_valid(turn_manager_ref.selected_crew):
		_handle_execute_action_key(turn_manager_ref.selected_crew)
		get_viewport().set_input_as_handled()
		return

	# 7. Mouse / Gamepad "select": Press -> Preview, Release -> Execute
	if event.is_action_pressed("select"):
		_mouse_select_down = true
		_mouse_select_cancelled = false
		if event is InputEventMouseButton:
			_update_hover_from_coord(_screen_pos_to_world_coord(event.position))
		get_viewport().set_input_as_handled()
		return

	if event.is_action_released("select"):
		if _mouse_select_down:
			var should_execute : bool = not _mouse_select_cancelled
			_mouse_select_down = false
			_mouse_select_cancelled = false
			if event is InputEventMouseButton:
				_update_hover_from_coord(_screen_pos_to_world_coord(event.position))
			if should_execute:
				handle_cell_click(_hovered_coord, match_manager_ref.get_world_cell(_hovered_coord))
			get_viewport().set_input_as_handled()
		return

	# Check crew selection hotkeys (1-8 on keyboard, Right Stick Left/Right or Tab on controller/keyboard)
	if _handle_crew_selection_hotkeys(event):
		get_viewport().set_input_as_handled()
		return

func _handle_crew_selection_hotkeys(event : InputEvent) -> bool:
	if not is_instance_valid(match_manager_ref) or not is_instance_valid(phase_manager_ref):
		return false

	# Only allow manual crew switching when player can freely pick units (System Phase)
	if phase_manager_ref.current_crew_state != PhaseManager.CrewState.SELECTED:
		return false

	var living_own_crew : Array[CrewData] = []
	for member : CrewData in match_manager_ref.own_crew:
		if is_instance_valid(member) and member.current_state != CrewData.CrewState.DEAD:
			living_own_crew.append(member)

	if living_own_crew.is_empty():
		return false

	# Direct 1-8 hotkeys
	for idx : int in range(8):
		var action_name : String = "select_crew_%d" % (idx + 1)
		if event.is_action_pressed(action_name):
			if idx < living_own_crew.size():
				SignalBus.select_crew.emit(living_own_crew[idx])
				SignalBus.request_sfx.emit(GameManager.SFXType.CLICK_TAP_1)
			else:
				SignalBus.request_sfx.emit(GameManager.SFXType.INVALID)
			return true

	# Relative cycle (next_crew / prev_crew) for controller or Tab
	var cycle_dir : int = 0
	if event.is_action_pressed("next_crew"):
		cycle_dir = 1
	elif event.is_action_pressed("prev_crew"):
		cycle_dir = -1

	if cycle_dir != 0:
		var current_crew : CrewData = turn_manager_ref.selected_crew
		var current_idx : int = living_own_crew.find(current_crew)
		var next_idx : int = 0
		if current_idx != -1:
			next_idx = posmod(current_idx + cycle_dir, living_own_crew.size())
		SignalBus.select_crew.emit(living_own_crew[next_idx])
		SignalBus.request_sfx.emit(GameManager.SFXType.CLICK_TAP_1)
		return true

	return false


func _handle_cancel_action() -> bool:
	# 1. If a HUD button already has focus, release focus back to the tactical grid
	var viewport : Viewport = get_viewport()
	var focused : Control = viewport.gui_get_focus_owner() if is_instance_valid(viewport) else null
	if is_instance_valid(focused):
		viewport.gui_release_focus()
		SignalBus.request_sfx.emit(GameManager.SFXType.CLICK_TAP_1)
		return true

	if is_instance_valid(turn_manager_ref.selected_crew):
		# 2. Pop last queued movement waypoint if any exist
		if turn_manager_ref.primed_action == CrewData.ActionType.MOVE and _pop_last_move_waypoint(turn_manager_ref.selected_crew):
			return true

		# 3. Reset a non-default primed action (e.g. SHOOT / REPAIR) back to default (MOVE)
		var default_action : CrewData.ActionType = TurnManager._get_default_action_for_crew(turn_manager_ref.selected_crew)
		if turn_manager_ref.primed_action != default_action:
			turn_manager_ref.primed_action = default_action
			turn_manager_ref._refresh_selection_overlays()
			SignalBus.request_sfx.emit(GameManager.SFXType.CLICK_TAP_1)
			return true

		# 4. In System Phase, deselect the active crew member
		if phase_manager_ref.current_crew_state == PhaseManager.CrewState.SELECTED:
			SignalBus.select_crew.emit(null)
			return true

	# 5. Nothing left on the map to cancel -> hand focus to the visible HUD action buttons
	SignalBus.request_focus_hud_action.emit()
	return true

#	return false

# ==============================================================================
# TOUCH GESTURE HANDLING (1-FINGER TAP/HOLD/LONG-PRESS, 2-FINGER PAN & PINCH)
# ==============================================================================

func _handle_screen_touch(touch : InputEventScreenTouch) -> void:
	if touch.pressed:
		_touches[touch.index] = touch.position

		if _touches.size() == 1:
			_touch_state = TouchState.HOLDING
			_primary_touch_index = touch.index
			_touch_start_pos = touch.position
			_last_touch_pos = touch.position
			_touch_start_time = Time.get_ticks_msec() / 1000.0
			_touch_moved_past_hold = false
			_prev_pinch_distance = 0.0

			if _is_player_command_allowed():
				_update_hover_from_coord(_screen_pos_to_world_coord(touch.position))
		elif _touches.size() >= 2:
			# Second finger touched down: switch immediately to two-finger pan + pinch zoom
			_touch_state = TouchState.TWO_FINGER_GESTURE
			var pts : Array[Vector2] = _touches.values()
			_prev_pinch_distance = pts[0].distance_to(pts[1])
			_prev_pinch_center = (pts[0] + pts[1]) * 0.5
	else:
		_touches.erase(touch.index)

		if _touches.is_empty():
			if _touch_state == TouchState.HOLDING and _is_player_command_allowed():
				_update_hover_from_coord(_screen_pos_to_world_coord(_last_touch_pos))
				handle_cell_click(_hovered_coord, match_manager_ref.get_world_cell(_hovered_coord))
			_reset_touch_state()
		elif _touches.size() == 1 and _touch_state == TouchState.TWO_FINGER_GESTURE:
			# Keep gesture state until the remaining finger lifts so releasing a pinch never triggers a move
			_prev_pinch_distance = 0.0


func _handle_screen_drag(drag : InputEventScreenDrag) -> void:
	_touches[drag.index] = drag.position

	if _touches.size() >= 2 or _touch_state == TouchState.TWO_FINGER_GESTURE:
		_touch_state = TouchState.TWO_FINGER_GESTURE
		if _touches.size() >= 2:
			var pts : Array[Vector2] = _touches.values()
			var current_center : Vector2 = (pts[0] + pts[1]) * 0.5
			var current_distance : float = pts[0].distance_to(pts[1])

			# Two-finger swipe -> Pan camera
			if _prev_pinch_center != Vector2.ZERO:
				var pan_delta : Vector2 = _prev_pinch_center - current_center
				if pan_delta != Vector2.ZERO:
					SignalBus.request_camera_pan.emit(pan_delta)
			_prev_pinch_center = current_center

			# Pinch / unpinch -> Zoom camera around midpoint between fingers
			if _prev_pinch_distance > 12.0 and current_distance > 12.0:
				var zoom_factor : float = clampf(current_distance / _prev_pinch_distance, 0.85, 1.15)
				SignalBus.request_camera_zoom.emit(zoom_factor, current_center)
			_prev_pinch_distance = current_distance
		return

	# Single-finger drag: update path / target preview live under finger; cancel long-press if moved far
	if _touch_state == TouchState.HOLDING and drag.index == _primary_touch_index:
		_last_touch_pos = drag.position
		if drag.position.distance_to(_touch_start_pos) > LONG_PRESS_MOVE_TOLERANCE_PX:
			_touch_moved_past_hold = true
		if _is_player_command_allowed():
			_update_hover_from_coord(_screen_pos_to_world_coord(drag.position))


func _reset_touch_state() -> void:
	_touch_state = TouchState.NONE
	_touches.clear()
	_primary_touch_index = -1
	_touch_moved_past_hold = false
	_prev_pinch_distance = 0.0
	_prev_pinch_center = Vector2.ZERO




# ==============================================================================
# WAYPOINT, EXECUTION & HOVER LOGIC (UNCHANGED)
# ==============================================================================

func _handle_directional_move_step(crew : CrewData, dir : Vector2i) -> void:
	if not is_instance_valid(crew) or crew.current_cell == null:
		return

	var anchor : Vector2i = _get_current_move_anchor(crew)
	var next_coord : Vector2i = anchor + dir

	var prev_anchor : Vector2i = WorldModule.INVALID_POS
	if _move_waypoints.size() >= 2:
		prev_anchor = _move_waypoints[_move_waypoints.size() - 2]
	elif _move_waypoints.size() == 1:
		prev_anchor = crew.current_cell.world_coords

	if next_coord == prev_anchor:
		_pop_last_move_waypoint(crew)
	else:
		_try_add_move_waypoint(crew, next_coord)


func _handle_execute_action_key(crew : CrewData) -> void:
	if not is_instance_valid(crew) or crew.current_cell == null or not match_manager_ref.own_crew.has(crew):
		return

	var primed : CrewData.ActionType = turn_manager_ref.primed_action

	if primed == CrewData.ActionType.MOVE:
		if not _move_waypoints.is_empty() and _committed_path.size() >= 2:
			var final_path : Array[Vector2i] = _committed_path.duplicate()
			var dest_coord : Vector2i = final_path[final_path.size() - 1]
			var dest_cell : CellData = match_manager_ref.get_world_cell(dest_coord)
			clear_move_waypoints(false)
			if dest_cell != null:
				turn_manager_ref.execute_crew_action(crew, CrewData.ActionType.MOVE, dest_cell, final_path)
			return

		if is_instance_valid(grid_overlay_ref) and grid_overlay_ref.reachable_cells.has(_hovered_coord):
			var hover_path : Array[Vector2i] = _build_stitched_preview_path(crew, _hovered_coord)
			if hover_path.size() >= 2:
				var hover_cell : CellData = match_manager_ref.get_world_cell(_hovered_coord)
				clear_move_waypoints(false)
				if hover_cell != null:
					turn_manager_ref.execute_crew_action(crew, CrewData.ActionType.MOVE, hover_cell, hover_path)
				return

		SignalBus.request_sfx.emit(GameManager.SFXType.INVALID)
		return

	if is_instance_valid(grid_overlay_ref) and not grid_overlay_ref.targetable_cells.is_empty():
		var target_coord : Vector2i = WorldModule.INVALID_POS
		if grid_overlay_ref.targetable_cells.has(_hovered_coord):
			target_coord = _hovered_coord
		elif grid_overlay_ref.targetable_cells.size() == 1:
			target_coord = grid_overlay_ref.targetable_cells.keys()[0]

		if target_coord != WorldModule.INVALID_POS:
			var target_cell : CellData = match_manager_ref.get_world_cell(target_coord)
			if target_cell != null:
				var path : Array[Vector2i] = match_manager_ref.build_path_to(crew.current_cell.world_coords, target_coord)
				turn_manager_ref.execute_crew_action(crew, primed, target_cell, path)
				return

	SignalBus.request_sfx.emit(GameManager.SFXType.INVALID)


func handle_cell_hover(world_coord : Vector2i, _cell : CellData) -> void:
	if not is_instance_valid(grid_overlay_ref) or not _is_player_command_allowed():
		if is_instance_valid(grid_overlay_ref):
			grid_overlay_ref.set_preview_path([], [])
		_update_tactical_previews(null, CrewData.ActionType.PASS, WorldModule.INVALID_POS, _move_waypoints)
		return

	var crew : CrewData = turn_manager_ref.selected_crew
	if not is_instance_valid(crew) or crew.current_cell == null or not match_manager_ref.own_crew.has(crew):
		grid_overlay_ref.set_preview_path([], [])
		return

	if turn_manager_ref.primed_action == CrewData.ActionType.MOVE:
		var full_preview : Array[Vector2i] = _build_stitched_preview_path(crew, world_coord)
		grid_overlay_ref.set_preview_path(full_preview, _move_waypoints)
		_update_tactical_previews(crew, CrewData.ActionType.MOVE, world_coord, full_preview)
	else:
		grid_overlay_ref.set_preview_path([], [])
		_update_tactical_previews(crew, turn_manager_ref.primed_action, world_coord, [])


func handle_cell_click(world_coord : Vector2i, cell : CellData) -> void:
	if not _is_player_command_allowed():
		return

	var is_system_phase : bool = (phase_manager_ref.current_crew_state == PhaseManager.CrewState.SELECTED)
	if cell == null:
		if is_system_phase:
			SignalBus.select_crew.emit(null)
		return

	var active_crew : CrewData = turn_manager_ref.selected_crew
	var primed : CrewData.ActionType = turn_manager_ref.primed_action
	var has_active_player : bool = is_instance_valid(active_crew) and match_manager_ref.own_crew.has(active_crew)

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

	if is_system_phase and cell.has_living_crew() and match_manager_ref.own_crew.has(cell.crew_member):
		SignalBus.select_crew.emit(cell.crew_member)
		return

	if has_active_player and is_instance_valid(grid_overlay_ref) and grid_overlay_ref.reachable_cells.has(world_coord):
		if Input.is_action_pressed("prime_waypoint"):
			_try_add_move_waypoint(active_crew, world_coord)
			return

		var final_path : Array[Vector2i] = _build_stitched_preview_path(active_crew, world_coord)
		if final_path.size() >= 2:
			var dest_coord : Vector2i = final_path[final_path.size() - 1]
			var dest_cell : CellData = match_manager_ref.get_world_cell(dest_coord)
			clear_move_waypoints(false)
			if dest_cell != null:
				turn_manager_ref.execute_crew_action(active_crew, CrewData.ActionType.MOVE, dest_cell, final_path)
		return

	if is_system_phase:
		SignalBus.select_crew.emit(null)


func _on_select_crew(_crew_data : CrewData) -> void:
	_mouse_select_down = false
	_mouse_select_cancelled = false
	clear_move_waypoints(false)


func _on_prime_crew_action_selected(_action : CrewData.ActionType) -> void:
	_mouse_select_down = false
	_mouse_select_cancelled = false
	clear_move_waypoints(false)


func _get_remaining_move_steps(crew : CrewData) -> int:
	var total_steps : int = TurnManager.get_crew_move_steps(crew)
	var used_steps : int = maxi(0, _committed_path.size() - 1)
	return maxi(0, total_steps - used_steps)


func _get_current_move_anchor(crew : CrewData) -> Vector2i:
	if not _move_waypoints.is_empty():
		return _move_waypoints[_move_waypoints.size() - 1]
	return crew.current_cell.world_coords


func _build_stitched_preview_path(crew : CrewData, hover_coord : Vector2i) -> Array[Vector2i]:
	var full_path : Array[Vector2i] = _committed_path.duplicate()
	if full_path.is_empty():
		full_path.append(crew.current_cell.world_coords)

	if is_instance_valid(grid_overlay_ref) and grid_overlay_ref.reachable_cells.has(hover_coord):
		var anchor : Vector2i = _get_current_move_anchor(crew)
		if hover_coord != anchor:
			var tail : Array[Vector2i] = match_manager_ref.build_path_to(anchor, hover_coord)
			if tail.size() >= 2:
				full_path.append_array(tail.slice(1))
	var return_value : Array[Vector2i] = []
	if full_path.size() >= 2:
		return_value = full_path
	return return_value


func clear_move_waypoints(refresh_overlay : bool = true) -> void:
	var had_waypoints : bool = not _move_waypoints.is_empty() or not _committed_path.is_empty()
	_move_waypoints.clear()
	_committed_path.clear()
	_waypoint_path_lengths.clear()
	if refresh_overlay and is_instance_valid(turn_manager_ref):
		turn_manager_ref._refresh_selection_overlays()
		if is_instance_valid(match_manager_ref) and is_instance_valid(match_manager_ref.own_ship_map_instance) and is_instance_valid(match_manager_ref.own_ship_map_instance.preview_overlay):
			match_manager_ref.own_ship_map_instance.preview_overlay.clear_all()
		if had_waypoints and is_instance_valid(grid_overlay_ref):
			handle_cell_hover(_hovered_coord, match_manager_ref.get_world_cell(_hovered_coord))


func _try_add_move_waypoint(crew : CrewData, target_coord : Vector2i) -> bool:
	if not is_instance_valid(grid_overlay_ref) or not grid_overlay_ref.reachable_cells.has(target_coord):
		SignalBus.request_sfx.emit(GameManager.SFXType.INVALID)
		return false

	var anchor : Vector2i = _get_current_move_anchor(crew)
	if target_coord == anchor:
		return false

	var leg : Array[Vector2i] = match_manager_ref.build_path_to(anchor, target_coord)
	if leg.size() < 2:
		return false

	if _committed_path.is_empty():
		_committed_path.append(crew.current_cell.world_coords)

	_committed_path.append_array(leg.slice(1))
	_move_waypoints.append(target_coord)
	_waypoint_path_lengths.append(_committed_path.size())

	_refresh_active_waypoint_range(crew)
	SignalBus.request_sfx.emit(GameManager.SFXType.CLICK_TAP_1)
	return true


func _pop_last_move_waypoint(crew : CrewData) -> bool:
	if _move_waypoints.is_empty():
		return false

	_move_waypoints.pop_back()
	if not _waypoint_path_lengths.is_empty():
		_waypoint_path_lengths.pop_back()

	if _move_waypoints.is_empty():
		clear_move_waypoints(true)
		SignalBus.request_sfx.emit(GameManager.SFXType.CLICK_TAP_1)
		return true

	var prev_end_size : int = _waypoint_path_lengths[_waypoint_path_lengths.size() - 1]
	_committed_path = _committed_path.slice(0, prev_end_size)

	_refresh_active_waypoint_range(crew)
	if is_instance_valid(grid_overlay_ref):
		handle_cell_hover(_hovered_coord, match_manager_ref.get_world_cell(_hovered_coord))
	SignalBus.request_sfx.emit(GameManager.SFXType.CLICK_TAP_1)
	return true


func _refresh_active_waypoint_range(crew : CrewData) -> void:
	var anchor : Vector2i = _get_current_move_anchor(crew)
	var remaining : int = _get_remaining_move_steps(crew)
	var next_reachable : Dictionary[Vector2i, int] = (
		match_manager_ref.compute_reachable_cells(anchor, remaining)
		if remaining > 0 else
		({ anchor: 0 } as Dictionary[Vector2i, int])
	)
	grid_overlay_ref.set_move_range(next_reachable, crew.current_action_points == 1)
	grid_overlay_ref.set_preview_path(_committed_path, _move_waypoints)
	_update_tactical_previews(crew, CrewData.ActionType.MOVE, anchor, _committed_path)


func _update_tactical_previews(
	selected_crew : CrewData,
	primed_action : int,
	hovered_coord : Vector2i,
	preview_move_path : Array[Vector2i]
) -> void:
	if not is_instance_valid(match_manager_ref) or not is_instance_valid(match_manager_ref.own_ship_map_instance) or not is_instance_valid(match_manager_ref.own_ship_map_instance.preview_overlay):
		return

	var overlay : TacticalPreview = match_manager_ref.own_ship_map_instance.preview_overlay
	if selected_crew == null or selected_crew.current_cell == null or primed_action == CrewData.ActionType.PASS:
		overlay.clear_all()
		return

	var is_move : bool = (primed_action == CrewData.ActionType.MOVE)
	var is_shoot : bool = (primed_action == CrewData.ActionType.SHOOT)

	var planned_path : Array[Vector2i] = []
	if is_move:
		planned_path = preview_move_path

	var ow_triggers : Array[Dictionary] = turn_manager_ref.preview_overwatch_triggers(
		selected_crew,
		primed_action,
		planned_path
	)
	overlay.set_overwatch_triggers(ow_triggers)

	if is_shoot:
		var hovered_cell : CellData = match_manager_ref.get_world_cell(hovered_coord)
		if hovered_cell != null and hovered_cell.has_living_crew() and not match_manager_ref.own_crew.has(hovered_cell.crew_member):
			var target_crew : CrewData = hovered_cell.crew_member
			var can_shoot_target : bool = true
			if not is_instance_valid(grid_overlay_ref) or not grid_overlay_ref.targetable_cells.has(hovered_coord):
				can_shoot_target = false
			if not selected_crew.can_execute_action(CrewData.ActionType.SHOOT, hovered_cell, turn_manager_ref._get_ship_for_crew(selected_crew)):
				can_shoot_target = false
			var peek_origin : Vector2i = match_manager_ref.get_peek_world_coord(
				selected_crew.current_cell.world_coords,
				hovered_coord
			)
			var breakdown : Dictionary = turn_manager_ref.evaluate_shot_breakdown(
				selected_crew,
				target_crew,
				peek_origin,
				0,
				false
			)
			breakdown["has_los"] = can_shoot_target
			breakdown["blocked"] = not can_shoot_target
			overlay.set_shot_preview(peek_origin, hovered_coord, breakdown)
			return

	overlay.clear_shot_preview()