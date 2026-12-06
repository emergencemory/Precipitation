extends Node
class_name TurnManager


enum TurnState {
	NONE,
	READY,
	ACTION,
	RESOLUTION,
}

const G_WALL_IMPACT_DAMAGE : float = 8.0
const G_STEP_DELAY : float = 0.08
const G_IMPACT_BASE_DMG : float = 7.5   # 1G = 7.5, 2G = 15, 3G = 22.5, 4G = 30, 5G = 37.5
const BURST_SUBSEQUENT_SHOT_PENALTY : float = 0.22
const TURN_TRANSITION_DELAY : float = 0.40
const ROUND_BANNER_DELAY : float = 0.45
const AI_PRE_ACTION_DELAY : float = 0.35
const AI_POST_MOVE_DELAY : float = 0.25
const MOVE_STEP_DURATION : float = 0.20
const SHOT_CAM_PAN_SEC : float = 0.20
const SHOT_CAM_BEAT_SEC : float = 0.32
const POST_SHOT_PAUSE_SEC : float = 0.65
const OVERWATCH_PEEK_HOLD_DELAY : float = 0.60
const OVERWATCH_POST_SHOT_DELAY : float = 0.60

var turn_state : TurnState = TurnState.NONE
var selected_crew : CrewData = null
var primed_action : CrewData.ActionType = CrewData.ActionType.MOVE
var initiative_queue : Array[CrewData] = []
var acted_this_round : Array[CrewData] = []
var boarding_round : int = 1

var match_manager_ref : MatchManager = null
var phase_manager_ref : PhaseManager = null

var loot_pool : Array[GameData.ItemType] = []
var fallen_crew_names : Array[String] = []

var _match_ended : bool = false

var _system_phase_completed_crew : Array[CrewData] = []
#ai
var objective_defended : bool = false

signal initiative_order_updated

func _ready() -> void:
	SignalBus.select_crew.connect(_on_select_crew)
	SignalBus.prime_crew_action_requested.connect(_on_request_prime_crew_action)
	SignalBus.execute_crew_action_requested.connect(_on_execute_crew_action_requested)

func reset() -> void:
	turn_state = TurnState.NONE
	primed_action = CrewData.ActionType.MOVE
	selected_crew = null
	initiative_queue.clear()
	acted_this_round.clear()
	boarding_round = 1

func initialize(match_manager : MatchManager, phase_manager : PhaseManager) -> void:
	match_manager_ref = match_manager
	phase_manager_ref = phase_manager

static func _get_default_action_for_crew(crew : CrewData) -> CrewData.ActionType:
	if not is_instance_valid(crew):
		return CrewData.ActionType.MOVE
	if crew.can_prime_action(CrewData.ActionType.UNSTRAP):
		return CrewData.ActionType.UNSTRAP
	return CrewData.ActionType.MOVE

# Called by HUD action buttons (Shoot, Repair, Strap In, Man System, etc.)
func _on_request_prime_crew_action(action_type : CrewData.ActionType) -> void:
	if not is_instance_valid(selected_crew) or not is_instance_valid(match_manager_ref):
		return

	var crew_ship : ShipData = _get_ship_for_crew(selected_crew)
	var adj_cells : Array[CellData] = []
	if selected_crew.current_cell != null:
		adj_cells = match_manager_ref.get_adjacent_cells(selected_crew.current_cell.world_coords)

	if not selected_crew.can_prime_action(action_type, adj_cells, crew_ship):
		SignalBus.request_sfx.emit(GameManager.SFXType.INVALID)
		return

	# Self-targeted instant actions execute immediately without waiting for a tile click
	if action_type in [
		CrewData.ActionType.RELOAD,
		CrewData.ActionType.SET_OVERWATCH,
		CrewData.ActionType.HUNKER,
		CrewData.ActionType.UNSTRAP,
		CrewData.ActionType.PASS,
	]:
		execute_crew_action(selected_crew, action_type, selected_crew.current_cell)
		return

	primed_action = action_type
	_refresh_selection_overlays()

	if action_type == CrewData.ActionType.SHOOT:
		_focus_closest_shoot_target(selected_crew)

func _focus_closest_shoot_target(shooter : CrewData) -> void:
	if not is_instance_valid(shooter) or shooter.current_cell == null or not is_instance_valid(match_manager_ref):
		return

	var closest_target : CrewData = null
	var best_dist_sq : float = INF
	var origin : Vector2i = shooter.current_cell.world_coords

	for target : CrewData in shooter.line_of_sight_targets:
		if not is_instance_valid(target) or target.current_state == CrewData.CrewState.DEAD or target.current_cell == null:
			continue
		if not shooter.can_execute_action(CrewData.ActionType.SHOOT, target.current_cell):
			continue
		var dist_sq : float = Vector2(origin).distance_squared_to(Vector2(target.current_cell.world_coords))
		if dist_sq < best_dist_sq:
			best_dist_sq = dist_sq
			closest_target = target

	if closest_target != null:
		var target_pawn : Pawn = match_manager_ref.crew_pawn_lookup.get(closest_target, null)
		if is_instance_valid(target_pawn):
			match_manager_ref.focus_camera_on_world_pos(target_pawn.global_position, Vector2.INF, 0.15)

func _refresh_selection_overlays() -> void:
	if turn_state == TurnState.ACTION:
		return
	if not is_instance_valid(match_manager_ref) or not is_instance_valid(match_manager_ref.grid_overlay):
		return

	match_manager_ref.grid_overlay.clear_overlays()
	if is_instance_valid(match_manager_ref.own_ship_map_instance) and is_instance_valid(match_manager_ref.own_ship_map_instance.preview_overlay):
		match_manager_ref.own_ship_map_instance.preview_overlay.clear_all()

	# Never render player movement/target grids when nothing is selected or an AI unit is active
	if not is_instance_valid(selected_crew) or selected_crew.current_state == CrewData.CrewState.DEAD or selected_crew.current_cell == null:
		_sync_crew_action_bar()
		return
	if not match_manager_ref.own_crew.has(selected_crew):
		_sync_crew_action_bar()
		return
	if primed_action != CrewData.ActionType.SHOOT and is_instance_valid(match_manager_ref.own_ship_map_instance):
		match_manager_ref.own_ship_map_instance.reposition_camera(
			match_manager_ref.world_to_local_pos(selected_crew.current_cell.world_coords)
		)

	var crew_ship : ShipData = _get_ship_for_crew(selected_crew)

	# 1. Targeted primed actions (REPAIR, SHOOT, INTERACT, MAN_SYSTEM, STRAP_IN)
	if primed_action != CrewData.ActionType.MOVE:
		var valid_targets : Array[Vector2i] = []
		if primed_action == CrewData.ActionType.SHOOT:
			for enemy : CrewData in selected_crew.line_of_sight_targets:
				if is_instance_valid(enemy) and enemy.current_state != CrewData.CrewState.DEAD and enemy.current_cell != null:
					if selected_crew.can_execute_action(CrewData.ActionType.SHOOT, enemy.current_cell, crew_ship):
						valid_targets.append(enemy.current_cell.world_coords)
		else:
			var candidates : Array[CellData] = match_manager_ref.get_adjacent_cells(selected_crew.current_cell.world_coords)
			candidates.append(selected_crew.current_cell)
			for cell : CellData in candidates:
				if cell != null and selected_crew.can_execute_action(primed_action, cell, crew_ship):
					valid_targets.append(cell.world_coords)

		match_manager_ref.grid_overlay.set_targetable_cells(valid_targets)
		_sync_crew_action_bar()
		return

	# 2. Default MOVE mode: compute reachable floor tiles
	if not _is_crew_restrained(selected_crew) and selected_crew.current_action_points > 0:
		var move_steps : int = get_crew_move_steps(selected_crew)#clampi(int(selected_crew.stats[GameData.StatType.AGILITY] / 12.0) + 3, 2, 7)
		var reachable : Dictionary[Vector2i, int] = match_manager_ref.compute_reachable_cells(
			selected_crew.current_cell.world_coords,
			move_steps
		)
		match_manager_ref.grid_overlay.set_move_range(reachable, selected_crew.current_action_points == 1)

	_sync_crew_action_bar()


# ==============================================================================
# SYSTEM PHASE (On-Demand Individual Crew Turns)
# ==============================================================================




func begin_system_phase_turn(own_crew : Array[CrewData]) -> void:
	_system_phase_completed_crew.clear()
	for crew : CrewData in own_crew:
		if is_instance_valid(crew) and crew.current_state != CrewData.CrewState.DEAD:
			crew.current_action_points = CrewData.MAX_ACTION_POINTS
			crew.current_action = CrewData.ActionType.PASS
	turn_state = TurnState.READY
	auto_select_unrestrained_crew()

func auto_select_unrestrained_crew(after_crew : CrewData = null) -> void:
	if not is_instance_valid(match_manager_ref) or match_manager_ref.own_crew.is_empty():
		return

	var count : int = match_manager_ref.own_crew.size()
	var start_idx : int = 0
	if is_instance_valid(after_crew):
		var found_idx : int = match_manager_ref.own_crew.find(after_crew)
		if found_idx != -1:
			start_idx = (found_idx + 1) % count

	var next_unrestrained : CrewData = null
	for offset : int in range(count):
		var candidate : CrewData = match_manager_ref.own_crew[(start_idx + offset) % count]
		if not is_instance_valid(candidate) or candidate.current_state == CrewData.CrewState.DEAD:
			continue
		if _is_crew_restrained(candidate) or candidate.current_action_points <= 0:
			continue
		if _system_phase_completed_crew.has(candidate):
			continue
		next_unrestrained = candidate
		break

	selected_crew = next_unrestrained
	primed_action = TurnManager._get_default_action_for_crew(next_unrestrained)
	turn_state = TurnState.READY
	_refresh_selection_overlays()
	SignalBus.select_crew.emit(next_unrestrained)

func _on_select_crew(crew : CrewData) -> void:
	#var phase_manager : PhaseManager = get_parent().phase_manager
	if not is_instance_valid(phase_manager_ref):
		_refresh_selection_overlays()
		return
	if phase_manager_ref.current_crew_state == PhaseManager.CrewState.INITIATIVE_ORDER:
		if crew != selected_crew:
			_refresh_selection_overlays()
			return
		_refresh_selection_overlays()
		return

	if phase_manager_ref.current_crew_state != PhaseManager.CrewState.SELECTED:
		return

	if not is_instance_valid(crew):
		selected_crew = null
		primed_action = CrewData.ActionType.MOVE
		turn_state = TurnState.READY
		_refresh_selection_overlays()
		return
	if crew.current_state == CrewData.CrewState.DEAD:
		return
	selected_crew = crew
	#if selected_crew.can_take_action(CrewData.ActionType.MOVE, null):
	primed_action = TurnManager._get_default_action_for_crew(crew)
	#if selected_crew.can_take_action(CrewData.ActionType.UNSTRAP, null):
	#	primed_action = CrewData.ActionType.UNSTRAP # or always move even if it isn't a valid move?
	#else:
	#	if OS.is_debug_build():
	#		print("Crew can't take expected action")
	turn_state = TurnState.READY
	_refresh_selection_overlays()

# ==============================================================================
# ACTION EXECUTION & INTERRUPTIBLE OVERWATCH CHAINS
# ==============================================================================

func _on_execute_crew_action_requested(action_type : CrewData.ActionType) -> void:
	if is_instance_valid(selected_crew) and selected_crew.current_cell != null:
		execute_crew_action(selected_crew, action_type, selected_crew.current_cell)

func execute_crew_action(crew : CrewData, action_type : CrewData.ActionType, target_cell : CellData = crew.current_cell, move_path : Array[Vector2i] = []) -> bool:
	if not is_instance_valid(crew) or not crew.can_execute_action(action_type, target_cell):
		return false

	if not is_instance_valid(match_manager_ref) or not is_instance_valid(match_manager_ref.grid_overlay):
		return false

	var crew_ship : ShipData = _get_ship_for_crew(crew)
	if not is_instance_valid(crew) or not crew.can_execute_action(action_type, target_cell, crew_ship):
		return false

	turn_state = TurnState.ACTION
	match_manager_ref.grid_overlay.clear_overlays()

	crew.take_action(action_type, target_cell)

	if CrewData._provokes_overwatch(action_type):
		if action_type == CrewData.ActionType.MOVE:
			await _execute_interruptible_move(crew, move_path)
		else:
			if crew.is_peeking_from_cover():
				await _begin_pawn_peek(crew, target_cell)
			await _trigger_overwatch_chain(crew, crew.current_cell)

		# Only apply world effects & complete action if apply_damage() didn't interrupt or kill the unit
		if crew.current_state == CrewData.CrewState.ACTING:
			await _apply_action_world_effects(crew, action_type, target_cell)
			if crew.current_state == CrewData.CrewState.ACTING:
				crew.resolve_action(action_type, target_cell if target_cell != null else crew.current_cell)
		elif crew.current_state != CrewData.CrewState.DEAD:
			SignalBus.add_to_log.emit("%s's %s was interrupted by enemy fire!" % [crew.crew_name, CrewData._action_string(action_type)])

		if action_type == CrewData.ActionType.SHOOT:
			await _end_pawn_peek(crew)
	else:
		await _apply_action_world_effects(crew, action_type, target_cell)
		if is_instance_valid(crew) and crew.current_state == CrewData.CrewState.ACTING:
			crew.resolve_action(action_type, target_cell if target_cell != null else crew.current_cell)

	if _match_ended or _check_boarding_wipe_victory():
		return false
	
	match_manager_ref.refresh_all_line_of_sight()
	
	primed_action = TurnManager._get_default_action_for_crew(crew)
	var activation_ended : bool = (
		crew.current_state == CrewData.CrewState.DEAD
		or crew.current_action_points <= 0
		or CrewData.ends_unit_activation(action_type)
	)
	var is_player_crew : bool = match_manager_ref.own_crew.has(crew)

	if is_instance_valid(phase_manager_ref) and phase_manager_ref.current_crew_state == PhaseManager.CrewState.INITIATIVE_ORDER:
		if activation_ended:
			advance_boarding_turn()
		elif is_player_crew:
			turn_state = TurnState.READY
			_refresh_selection_overlays()
		# If AI still has AP left, keep turn_state = ACTION and overlays cleared until AI finishes
	else:
		turn_state = TurnState.READY
		if activation_ended:
			if not _system_phase_completed_crew.has(crew):
				_system_phase_completed_crew.append(crew)
			auto_select_unrestrained_crew(crew)
		else:
			_refresh_selection_overlays()

	return true

func _execute_interruptible_move(crew : CrewData, move_path : Array[Vector2i]) -> void:
	if not is_instance_valid(crew) or move_path.size() < 2:
		return

	var pawn : Pawn = match_manager_ref.crew_pawn_lookup.get(crew, null)
	if is_instance_valid(pawn):
		pawn.moving = true

	for i : int in range(1, move_path.size()):
		if not is_instance_valid(crew) or crew.current_state == CrewData.CrewState.DEAD:
			break

		var step_coord : Vector2i = move_path[i]
		var step_cell : CellData = match_manager_ref.get_world_cell(step_coord)
		if step_cell == null or not step_cell.is_walkable() or step_cell.has_living_crew():
			break

		var prev_coord : Vector2i = crew.current_cell.world_coords if crew.current_cell != null else move_path[i - 1]
		var step_delta : Vector2i = step_coord - prev_coord
		var face_dir : Vector2i = Vector2i(signi(step_delta.x), 0) if absi(step_delta.x) >= absi(step_delta.y) else Vector2i(0, signi(step_delta.y))

		_move_crew_to_cell(crew, step_cell)

		if is_instance_valid(pawn):
			if face_dir != Vector2i.ZERO:
				pawn.set_dir(face_dir)
			var dest_global : Vector2 = match_manager_ref.world_to_local_pos(step_coord)
			match_manager_ref.focus_camera_on_world_pos(dest_global, Vector2.INF, MOVE_STEP_DURATION)
			var walk_tween : Tween = create_tween()
			walk_tween.tween_property(pawn, "global_position", dest_global, MOVE_STEP_DURATION).set_trans(Tween.TRANS_LINEAR)
			await walk_tween.finished
		else:
			await get_tree().create_timer(MOVE_STEP_DURATION).timeout

		# Check overwatch triggers tile-by-tile along the movement path
		var interrupted : bool = await _trigger_overwatch_chain(crew, step_cell)
		if interrupted or crew.current_state != CrewData.CrewState.ACTING:
			break

	if is_instance_valid(pawn):
		pawn.moving = false


func _begin_pawn_peek(shooter : CrewData, target_cell : CellData) -> void:
	var shooter_pawn : Pawn = match_manager_ref.crew_pawn_lookup.get(shooter, null)
	if not is_instance_valid(shooter_pawn) or shooter.current_cell == null or target_cell == null:
		return

	var peek_coord : Vector2i = match_manager_ref.get_peek_world_coord(
		shooter.current_cell.world_coords,
		target_cell.world_coords
	)
	var delta : Vector2i = target_cell.world_coords - peek_coord
	var face_dir : Vector2i = Vector2i(signi(delta.x), 0) if absi(delta.x) >= absi(delta.y) else Vector2i(0, signi(delta.y))

	var peek_offset : Vector2 = Vector2.ZERO
	if peek_coord != shooter.current_cell.world_coords:
		var peek_delta : Vector2 = Vector2(peek_coord - shooter.current_cell.world_coords)
		peek_offset = peek_delta * float(MatchManager.TILE_SIZE) * 0.65

	await shooter_pawn.peek_out(peek_offset, face_dir)


func _end_pawn_peek(shooter : CrewData) -> void:
	var shooter_pawn : Pawn = match_manager_ref.crew_pawn_lookup.get(shooter, null)
	if is_instance_valid(shooter_pawn):
		await shooter_pawn.peek_back()

func _trigger_overwatch_chain(subject : CrewData, trigger_cell : CellData) -> bool:
	if not is_instance_valid(subject) or subject.current_state == CrewData.CrewState.DEAD or trigger_cell == null:
		return false

	var watchers : Array[CrewData] = _get_sorted_overwatchers_for_cell(subject, trigger_cell)
	if watchers.is_empty():
		return false

	var subject_hit : bool = false

	for watcher : CrewData in watchers:
		if not is_instance_valid(watcher) or watcher.current_state != CrewData.CrewState.OVERWATCH:
			continue
		if subject.current_state == CrewData.CrewState.DEAD:
			break

		# Commit watcher to ACTING + SHOOT so CrewData.is_peeking_from_cover() is true
		watcher.current_state = CrewData.CrewState.ACTING
		watcher.current_action = CrewData.ActionType.SHOOT
		watcher.overwatch_order_id = -1

		var watcher_pawn : Pawn = match_manager_ref.crew_pawn_lookup.get(watcher, null)
		if is_instance_valid(watcher_pawn):
			match_manager_ref.focus_camera_on_world_pos(watcher_pawn.global_position, Vector2.INF, SHOT_CAM_PAN_SEC)

		SignalBus.add_to_log.emit("%s triggers overwatch on %s!" % [watcher.crew_name, subject.crew_name])

		await _begin_pawn_peek(watcher, trigger_cell)
		await get_tree().create_timer(OVERWATCH_PEEK_HOLD_DELAY).timeout

		var watcher_interrupted : bool = await _trigger_overwatch_chain(watcher, watcher.current_cell)
		if watcher_interrupted or watcher.current_state != CrewData.CrewState.ACTING:
			if watcher.current_state != CrewData.CrewState.DEAD:
				watcher.current_state = CrewData.CrewState.IDLE
				watcher.current_action = CrewData.ActionType.PASS
				SignalBus.add_to_log.emit("%s was hit and their overwatch shot was interrupted!" % watcher.crew_name)
			await _end_pawn_peek(watcher)
			continue

		# Watcher was just framed during peek; skip redundant shooter pan and pan straight to target -> beat -> fire -> beat
		var did_hit : bool = await _resolve_ranged_shot(watcher, subject, true, true)
		if did_hit:
			subject_hit = true

		if watcher.current_state == CrewData.CrewState.ACTING:
			watcher.current_state = CrewData.CrewState.IDLE
			watcher.current_action = CrewData.ActionType.PASS
		await _end_pawn_peek(watcher)

	return subject_hit


func _get_sorted_overwatchers_for_cell(subject : CrewData, trigger_cell : CellData) -> Array[CrewData]:
	var subject_is_own : bool = match_manager_ref.own_crew.has(subject)
	var candidates : Array[CrewData] = match_manager_ref.other_crew if subject_is_own else match_manager_ref.own_crew
	var valid_watchers : Array[CrewData] = []
	var subject_peeking : bool = subject.is_peeking_from_cover()

	for unit : CrewData in candidates:
		if not is_instance_valid(unit) or unit.current_state != CrewData.CrewState.OVERWATCH:
			continue
		if unit.current_ammo <= 0 or unit.current_cell == null:
			continue
		if match_manager_ref.has_line_of_sight(unit.current_cell.world_coords, trigger_cell.world_coords, subject_peeking):
			valid_watchers.append(unit)

	valid_watchers.sort_custom(func(a : CrewData, b : CrewData) -> bool:
		return a.overwatch_order_id < b.overwatch_order_id
	)
	return valid_watchers

func _apply_action_world_effects(crew : CrewData, action_type : CrewData.ActionType, target_cell : CellData) -> void:
	if target_cell == null:
		return
	match action_type:
		CrewData.ActionType.SHOOT:
			if is_instance_valid(target_cell.crew_member):
				var is_player_shooter : bool = match_manager_ref.own_crew.has(crew)
				# Player is already looking at the target; only pan to shooter first on AI shots
				await _resolve_ranged_shot(crew, target_cell.crew_member, false, is_player_shooter)
		CrewData.ActionType.REPAIR:
			var target_ship : ShipData = match_manager_ref.own_ship if match_manager_ref.own_crew.has(crew) else match_manager_ref.other_ship
			execute_system_repair(crew, target_ship, target_cell)
		CrewData.ActionType.INTERACT:
			execute_objective_interaction(crew, target_cell)

func _calculate_shot_hit_chance(
	shooter : CrewData,
	target : CrewData,
	origin_coord : Vector2i,
	shot_index : int,
	is_overwatch : bool,
	out_details : Dictionary = {},
	target_coord_override : Vector2i = Vector2i(-9999, -9999),
	assumed_target_action : CrewData.ActionType = CrewData.ActionType.PASS
) -> float:
	var item_props : Dictionary = GameData.ITEM_DATA.get(shooter.current_item, {})

	var acc_mod : float = float(item_props.get(GameData.ItemAttribute.ACCURACY_MOD, 0.5))
	var range_acc_factor : float = clampf(0.35 + (acc_mod * 1.15), 0.45, 1.45)

	var base_pen : float = float(item_props.get(GameData.ItemAttribute.BASE_PENETRATION, 0.0))
	var pen_mitigation : float = clampf(base_pen / 100.0, 0.0, 0.85)
	var marksmanship : float = float(shooter.stats.get(GameData.StatType.MARKSMANSHIP, 0.0))

	var target_coord : Vector2i = target.current_cell.world_coords if target_coord_override.x == -9999 else target_coord_override

	# 1. Point-blank (<= 1.5 tiles) starts at 100%; beyond 1.5 tiles, falloff trends to 0%
	var raw_dist : float = Vector2(origin_coord).distance_to(Vector2(target_coord))
	var effective_dist : float = maxf(0.0, raw_dist - 1.5)

	var base_falloff_per_tile : float = 0.055 / range_acc_factor
	var skill_scale : float = clampf(1.0 - (marksmanship / 200.0), 0.45, 1.0)
	var actual_falloff_per_tile : float = maxf(0.015, base_falloff_per_tile * skill_scale)

	var raw_dropoff : float = effective_dist * base_falloff_per_tile
	var actual_dropoff : float = effective_dist * actual_falloff_per_tile
	var skill_recovery : float = raw_dropoff - actual_dropoff

	var hit_chance : float = 1.0 - actual_dropoff

	# 2. Directional cover scaled by target state/action (1.0 stationary, 0.5 peeking, 0.0 moving)
	var raw_cover_pen : float = _get_target_cover_penalty(origin_coord, target_coord)
	var cover_mult : float = target.get_cover_multiplier(assumed_target_action)
	var active_cover_pen : float = raw_cover_pen * cover_mult
	var pen_bonus : float = active_cover_pen * pen_mitigation
	hit_chance -= (active_cover_pen - pen_bonus)

	# 3. Situational & stance modifiers
	var recoil_pen : float = float(shot_index) * BURST_SUBSEQUENT_SHOT_PENALTY
	var ow_pen : float = 0.08 if is_overwatch else 0.0
	var hunker_pen : float = 0.20 if target.current_state == CrewData.CrewState.HUNKERED_DOWN else 0.0
	hit_chance -= (recoil_pen + ow_pen + hunker_pen)

	# 4. Exact additive breakdown for log_rolls & hover tooltip
	out_details["skill"] = "%+d%%" % roundi(skill_recovery * 100.0)
	out_details["dropoff"] = "%+d%% (%.0ft)" % [roundi(-raw_dropoff * 100.0), raw_dist]
	if raw_cover_pen > 0.0 and is_zero_approx(cover_mult):
		out_details["cover"] = "0% (moving)"
	elif raw_cover_pen > 0.0 and cover_mult < 1.0:
		out_details["cover"] = "%+d%% (exposed)" % roundi(-active_cover_pen * 100.0)
	else:
		out_details["cover"] = "%+d%%" % roundi(-active_cover_pen * 100.0)

	if pen_bonus > 0.0:
		out_details["penetration"] = "%+d%%" % roundi(pen_bonus * 100.0)
	if hunker_pen > 0.0:
		out_details["hunker"] = "%+d%%" % roundi(-hunker_pen * 100.0)
	if recoil_pen > 0.0:
		out_details["recoil"] = "%+d%%" % roundi(-recoil_pen * 100.0)
	if ow_pen > 0.0:
		out_details["ow"] = "%+d%%" % roundi(-ow_pen * 100.0)

	return clampf(hit_chance, 0.0, 1.0)

func _get_target_cover_penalty(shooter_coord : Vector2i, target_coord : Vector2i) -> float:
	if not is_instance_valid(match_manager_ref):
		return 0.0

	var delta : Vector2 = Vector2(shooter_coord - target_coord)
	if delta.length_squared() <= 2.25:
		return 0.0 # Point-blank flanks adjacent cover

	var best_penalty : float = 0.0
	for dir : Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		# Cover must be on the hemisphere facing the shooter
		if delta.dot(Vector2(dir)) <= 0.0:
			continue

		var cover_cell : CellData = match_manager_ref.get_world_cell(target_coord + dir)
		if cover_cell == null:
			continue

		var cell_pen : float = 0.0
		if cover_cell.structure_type in [CellData.StructureType.HIGH_COVER, CellData.StructureType.WALL]:
			cell_pen = 0.40
		elif cover_cell.structure_type == CellData.StructureType.LOW_COVER:
			cell_pen = 0.20

		if cell_pen <= best_penalty:
			continue

		# Verify the shot line actually passes across this adjacent cover edge (not flanked from the side)
		if _segment_intersects_adjacent_cover(delta, dir):
			best_penalty = cell_pen

	return best_penalty

# Checks whether the ray from target (0,0) to shooter (delta) passes across the adjacent cover tile at `dir`
func _segment_intersects_adjacent_cover(delta : Vector2, dir : Vector2i) -> bool:
	var dir_f : Vector2 = Vector2(dir)
	var perp_f : Vector2 = Vector2(-dir_f.y, dir_f.x)

	var along : float = delta.dot(dir_f)
	if along <= 0.5:
		return false

	# Lateral offset of the shot ray at the cover plane (distance 0.5 to 1.5 from target center)
	var t_near : float = 0.5 / along
	var t_far : float = minf(1.0, 1.5 / along)
	var lat_near : float = absf(delta.dot(perp_f)) * t_near
	var lat_far : float = absf(delta.dot(perp_f)) * t_far

	# 0.65 half-width catches diagonal shots clipping the corner of an adjacent cover tile while ignoring flanks
	return minf(lat_near, lat_far) <= 0.65

func _resolve_ranged_shot(
	shooter : CrewData,
	target : CrewData,
	is_overwatch : bool = false,
	skip_shooter_focus : bool = false
) -> bool:
	if not is_instance_valid(shooter) or not is_instance_valid(target) or shooter.current_cell == null or target.current_cell == null:
		return false

	var item_props : Dictionary = GameData.ITEM_DATA.get(shooter.current_item, {})
	var configured_burst : int = maxi(1, int(item_props.get(GameData.ItemAttribute.BURST_COUNT, 1)))
	var shots_to_fire : int = mini(configured_burst, shooter.current_ammo)
	if shots_to_fire <= 0:
		return false

	var base_damage : float = float(item_props.get(GameData.ItemAttribute.BASE_DAMAGE, 18.0))
	var origin_coord : Vector2i = match_manager_ref.get_peek_world_coord(
		shooter.current_cell.world_coords,
		target.current_cell.world_coords
	)

	var shooter_pawn : Pawn = match_manager_ref.crew_pawn_lookup.get(shooter, null)
	var target_pawn : Pawn = match_manager_ref.crew_pawn_lookup.get(target, null)
# 1. Focus camera on shooter -> beat (AI shots only; Overwatch frames watcher during peek)
	if not skip_shooter_focus and is_instance_valid(shooter_pawn):
		match_manager_ref.focus_camera_on_world_pos(shooter_pawn.global_position, Vector2.INF, SHOT_CAM_PAN_SEC)
		await get_tree().create_timer(SHOT_CAM_BEAT_SEC).timeout

	if not is_instance_valid(shooter) or shooter.current_state == CrewData.CrewState.DEAD:
		return false
	if not is_instance_valid(target) or target.current_state == CrewData.CrewState.DEAD:
		return false

	# 2. Focus camera on target -> beat (settle immediately if player is already aiming at target)
	if is_instance_valid(target_pawn):
		var is_player_direct_shot : bool = skip_shooter_focus and not is_overwatch
		match_manager_ref.focus_camera_on_world_pos(target_pawn.global_position, Vector2.INF, SHOT_CAM_PAN_SEC)
		await get_tree().create_timer(SHOT_CAM_PAN_SEC if is_player_direct_shot else SHOT_CAM_BEAT_SEC).timeout


	var any_hit : bool = false
	var hits_landed : int = 0
	var total_damage : float = 0.0
	var target_killed : bool = false
	var shot_rolls : Array[Dictionary] = []

	var shot_sfx : GameManager.SFXType = item_props.get(GameData.ItemAttribute.SFX_TYPE, GameManager.SFXType.PDC_SHORT)
	var burst_interval : float = 0.055 if configured_burst >= 3 else 0.09

	# 3. Fire burst
	for shot_idx : int in range(shots_to_fire):
		if target.current_state == CrewData.CrewState.DEAD or shooter.current_ammo <= 0:
			break

		shooter.current_ammo = maxi(0, shooter.current_ammo - 1)
		var ammo_cap : int = int(item_props.get(GameData.ItemAttribute.AMMO_CAPACITY, shooter.current_ammo))
		shooter.ammo_changed.emit(shooter.current_ammo, ammo_cap)

		SignalBus.request_sfx.emit(shot_sfx)
		if is_instance_valid(shooter_pawn):
			shooter_pawn._shoot_anim()
		var roll_details : Dictionary = {}
		var hit_chance : float = _calculate_shot_hit_chance(shooter, target, origin_coord, shot_idx, is_overwatch, roll_details)
		var shot_roll : float = randf()
		var did_hit : bool = shot_roll <= hit_chance

		if is_instance_valid(shooter_pawn) and is_instance_valid(target_pawn):
			match_manager_ref.spawn_shot_vfx(shooter_pawn.get_muzzle_global_pos(), target_pawn.global_position, did_hit)

		var round_dmg : float = 0.0
		if did_hit:
			any_hit = true
			hits_landed += 1
			round_dmg = base_damage + (shooter.stats[GameData.StatType.MARKSMANSHIP] * 0.12)
			total_damage += round_dmg
		var log_entry : Dictionary = {
			"shot": "%d/%d" % [shot_idx + 1, shots_to_fire],
			"roll": "%.2f <= %.2f" % [shot_roll, hit_chance],
		}
		log_entry.merge(roll_details)
		log_entry["dmg"] = "%.1f" % round_dmg if did_hit else "0"
		log_entry["result"] = "HIT" if did_hit else "MISS"
		shot_rolls.append(log_entry)

		if did_hit:
			var died : bool = target.apply_damage(round_dmg)
			if died:
				target_killed = true
				shooter.current_kills.append(target)
				var kill_xp : float = float(maxi(1, target.level)) * 100.0
				shooter.xp += kill_xp
				shooter.xp_earned_this_match += kill_xp
				SignalBus.add_to_log.emit("%s killed %s (+%.0f XP)!" % [shooter.crew_name, target.crew_name, kill_xp])
				record_crew_death(target)
				break

		if shot_idx < shots_to_fire - 1 and target.current_state != CrewData.CrewState.DEAD:
			await get_tree().create_timer(burst_interval).timeout

	# Consolidated combat log entry for the burst / single shot
	if not target_killed and target.current_state != CrewData.CrewState.DEAD:
		if hits_landed > 0:
			if shots_to_fire > 1:
				SignalBus.add_to_log.emit("%s hit %s (%d/%d shots) for %.0f total damage!" % [shooter.crew_name, target.crew_name, hits_landed, shots_to_fire, total_damage])
			else:
				SignalBus.add_to_log.emit("%s hit %s for %.0f damage!" % [shooter.crew_name, target.crew_name, total_damage])
		else:
			SignalBus.add_to_log.emit("%s missed %s." % [shooter.crew_name, target.crew_name])

	var shot_tag : String = "%s Overwatch" % shooter.crew_name if is_overwatch else "%s Shot" % shooter.crew_name
	for entry_data : Dictionary in shot_rolls:
		SignalBus.emit_roll_log(shot_tag, entry_data)

	# 4. Post-shot beat on the target before ending peek / snapping to next turn
	if is_inside_tree():
		await get_tree().create_timer(POST_SHOT_PAUSE_SEC).timeout

	return any_hit



func _move_crew_to_cell(crew : CrewData, target_cell : CellData) -> void:
	if not is_instance_valid(crew) or target_cell == null:
		return

	if crew.current_cell != null and crew.current_cell.crew_member == crew:
		crew.current_cell.crew_member = null

	crew.current_cell = target_cell
	target_cell.crew_member = crew
# ==============================================================================
# G-FORCE DISPLACEMENT (Unrestrained Crew Slide & Bulkhead Impact)
# ==============================================================================
func apply_g_force_displacement(ship : ShipData, roster : Array[CrewData], g_vec : Vector2i) -> void:
	if g_vec == Vector2i.ZERO or not is_instance_valid(ship) or not is_instance_valid(match_manager_ref):
		return

	var total_g : int = maxi(absi(g_vec.x), absi(g_vec.y))
	var step_dir : Vector2i = Vector2i(signi(g_vec.x), signi(g_vec.y))
	var any_slid : bool = false

	# Sort crew along the push direction so lead units clear tiles before trailing units slide into them
	var unbuckled : Array[CrewData] = []
	for crew : CrewData in roster:
		if not is_instance_valid(crew) or crew.current_state == CrewData.CrewState.DEAD:
			continue
		if crew.current_cell == null or _is_crew_restrained(crew):
			continue
		unbuckled.append(crew)

	if unbuckled.is_empty():
		return

	unbuckled.sort_custom(func(a : CrewData, b : CrewData) -> bool:
		var dot_a : int = a.current_cell.world_coords.x * step_dir.x + a.current_cell.world_coords.y * step_dir.y
		var dot_b : int = b.current_cell.world_coords.x * step_dir.x + b.current_cell.world_coords.y * step_dir.y
		return dot_a > dot_b
	)

	for crew : CrewData in unbuckled:
		if not is_instance_valid(crew) or crew.current_state == CrewData.CrewState.DEAD or crew.current_cell == null:
			continue

		# Interrupt active station work or repairs when thrown across the deck
		if crew.current_state == CrewData.CrewState.REPAIRING:
			crew.current_state = CrewData.CrewState.IDLE

		var remaining_steps : int = total_g
		var tiles_slid : int = 0
		var slammed_into_obstacle : bool = false

		while remaining_steps > 0:
			var next_coord : Vector2i = crew.current_cell.world_coords + step_dir
			var next_cell : CellData = match_manager_ref.get_world_cell(next_coord)

			if next_cell == null or not next_cell.is_walkable() or next_cell.crew_member != null:
				slammed_into_obstacle = true
				break

			crew.current_cell.crew_member = null
			next_cell.crew_member = crew
			crew.current_cell = next_cell
			tiles_slid += 1

			var pawn : Pawn = match_manager_ref.crew_pawn_lookup.get(crew, null)
			if is_instance_valid(pawn):
				var tween : Tween = create_tween()
				tween.tween_property(pawn, "position", match_manager_ref.world_to_local_pos(next_coord), G_STEP_DELAY)
				await tween.finished

			remaining_steps -= 1

		if slammed_into_obstacle:
			var impact_dmg : float = roundf((float(total_g) * G_IMPACT_BASE_DMG) + (float(remaining_steps) * 3.5))
			var died : bool = crew.apply_damage(impact_dmg)
			SignalBus.add_to_log.emit("%s slammed into a bulkhead at %dG for %.0f damage!" % [
				crew.crew_name,
				total_g,
				impact_dmg,
			])
			SignalBus.emit_roll_log("G-Impact", {
				"crew": crew.crew_name,
				"g": total_g,
				"slid": tiles_slid,
				"rem_steps": remaining_steps,
				"dmg": "%.0f" % impact_dmg,
			})
			if died:
				SignalBus.add_to_log.emit("%s was killed by G-force trauma!" % crew.crew_name)
				record_crew_death(crew)
		elif tiles_slid > 0:
			SignalBus.add_to_log.emit("%s was thrown %d tile%s by %dG forces!" % [
				crew.crew_name,
				tiles_slid,
				"" if tiles_slid == 1 else "s",
				total_g,
			])
			SignalBus.emit_roll_log("G-Slide", {
				"crew": crew.crew_name,
				"g": total_g,
				"slid": tiles_slid,
			})

func _is_crew_restrained(crew : CrewData) -> bool:
	if not is_instance_valid(crew):
		return false
	return CrewData.is_restrained_state(crew.current_state)


# ==============================================================================
# BOARDING PHASE (Initiative Order Queue)
# ==============================================================================

func begin_boarding_combat(own_crew : Array[CrewData], other_crew : Array[CrewData]) -> void:
	boarding_round = 1
	acted_this_round.clear()
	_rebuild_initiative_queue(own_crew, other_crew)
	advance_boarding_turn()

func _rebuild_initiative_queue(own_crew : Array[CrewData], other_crew : Array[CrewData]) -> void:
	initiative_queue.clear()
	for crew_data : CrewData in own_crew + other_crew:
		if is_instance_valid(crew_data) and crew_data.current_state != CrewData.CrewState.DEAD:
			if _is_crew_restrained(crew_data):
				crew_data.current_state = CrewData.CrewState.IDLE # Unstrap everyone for close combat
			initiative_queue.append(crew_data)

	initiative_queue.sort_custom(func(a : CrewData, b : CrewData) -> bool:
		if is_equal_approx(a.stats[GameData.StatType.AGILITY], b.stats[GameData.StatType.AGILITY]):
			return a.id < b.id
		return a.stats[GameData.StatType.AGILITY] > b.stats[GameData.StatType.AGILITY]
	)
	#current_initiative_index = -1
	initiative_order_updated.emit()

func advance_boarding_turn() -> void:
	if _check_boarding_wipe_victory() or initiative_queue.is_empty():
		return

	turn_state = TurnState.RESOLUTION
	if is_instance_valid(selected_crew) and not acted_this_round.has(selected_crew):
		acted_this_round.append(selected_crew)
	var next_unit : CrewData = _find_next_unacted_unit()

	if next_unit == null:
		acted_this_round.clear()
		boarding_round += 1
		_on_boarding_round_completed()
		if _match_ended or match_manager_ref.current_match_state == MatchManager.MatchState.SUMMARY:
			return
		await get_tree().create_timer(ROUND_BANNER_DELAY).timeout
		_rebuild_initiative_queue(match_manager_ref.own_crew, match_manager_ref.other_crew)
		next_unit = _find_next_unacted_unit()

	if next_unit == null:
		return

	selected_crew = next_unit
	primed_action = TurnManager._get_default_action_for_crew(selected_crew)
	next_unit.current_action_points = CrewData.MAX_ACTION_POINTS
	if next_unit.current_state in [CrewData.CrewState.OVERWATCH, CrewData.CrewState.HUNKERED_DOWN]:
		next_unit.current_state = CrewData.CrewState.IDLE
		next_unit.overwatch_order_id = -1

	turn_state = TurnState.READY
	initiative_order_updated.emit()

	# Frame the newly active unit before handing control to player or AI
	var next_pawn : Pawn = match_manager_ref.crew_pawn_lookup.get(next_unit, null)
	if is_instance_valid(next_pawn):
		match_manager_ref.focus_camera_on_world_pos(next_pawn.global_position, Vector2.INF, TURN_TRANSITION_DELAY * 0.65)
	await get_tree().create_timer(TURN_TRANSITION_DELAY).timeout

	if not is_instance_valid(next_unit) or next_unit.current_state == CrewData.CrewState.DEAD:
		return

	if match_manager_ref.own_crew.has(next_unit):
		_refresh_selection_overlays()
		SignalBus.select_crew.emit(next_unit)
	elif match_manager_ref.other_crew.has(next_unit):
		match_manager_ref.grid_overlay.clear_overlays()
		await _execute_ai_boarding_turn(next_unit)

func _find_next_unacted_unit() -> CrewData:
	for unit : CrewData in initiative_queue:
		if not is_instance_valid(unit) or unit.current_state == CrewData.CrewState.DEAD:
			continue
		if not acted_this_round.has(unit):
			return unit
	return null

func get_global_turn_number(crew : CrewData) -> int:
	var rank : int = 0
	for unit : CrewData in initiative_queue:
		if not is_instance_valid(unit) or unit.current_state == CrewData.CrewState.DEAD:
			continue
		rank += 1
		if unit == crew:
			return rank
	return -1

func has_unit_acted_this_round(crew : CrewData) -> bool:
	return acted_this_round.has(crew)


# ==============================================================================
# SYSTEM REPAIRS & OBJECTIVE INTERACTION
# ==============================================================================

# Repairs the system station the crew member is standing on (or orthogonally adjacent to)
func execute_system_repair(crew : CrewData, ship : ShipData, target_cell : CellData) -> bool:
	if ship == null or not ShipData.CELL_TO_SYSTEM_TYPE.has(target_cell.cell_type):
		return false
	var delta : Vector2i = (target_cell.world_coords - crew.current_cell.world_coords).abs()
	if (delta.x + delta.y) > 1:
		return false

	var sys_type : ShipData.SystemType = ShipData.CELL_TO_SYSTEM_TYPE[target_cell.cell_type]
	if ship.system_hp[sys_type] >= ShipData.MAX_SYSTEM_HP:
		return false

	var sys_stat_map : Dictionary[ShipData.SystemType, GameData.StatType] = {
		ShipData.SystemType.GENERATOR: GameData.StatType.GENERATORS,
		ShipData.SystemType.SENSORS: GameData.StatType.SENSORS,
		ShipData.SystemType.HELM: GameData.StatType.HELMESMANSHIP,
		ShipData.SystemType.WEAPONS: GameData.StatType.SHIP_WEAPONS,
	}

	var mech_skill : float = crew.stats[GameData.StatType.MECHANICAL]
	var sys_skill : float = crew.stats[sys_stat_map[sys_type]]
	var repair_amount : float = 12.0 + (mech_skill * 0.35) + (sys_skill * 0.35)

	var restored : float = ship.repair_system(sys_type, repair_amount)
	SignalBus.add_to_log.emit("%s repaired %s (+%.1f HP)." % [crew.crew_name, ShipData.SystemType.keys()[sys_type], restored])
	SignalBus.emit_roll_log("Manual Repair", {
		"crew": crew.crew_name,
		"mech": mech_skill,
		"sys_skill": sys_skill,
		"restored": "+%.1f HP" % restored,
	})
	return true


# Boarding Phase: Attacker interacts with the disabled ship's OBJECTIVE cell to win
func execute_objective_interaction(crew : CrewData, target_cell : CellData) -> bool:
	if target_cell == null or target_cell.cell_type != CellData.CellType.OBJECTIVE:
		return false
	var delta : Vector2i = (target_cell.world_coords - crew.current_cell.world_coords).abs()
	if (delta.x + delta.y) > 1:
		return false

	var is_player_crew : bool = match_manager_ref.own_crew.has(crew)

	# Only the non-disabled (attacking) team wins by interacting with the OPPOSING ship's objective
	if is_player_crew:
		if phase_manager_ref.disabled_ship != match_manager_ref.other_ship:
			return false
		if match_manager_ref.other_ship == null or not match_manager_ref.other_ship.cells.has(target_cell):
			return false
		SignalBus.add_to_log.emit("%s secured the enemy objective! Victory!" % crew.crew_name)
		SignalBus.match_over.emit()
		return true
	else:
		if phase_manager_ref.disabled_ship != match_manager_ref.own_ship:
			return false
		if match_manager_ref.own_ship == null or not match_manager_ref.own_ship.cells.has(target_cell):
			return false
		SignalBus.add_to_log.emit("Enemy breached and captured our objective! Defeat!")
		SignalBus.match_over.emit()
		return true

# Call this each time the initiative queue completes a full round during Boarding
func _on_boarding_round_completed() -> void:
	phase_manager_ref.boarding_turns_remaining -= 1
	objective_defended = false
	if phase_manager_ref.boarding_turns_remaining <= 0:
		SignalBus.add_to_log.emit("Reinforcements arrived! Boarding action ended in a Draw.")
		SignalBus.match_over.emit()
	else:
		SignalBus.add_to_log.emit("Backup arrives in %d turns." % phase_manager_ref.boarding_turns_remaining)


# Add / replace inside TurnManager.gd

# ==============================================================================
# SYSTEM PHASE AI (Repair Damaged Systems & Replace Dead Operators)
# ==============================================================================

func execute_ai_system_phase_crew() -> void:
	if not is_instance_valid(match_manager_ref) or match_manager_ref.other_ship == null:
		return

	var ai_ship : ShipData = match_manager_ref.other_ship
	var ai_crew : Array[CrewData] = match_manager_ref.other_crew

	# Refresh AP for enemy crew each beat
	for crew : CrewData in ai_crew:
		if is_instance_valid(crew) and crew.current_state != CrewData.CrewState.DEAD:
			crew.current_action_points = CrewData.MAX_ACTION_POINTS

	# Collect station cells that are either damaged or unmanned
	var priority_stations : Array[CellData] = []
	for sys : ShipData.SystemType in ShipData.SYSTEM_TO_CELL_TYPE:
		var station_type : CellData.CellType = ShipData.SYSTEM_TO_CELL_TYPE[sys]
		var station_cell : CellData = _find_station_cell(ai_ship, station_type)
		if station_cell == null:
			continue
		var is_damaged : bool = ai_ship.system_hp[sys] < ShipData.MAX_SYSTEM_HP
		var is_unmanned : bool = not is_instance_valid(station_cell.crew_member) or station_cell.crew_member.current_state == CrewData.CrewState.DEAD
		if is_damaged or is_unmanned:
			priority_stations.append(station_cell)

	if priority_stations.is_empty():
		return

	# Free crew = living AI crew not currently operating an intact bridge station
	var assigned_crew : Array[CrewData] = []
	for station_cell : CellData in priority_stations:
		var sys : ShipData.SystemType = ShipData.CELL_TO_SYSTEM_TYPE[station_cell.cell_type]
		var needs_repair : bool = ai_ship.system_hp[sys] < ShipData.MAX_SYSTEM_HP

		var candidate : CrewData = _find_nearest_free_ai_crew(ai_crew, station_cell, assigned_crew)
		if candidate == null:
			continue
		assigned_crew.append(candidate)

		# 1. If strapped into an aux seat (or another console), unstrap first (1 AP)
		if CrewData.is_restrained_state(candidate.current_state) and candidate.current_cell != station_cell:
			if candidate.can_execute_action(CrewData.ActionType.UNSTRAP, candidate.current_cell):
				await execute_crew_action(candidate, CrewData.ActionType.UNSTRAP, candidate.current_cell)

		# 2. If not yet on/adjacent to the target station, walk toward it (1 AP)
		var delta : Vector2i = (station_cell.world_coords - candidate.current_cell.world_coords).abs()
		var dist : int = delta.x + delta.y
		var already_in_place : bool = (dist <= 1) if needs_repair else (dist == 0)

		if not already_in_place and candidate.current_action_points > 0:
			var full_path : Array[Vector2i] = match_manager_ref.find_path_towards_target(
				candidate.current_cell.world_coords,
				station_cell.world_coords,
				needs_repair # Repairers can stop adjacent; replacement operators walk onto the chair
			)
			if full_path.size() >= 2:
				var move_steps : int = clampi(int(candidate.stats[GameData.StatType.AGILITY] / 12.0) + 3, 2, 7)
				var max_idx : int = mini(move_steps, full_path.size() - 1)
				var sub_path : Array[Vector2i] = full_path.slice(0, max_idx + 1)
				var dest_cell : CellData = match_manager_ref.get_world_cell(sub_path[sub_path.size() - 1])
				if dest_cell != null and candidate.can_execute_action(CrewData.ActionType.MOVE, dest_cell):
					await execute_crew_action(candidate, CrewData.ActionType.MOVE, dest_cell, sub_path)

		# 3. Execute REPAIR or MAN_SYSTEM if in range with AP remaining
		if candidate.current_action_points > 0:
			if needs_repair and candidate.can_execute_action(CrewData.ActionType.REPAIR, station_cell):
				await execute_crew_action(candidate, CrewData.ActionType.REPAIR, station_cell)
			elif not needs_repair and candidate.can_execute_action(CrewData.ActionType.MAN_SYSTEM, station_cell):
				await execute_crew_action(candidate, CrewData.ActionType.MAN_SYSTEM, station_cell)


func _find_station_cell(ship : ShipData, cell_type : CellData.CellType) -> CellData:
	for cell : CellData in ship.cells:
		if cell.cell_type == cell_type:
			return cell
	return null


func _find_nearest_free_ai_crew(ai_crew : Array[CrewData], target_cell : CellData, already_assigned : Array[CrewData]) -> CrewData:
	var best_crew : CrewData = null
	var best_dist : int = 999999

	for crew : CrewData in ai_crew:
		if not is_instance_valid(crew) or crew.current_state == CrewData.CrewState.DEAD or crew.current_cell == null:
			continue
		if already_assigned.has(crew):
			continue
		# Do not pull an operator off a healthy bridge station unless it is the target station itself
		if crew.current_state in [CrewData.CrewState.GENERATOR, CrewData.CrewState.SENSORS, CrewData.CrewState.HELM, CrewData.CrewState.SHIP_WEAPONS]:
			if crew.current_cell != target_cell:
				continue

		var delta : Vector2i = (target_cell.world_coords - crew.current_cell.world_coords).abs()
		var dist : int = delta.x + delta.y
		if dist < best_dist:
			best_dist = dist
			best_crew = crew

	return best_crew


# ==============================================================================
# BOARDING PHASE AI (Rush Objective, Shoot Visible Targets, or Overwatch)
# ==============================================================================
func _execute_ai_boarding_turn(unit : CrewData) -> void:
	if not is_instance_valid(unit) or unit.current_state == CrewData.CrewState.DEAD:
		advance_boarding_turn()
		return

	# Pause briefly after camera focus so the player sees which enemy is about to act
	await get_tree().create_timer(AI_PRE_ACTION_DELAY).timeout
	if not is_instance_valid(unit) or unit.current_state == CrewData.CrewState.DEAD:
		advance_boarding_turn()
		return

	var obj_cell : CellData = _get_boarding_target_objective_cell()
	var is_attacking : bool = (
		is_instance_valid(phase_manager_ref)
		and is_instance_valid(match_manager_ref)
		and phase_manager_ref.disabled_ship == match_manager_ref.own_ship
	)

	# 0. Unbuckle first if the AI unit is seated at a ship station (1 AP)
	if CrewData.is_restrained_state(unit.current_state) and unit.can_execute_action(CrewData.ActionType.UNSTRAP, unit.current_cell):
		await execute_crew_action(unit, CrewData.ActionType.UNSTRAP, unit.current_cell)
		if not is_instance_valid(unit) or unit.current_state == CrewData.CrewState.DEAD or unit.current_action_points <= 0:
			return

	# 1. Reload if empty (1 AP)
	if unit.current_ammo <= 0 and unit.can_execute_action(CrewData.ActionType.RELOAD, unit.current_cell):
		await execute_crew_action(unit, CrewData.ActionType.RELOAD, unit.current_cell)
		if not is_instance_valid(unit) or unit.current_state == CrewData.CrewState.DEAD or unit.current_action_points <= 0:
			return

	# 2. If attacking and already in range of the player's objective, capture it immediately (Ends Turn)
	if is_attacking and obj_cell != null and unit.can_execute_action(CrewData.ActionType.INTERACT, obj_cell):
		await execute_crew_action(unit, CrewData.ActionType.INTERACT, obj_cell)
		return

	# 3. Defenders shoot immediately if an enemy is in LOS; attackers move first to close distance
	var shot_target : CrewData = _pick_best_los_target(unit)
	if not is_attacking and shot_target != null and unit.can_execute_action(CrewData.ActionType.SHOOT, shot_target.current_cell):
		await execute_crew_action(unit, CrewData.ActionType.SHOOT, shot_target.current_cell)
		return

	if not is_attacking and objective_defended:
		obj_cell = _pick_spread_cover_cell_on_enemy_ship(unit)
	else:
		objective_defended = true

	# 4. Move toward the disabled ship's objective—or spread cover when defending (1 AP)
	if obj_cell != null and unit.current_action_points > 0:
		var move_steps : int = get_crew_move_steps(unit)#clampi(int(unit.stats[GameData.StatType.AGILITY] / 12.0) + 3, 2, 7)
		var sub_path : Array[Vector2i] = _find_best_ai_move_path(unit, obj_cell, move_steps)
		if sub_path.size() >= 2:
			var dest_cell : CellData = match_manager_ref.get_world_cell(sub_path[sub_path.size() - 1])
			if dest_cell != null and unit.can_execute_action(CrewData.ActionType.MOVE, dest_cell):
				await execute_crew_action(unit, CrewData.ActionType.MOVE, dest_cell, sub_path)
				if is_instance_valid(unit) and unit.current_state != CrewData.CrewState.DEAD and unit.current_action_points > 0:
					await get_tree().create_timer(AI_POST_MOVE_DELAY).timeout

	if not is_instance_valid(unit) or unit.current_state == CrewData.CrewState.DEAD or unit.current_action_points <= 0:
		return

	# 5. Re-evaluate after moving: Interact -> Shoot -> Overwatch -> Pass (all end turn)
	match_manager_ref.refresh_all_line_of_sight()

	if is_attacking and obj_cell != null and unit.can_execute_action(CrewData.ActionType.INTERACT, obj_cell):
		await execute_crew_action(unit, CrewData.ActionType.INTERACT, obj_cell)
		return

	shot_target = _pick_best_los_target(unit)
	if shot_target != null and unit.can_execute_action(CrewData.ActionType.SHOOT, shot_target.current_cell):
		await execute_crew_action(unit, CrewData.ActionType.SHOOT, shot_target.current_cell)
		return

	if unit.current_ammo > 0 and unit.can_execute_action(CrewData.ActionType.SET_OVERWATCH, unit.current_cell):
		await execute_crew_action(unit, CrewData.ActionType.SET_OVERWATCH, unit.current_cell)
	else:
		await execute_crew_action(unit, CrewData.ActionType.PASS, unit.current_cell)

func _get_boarding_target_objective_cell() -> CellData:
	# If player ship is disabled, enemy rushes player's objective; otherwise enemy converges on its own objective to defend
	var target_ship : ShipData = match_manager_ref.own_ship if phase_manager_ref.disabled_ship == match_manager_ref.own_ship else match_manager_ref.other_ship
	if target_ship == null:
		if OS.is_debug_build():
			printerr("No target ship for objective")
		return null
	for cell : CellData in target_ship.cells:
		if cell.cell_type == CellData.CellType.OBJECTIVE:
			return cell
	if OS.is_debug_build():
			printerr("No objective cell")
	return null


func _pick_best_los_target(shooter : CrewData) -> CrewData:
	var best_target : CrewData = null
	var lowest_hp : float = 999999.0
	for enemy : CrewData in shooter.line_of_sight_targets:
		if not is_instance_valid(enemy) or enemy.current_state == CrewData.CrewState.DEAD or enemy.current_cell == null:
			continue
		if enemy.current_health < lowest_hp:
			lowest_hp = enemy.current_health
			best_target = enemy
	return best_target


## helper
func _sync_crew_action_bar() -> void:
	if not is_instance_valid(selected_crew) or not match_manager_ref.own_crew.has(selected_crew):
		SignalBus.request_free_overlay.emit(UIManager.OverlayType.BOARDING_ACTION)
		#if OS.is_debug_build():
		#	printerr("No crew selected for action bar sync")
		return

	await get_tree().create_timer(0.1).timeout
	SignalBus.request_overlay.emit(UIManager.OverlayType.BOARDING_ACTION, {
		"crew_data": selected_crew,
		"own_ship": match_manager_ref.own_ship,
		"primed_action": primed_action,
		"system_state": phase_manager_ref.current_system_state,
		"adjacent_cells": get_orthogonal_neighbor_cells(selected_crew),
	})

func _get_ship_for_crew(crew : CrewData) -> ShipData:
	if not is_instance_valid(match_manager_ref):
		return null
	return match_manager_ref.own_ship if match_manager_ref.own_crew.has(crew) else match_manager_ref.other_ship

func get_orthogonal_neighbor_cells(crew : CrewData) -> Array[CellData]:
	var neighbors : Array[CellData] = []
	if not is_instance_valid(crew) or crew.current_cell == null or not is_instance_valid(match_manager_ref):
		return neighbors
	var origin : Vector2i = crew.current_cell.world_coords
	return match_manager_ref.get_adjacent_cells(origin)


func _get_occupied_world_coords(ignore_unit : CrewData = null) -> Dictionary[Vector2i, bool]:
	var occupied : Dictionary[Vector2i, bool] = {}
	if not is_instance_valid(match_manager_ref):
		return occupied

	for roster : Array[CrewData] in [match_manager_ref.own_crew, match_manager_ref.other_crew]:
		for c : CrewData in roster:
			if is_instance_valid(c) and c != ignore_unit and c.current_state != CrewData.CrewState.DEAD and c.current_cell != null:
				occupied[c.current_cell.world_coords] = true
	return occupied



func _normalize_path_order(full_path : Array[Vector2i], start_coord : Vector2i) -> Array[Vector2i]:
	if full_path.size() < 2:
		return full_path
	# Guard in case find_path_towards_target() returned [target ... start]
	if full_path[0] != start_coord and full_path[full_path.size() - 1] == start_coord:
		var reversed_path : Array[Vector2i] = full_path.duplicate()
		reversed_path.reverse()
		return reversed_path
	return full_path


func _slice_valid_move_subpath(unit : CrewData, raw_path : Array[Vector2i], max_steps : int, occupied : Dictionary[Vector2i, bool]) -> Array[Vector2i]:
	if unit.current_cell == null or raw_path.size() < 2:
		return []

	var start_coord : Vector2i = unit.current_cell.world_coords
	var full_path : Array[Vector2i] = _normalize_path_order(raw_path, start_coord)
	var idx : int = mini(max_steps, full_path.size() - 1)

	while idx >= 1:
		var coord : Vector2i = full_path[idx]
		if not occupied.has(coord):
			var cell : CellData = match_manager_ref.get_world_cell(coord)
			if cell != null and unit.can_execute_action(CrewData.ActionType.MOVE, cell):
				return full_path.slice(0, idx + 1)
		idx -= 1

	return []
func _is_cell_ai_walkable(cell : CellData) -> bool:
	return cell != null and cell.is_walkable() and cell.structure_type == CellData.StructureType.FLOOR


# Computes true walking distance (in floor steps through the airlock) from every walkable cell to the objective
func _compute_objective_step_distances(obj_cell : CellData) -> Dictionary[Vector2i, int]:
	var dist_map : Dictionary[Vector2i, int] = {}
	if obj_cell == null:
		return dist_map

	var queue : Array[Vector2i] = []
	var head : int = 0

	# Seed distance 0 at the objective (if walkable) and all walkable orthogonal INTERACT tiles
	if _is_cell_ai_walkable(obj_cell):
		dist_map[obj_cell.world_coords] = 0
		queue.append(obj_cell.world_coords)

	for dir : Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var adj_coord : Vector2i = obj_cell.world_coords + dir
		var adj_cell : CellData = match_manager_ref.get_world_cell(adj_coord)
		if _is_cell_ai_walkable(adj_cell) and not dist_map.has(adj_coord):
			dist_map[adj_coord] = 0
			queue.append(adj_coord)

	while head < queue.size():
		var curr : Vector2i = queue[head]
		head += 1
		var next_dist : int = dist_map[curr] + 1

		for dir : Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next_coord : Vector2i = curr + dir
			if dist_map.has(next_coord):
				continue
			var next_cell : CellData = match_manager_ref.get_world_cell(next_coord)
			if not _is_cell_ai_walkable(next_cell):
				continue

			dist_map[next_coord] = next_dist
			queue.append(next_coord)

	return dist_map


func _find_best_ai_move_path(unit : CrewData, obj_cell : CellData, max_steps : int) -> Array[Vector2i]:
	if unit.current_cell == null or obj_cell == null:
		return []

	var occupied : Dictionary[Vector2i, bool] = _get_occupied_world_coords(unit)
	var start_coord : Vector2i = unit.current_cell.world_coords
	var obj_coord : Vector2i = obj_cell.world_coords

	# 1. Try direct path to the objective first
	var direct_path : Array[Vector2i] = match_manager_ref.find_path_towards_target(start_coord, obj_coord, true)
	var direct_sub : Array[Vector2i] = _slice_valid_move_subpath(unit, direct_path, max_steps, occupied)
	if direct_sub.size() >= 2:
		return direct_sub

	# 2. Compute true walking-step distances through the airlock (ignoring crew, strictly excluding walls)
	var topo_dist : Dictionary[Vector2i, int] = _compute_objective_step_distances(obj_cell)
	if topo_dist.is_empty():
		return []

	# 3. Flood-fill currently reachable unoccupied floor tiles from the unit's position
	var parent_map : Dictionary[Vector2i, Vector2i] = { start_coord: start_coord }
	var queue : Array[Vector2i] = [start_coord]
	var head : int = 0

	var best_coord : Vector2i = start_coord
	var best_steps : int = topo_dist.get(start_coord, 999999)

	while head < queue.size():
		var curr : Vector2i = queue[head]
		head += 1

		for dir : Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next_coord : Vector2i = curr + dir
			if parent_map.has(next_coord) or occupied.has(next_coord):
				continue
			var next_cell : CellData = match_manager_ref.get_world_cell(next_coord)
			if not _is_cell_ai_walkable(next_cell):
				continue

			parent_map[next_coord] = curr
			queue.append(next_coord)

			var steps_to_obj : int = topo_dist.get(next_coord, 999999)
			if steps_to_obj < best_steps:
				best_steps = steps_to_obj
				best_coord = next_coord

	if best_coord == start_coord:
		return []

	# 4. Build path to best_coord (preferring MatchManager's pathfinder, falling back to BFS parent trace)
	var staging_path : Array[Vector2i] = match_manager_ref.find_path_towards_target(start_coord, best_coord, false)
	if staging_path.size() < 2:
		staging_path = []
		var trace : Vector2i = best_coord
		while trace != start_coord:
			staging_path.append(trace)
			trace = parent_map[trace]
		staging_path.append(start_coord)
		staging_path.reverse()

	return _slice_valid_move_subpath(unit, staging_path, max_steps, occupied)


func record_crew_death(victim : CrewData) -> void:
	if not is_instance_valid(victim):
		return
	if not fallen_crew_names.has(victim.crew_name):
		fallen_crew_names.append(victim.crew_name)

	if victim.current_item != GameData.ItemType.NO_ITEM and victim.current_item != GameData.ItemType.PISTOL:
		var item_name : String = GameData.convert_enum_to_string(GameData.EnumType.ItemType, victim.current_item)
		var salvage_roll : float = randf()
		var salvaged : bool = salvage_roll <= 0.25
		if salvaged:
			loot_pool.append(victim.current_item)
			SignalBus.add_to_log.emit("Salvaged %s from %s!" % [item_name, victim.crew_name])
		SignalBus.emit_roll_log("Salvage", {
			"victim": victim.crew_name,
			"item": item_name,
			"roll": "%.2f <= 0.25" % salvage_roll,
			"result": "SALVAGED" if salvaged else "NONE",
		})
	
	_check_boarding_wipe_victory()


func _check_boarding_wipe_victory() -> bool:
	if _match_ended or not is_instance_valid(match_manager_ref):
		return _match_ended

	var own_alive : bool = match_manager_ref.own_crew.any(func(c : CrewData) -> bool:
		return is_instance_valid(c) and c.current_state != CrewData.CrewState.DEAD
	)
	var enemy_alive : bool = match_manager_ref.other_crew.any(func(c : CrewData) -> bool:
		return is_instance_valid(c) and c.current_state != CrewData.CrewState.DEAD
	)

	if not own_alive or not enemy_alive:
		_match_ended = true
		turn_state = TurnState.RESOLUTION
		if is_instance_valid(match_manager_ref.grid_overlay):
			match_manager_ref.grid_overlay.clear_overlays()
		if not own_alive:
			SignalBus.add_to_log.emit("All friendly crew have been lost!")
		else:
			SignalBus.add_to_log.emit("All enemy crew eliminated!")
		SignalBus.match_over.emit()
		return true

	return false


func _pick_spread_cover_cell_on_enemy_ship(unit : CrewData) -> CellData:
	if not is_instance_valid(match_manager_ref) or match_manager_ref.other_ship == null:
		return unit.current_cell

	var best_coord : Vector2i = unit.current_cell.world_coords
	var best_score : float = -INF

	# Gather living player boarders so defenders prefer cover with sightlines toward threats
	var player_coords : Array[Vector2i] = []
	for p_crew : CrewData in match_manager_ref.own_crew:
		if is_instance_valid(p_crew) and p_crew.current_state != CrewData.CrewState.DEAD and p_crew.current_cell != null:
			player_coords.append(p_crew.current_cell.world_coords)

	for cell : CellData in match_manager_ref.other_ship.cells:
		if not cell.is_walkable():
			continue
		if cell.crew_member != null and cell.crew_member != unit:
			continue

		var coord : Vector2i = cell.world_coords
		var cover_bonus : float = 0.0
		#var has_los_to_boarder : bool = false

		for dir : Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var adj : CellData = match_manager_ref.get_world_cell(coord + dir)
			if adj == null:
				continue
			if adj.structure_type == CellData.StructureType.HIGH_COVER:
				cover_bonus = maxf(cover_bonus, 35.0)
			elif adj.structure_type == CellData.StructureType.LOW_COVER:
				cover_bonus = maxf(cover_bonus, 26.0)
			elif adj.structure_type == CellData.StructureType.WALL:
				cover_bonus = maxf(cover_bonus, 14.0)

		if cover_bonus <= 0.0:
			continue

		# Sightline & engagement range check against approaching boarders
		for p_coord : Vector2i in player_coords:
			if match_manager_ref.has_line_of_sight(coord, p_coord, true):
				#has_los_to_boarder = true
				var dist : int = absi(coord.x - p_coord.x) + absi(coord.y - p_coord.y)
				if dist >= 3 and dist <= 9:
					cover_bonus += 10.0

		# Anti-clustering penalty: push defenders to spread across different rooms/lanes
		var ally_penalty : float = 0.0
		for ally : CrewData in match_manager_ref.other_crew:
			if ally == unit or not is_instance_valid(ally) or ally.current_state == CrewData.CrewState.DEAD or ally.current_cell == null:
				continue
			var ally_dist : int = absi(coord.x - ally.current_cell.world_coords.x) + absi(coord.y - ally.current_cell.world_coords.y)
			if ally_dist < 4:
				ally_penalty += float(4 - ally_dist) * 22.0

		var move_cost : float = float(absi(coord.x - unit.current_cell.world_coords.x) + absi(coord.y - unit.current_cell.world_coords.y)) * 1.5
		var score : float = cover_bonus + (12.0) - ally_penalty - move_cost + randf_range(-4.0, 4.0) #if has_los_to_boarder else 0.0) 
		if score > best_score:
			best_score = score
			best_coord = coord

	return match_manager_ref.get_world_cell(best_coord)

func preview_overwatch_triggers(
	acting_crew : CrewData,
	action_type : CrewData.ActionType,
	planned_path : Array[Vector2i] = []
) -> Array[Dictionary]:
	var triggers : Array[Dictionary] = []
	if not is_instance_valid(acting_crew) or acting_crew.current_cell == null:
		return triggers
	if not CrewData._provokes_overwatch(action_type):
		return triggers

	var exposure_coords : Array[Vector2i] = []
	if action_type == CrewData.ActionType.MOVE:
		for i : int in range(1, planned_path.size()):
			exposure_coords.append(planned_path[i])
	else:
		exposure_coords.append(acting_crew.current_cell.world_coords)

	var subject_is_own : bool = match_manager_ref.own_crew.has(acting_crew)
	var enemies : Array[CrewData] = match_manager_ref.other_crew if subject_is_own else match_manager_ref.own_crew
	var is_peeking : bool = (action_type != CrewData.ActionType.MOVE)

	for watcher : CrewData in enemies:
		if not is_instance_valid(watcher) or watcher.current_state != CrewData.CrewState.OVERWATCH:
			continue
		if watcher.current_ammo <= 0 or watcher.current_cell == null:
			continue

		var watcher_coord : Vector2i = watcher.current_cell.world_coords
		for step_coord : Vector2i in exposure_coords:
			if not match_manager_ref.has_line_of_sight(watcher_coord, step_coord, is_peeking):
				continue

			var peek_origin : Vector2i = match_manager_ref.get_peek_world_coord(watcher_coord, step_coord)
			var ow_hit : float = _calculate_shot_hit_chance(
				watcher,
				acting_crew,
				peek_origin,
				0,
				true,
				{},
				step_coord,
				action_type # Evaluates with 0% cover for MOVE, 50% cover for SHOOT
			)
			triggers.append({
				"watcher": watcher,
				"watcher_coord": watcher_coord,
				"trigger_coord": step_coord,
				"hit_chance": ow_hit,
			})
			break

	return triggers

func evaluate_shot_breakdown(
	shooter : CrewData,
	target : CrewData,
	origin_coord : Vector2i,
	shot_index : int = 0,
	is_overwatch : bool = false,
	target_coord_override : Vector2i = Vector2i(-9999, -9999),
	assumed_target_action : CrewData.ActionType = CrewData.ActionType.PASS
) -> Dictionary:
	var details : Dictionary = {}
	var hit_chance : float = _calculate_shot_hit_chance(
		shooter,
		target,
		origin_coord,
		shot_index,
		is_overwatch,
		details,
		target_coord_override,
		assumed_target_action
	)
	var target_coord : Vector2i = target.current_cell.world_coords if target_coord_override.x == -9999 else target_coord_override
	var has_los : bool = match_manager_ref.has_line_of_sight(origin_coord, target_coord, true)

	details["hit_chance"] = hit_chance
	details["hit_pct"] = roundi(hit_chance * 100.0)
	details["has_los"] = has_los
	details["blocked"] = not has_los
	return details

static func get_crew_move_steps(crew : CrewData) -> int:
	if not is_instance_valid(crew):
		return 0
	return clampi(int(crew.stats[GameData.StatType.AGILITY] / 12.0) + 3, 2, 7)

#func _preview_overwatch_hit_at_tile(
#	watcher : CrewData,
#	target : CrewData,
#	watcher_coord : Vector2i,
#	tile_coord : Vector2i
#) -> float:
#	var ballistics : Dictionary = _get_weapon_ballistics(watcher.current_item)
#	var dist : float = Vector2(watcher_coord).distance_to(Vector2(tile_coord))
#	var base_acc : float = float(ballistics["base_acc"])
#	var marksmanship : float = float(watcher.stats.get(GameData.StatType.MARKSMANSHIP, BASELINE_MARKSMANSHIP))
#	var skill_mod : float = (marksmanship - BASELINE_MARKSMANSHIP) * SKILL_BONUS_PER_POINT
#	var falloff_tiles : float = maxf(0.0, dist - float(ballistics["optimal_range"]))
#	var range_mod : float = -(falloff_tiles * float(ballistics["falloff_per_tile"]))
#	var cover_pen : float = float(_evaluate_directional_cover(watcher_coord, tile_coord)["penalty"])
#	return clampf(base_acc + skill_mod + range_mod - cover_pen - OVERWATCH_HIT_PENALTY, 0.05, 0.95)
#
#
#func _get_opposing_overwatch_units(acting_crew : CrewData) -> Array[CrewData]:
#	var watchers : Array[CrewData] = []
#	for crew : CrewData in match_manager_ref.crew_pawn_lookup.keys():
#		if not is_instance_valid(crew) or crew.current_state == CrewData.CrewState.DEAD:
#			continue
#		if crew.is_player_crew == acting_crew.is_player_crew:
#			continue
#		if crew.current_state == CrewData.CrewState.OVERWATCH:
#			watchers.append(crew)
#	return watchers



## Recycle

#func handle_cell_hover(world_coord : Vector2i, _cell : CellData) -> void:
#	#var match_mgr : MatchManager = get_parent() as MatchManager
#	if not is_instance_valid(match_manager_ref) or not is_instance_valid(match_manager_ref.grid_overlay):
#		return
#
#	if turn_state in [TurnState.ACTION, TurnState.RESOLUTION]:
#		match_manager_ref.grid_overlay.set_preview_path([])
#		return
#
#	if not is_instance_valid(selected_crew) or selected_crew.current_cell == null:
#		match_manager_ref.grid_overlay.set_preview_path([])
#		return
#
#	if primed_action == CrewData.ActionType.MOVE and match_manager_ref.grid_overlay.reachable_cells.has(world_coord):
#		var path : Array[Vector2i] = match_manager_ref.build_path_to(selected_crew.current_cell.world_coords, world_coord)
#		match_manager_ref.grid_overlay.set_preview_path(path)
#	else:
#		match_manager_ref.grid_overlay.set_preview_path([])

#func handle_cell_click(world_coord : Vector2i, cell : CellData) -> void:
#	if OS.is_debug_build():
#		print("Handling cell click in turn manager.")
#	if turn_state in [TurnState.ACTION, TurnState.RESOLUTION]:
#		return
#	if  cell == null:
#		if OS.is_debug_build():
#			print("Deselect crew from turn manager.")
#		SignalBus.select_crew.emit(null)
#		return
#	#var match_mgr : MatchManager = get_parent() as MatchManager
#	#var phase_manager : PhaseManager = match_manager_ref.phase_manager
#	if not is_instance_valid(match_manager_ref) or not is_instance_valid(phase_manager_ref):
#		return
#	# 1. System Phase: clicking a friendly crew member selects/switches to them
#	if phase_manager_ref.current_crew_state == PhaseManager.CrewState.SELECTED:
#		if is_instance_valid(cell.crew_member) and match_manager_ref.own_crew.has(cell.crew_member):
#			# Allow self-click only if a self-targeted action (like STRAP_IN) is primed
#			if cell.crew_member != selected_crew or primed_action == CrewData.ActionType.MOVE:
#				SignalBus.select_crew.emit(cell.crew_member)
#				return
#
#	# Ignore board input if no player crew member is active
#	if not is_instance_valid(selected_crew) or not match_manager_ref.own_crew.has(selected_crew):
#		return
#	var active_crew : CrewData = selected_crew
#	# 2. Targeted action primed (SHOOT, REPAIR, MAN_SYSTEM, STRAP_IN)
#	if primed_action != CrewData.ActionType.MOVE:
#		if match_manager_ref.grid_overlay.targetable_cells.has(world_coord):
#			var acting_crew : CrewData = selected_crew
#			var path : Array[Vector2i] = match_manager_ref.build_path_to(acting_crew.current_cell.world_coords, world_coord)
#			execute_crew_action(acting_crew, primed_action, cell, path)
#			
#		else:
#			SignalBus.request_sfx.emit(GameManager.SFXType.INVALID)
#		return
#
#	# 3. Default MOVE click
#	if match_manager_ref.grid_overlay.reachable_cells.has(world_coord):
#		var path : Array[Vector2i] = match_manager_ref.build_path_to(selected_crew.current_cell.world_coords, world_coord)
#		execute_crew_action(selected_crew, CrewData.ActionType.MOVE, cell, path)
#			#match_manager_ref.step_pawn_single_tile(active_crew, path) 
#		return
#
#	# 4. Clicking empty invalid space in System Phase deselects
#	if phase_manager_ref.current_crew_state == PhaseManager.CrewState.SELECTED:
#		if OS.is_debug_build():
#			print("Deselect crew from turn manager.")
#		SignalBus.select_crew.emit(null)
#func _get_orthogonal_interactable_coords(crew : CrewData, action : CrewData.ActionType) -> Array[Vector2i]:
#	var results : Array[Vector2i] = []
#	var origin : Vector2i = crew.current_cell.world_coords
#	var crew_ship : ShipData = _get_ship_for_crew(crew)
#	for offset : Vector2i in [Vector2i.ZERO, Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
#		var check_coord : Vector2i = origin + offset
#		var cell : CellData = match_manager_ref.get_world_cell(check_coord)
#		if cell != null and crew.can_execute_action(action, cell, crew_ship):
#			results.append(check_coord)
#	return results

#func _get_adjacent_interactable_coords(crew : CrewData, action : CrewData.ActionType) -> Array[Vector2i]:
#	var results : Array[Vector2i] = []
#	var origin : Vector2i = crew.current_cell.world_coords
#	for offset : Vector2i in [Vector2i.ZERO, Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
#		var check_coord : Vector2i = origin + offset
#		var cell : CellData = match_manager_ref.get_world_cell(check_coord)
#		if cell == null:
#			continue
#		if action == CrewData.ActionType.REPAIR and ShipData.CELL_TO_SYSTEM_TYPE.has(cell.cell_type):
#			results.append(check_coord)
#		elif action in [CrewData.ActionType.MAN_SYSTEM, CrewData.ActionType.STRAP_IN] and cell.has_restraint():
#			if cell.crew_member == null or cell.crew_member == crew:
#				results.append(check_coord)
#	return results
#func _get_best_approach_cell(crew : CrewData, target_cell : CellData) -> CellData:
#	if target_cell == null or crew.current_cell == null:
#		return null
#	if target_cell.is_walkable() and not match_manager_ref.is_cell_occupied(target_cell):
#		return target_cell
#
#	var best_cell : CellData = null
#	var best_dist : int = 999999
#	for adj : CellData in match_manager_ref.get_adjacent_cells(target_cell.world_coords):
#		if not is_instance_valid(adj) or not adj.is_walkable():
#			continue
#		if adj != crew.current_cell and match_manager_ref.is_cell_occupied(adj):
#			continue
#		var dist : int = absi(adj.world_coords.x - crew.current_cell.world_coords.x) + absi(adj.world_coords.y - crew.current_cell.world_coords.y)
#		if dist < best_dist:
#			best_dist = dist
#			best_cell = adj
#	return best_cell

#func _get_active_boarding_objective() -> CellData:
#	if not is_instance_valid(phase_manager_ref) or not is_instance_valid(phase_manager_ref.disabled_ship):
#		return null
#
#	for cell : CellData in phase_manager_ref.disabled_ship.cells:
#		if is_instance_valid(cell) and cell.cell_type == CellData.CellType.OBJECTIVE:
#			return cell
#	return null
#
#
#func _is_ai_attacking_objective() -> bool:
#	if not is_instance_valid(phase_manager_ref) or not is_instance_valid(match_manager_ref):
#		return false
#	return phase_manager_ref.disabled_ship == match_manager_ref.own_ship
#
#
#func _is_in_interact_range(crew : CrewData, objective_cell : CellData) -> bool:
#	if not is_instance_valid(crew) or crew.current_cell == null or objective_cell == null:
#		return false
#	if crew.current_cell == objective_cell:
#		return true
#	var adj_cells : Array[CellData] = match_manager_ref.get_adjacent_cells(crew.current_cell.world_coords)
#	return adj_cells.has(objective_cell)
#for watcher : CrewData in triggered_watchers:
#		if not is_instance_valid(watcher) or watcher.current_state == CrewData.CrewState.DEAD:
#			continue
#		if not is_instance_valid(moving_unit) or moving_unit.current_state == CrewData.CrewState.DEAD:
#			break
#		if watcher.current_ammo <= 0:
#			watcher.current_state = CrewData.CrewState.IDLE
#			continue
#
#		var watcher_pawn : Pawn = match_manager_ref.crew_pawn_lookup.get(watcher, null)
#		var target_pawn : Pawn = match_manager_ref.crew_pawn_lookup.get(moving_unit, null)
#
#		# Beat 1: Frame both units on camera and pause so the player spots the overwatch unit
#		if is_instance_valid(watcher_pawn) and is_instance_valid(target_pawn):
#			match_manager_ref.snap_camera_to_world_pos(watcher_pawn.global_position, target_pawn.global_position, 0.22)
#		SignalBus.add_to_log.emit("%s triggers Overwatch on %s!" % [watcher.crew_name, moving_unit.crew_name])
#		await get_tree().create_timer(0.35).timeout
#
#		# Beat 2: Lean out from cover and hold briefly before firing
#		if is_instance_valid(watcher_pawn) and watcher.current_cell != null and moving_unit.current_cell != null:
#			var peek_info : Dictionary = match_manager_ref.get_peek_visual_data(
#				watcher.current_cell.world_coords,
#				moving_unit.current_cell.world_coords
#			)
#			await watcher_pawn.peek_out(peek_info.get("offset", Vector2.ZERO), peek_info.get("dir", Vector2i.ZERO))
#			await get_tree().create_timer(0.35).timeout
#
#		# Beat 3: Fire burst / single shot and hold briefly so impacts & damage numbers register
#		var hit_target : bool = await _resolve_ranged_shot(watcher, moving_unit, true)
#		if hit_target:
#			any_hit = true
#		await get_tree().create_timer(0.35).timeout
#
#		# Beat 4: Lean back into cover and pause before advancing to the next overwatch unit
#		if is_instance_valid(watcher_pawn):
#			await watcher_pawn.peek_back()
#			await get_tree().create_timer(0.30).timeout
#
#		# Consume overwatch state after firing
#		if watcher.current_state == CrewData.CrewState.OVERWATCH:
#			watcher.current_state = CrewData.CrewState.IDLE
#			watcher.overwatch_order_id = -1
#func apply_g_force_displacement(ship : ShipData, roster : Array[CrewData], g_vector : Vector2i) -> void:
#	if not is_instance_valid(ship) or not is_instance_valid(match_manager_ref) or g_vector == Vector2i.ZERO:
#		return
#
#	var lateral_dir : Vector2i = Vector2i(signi(g_vector.x), 0) if absi(g_vector.x) >= absi(g_vector.y) else Vector2i(0, signi(g_vector.y))
#	var g_force : float = g_vector.length()
#	var max_steps : int = maxi(1, int(floorf(g_force / 2.0)))
#
#	# Process units furthest along lateral_dir first so they clear floor space for crew behind them
#	var sorted_crew : Array[CrewData] = roster.duplicate()
#	sorted_crew.sort_custom(func(a : CrewData, b : CrewData) -> bool:
#		if a.current_cell == null or b.current_cell == null:
#			return false
#		var proj_a : int = a.current_cell.coords.x * lateral_dir.x + a.current_cell.coords.y * lateral_dir.y
#		var proj_b : int = b.current_cell.coords.x * lateral_dir.x + b.current_cell.coords.y * lateral_dir.y
#		return proj_a > proj_b
#	)
#
#	for crew : CrewData in sorted_crew:
#		if not is_instance_valid(crew) or crew.current_state == CrewData.CrewState.DEAD or crew.current_cell == null:
#			continue
#
#		# Anyone strapped into an aux seat or manning a system station is immune to G-forces
#		if CrewData.is_restrained_state(crew.current_state):
#			continue
#
#		# Break active stances/repairs for unbuckled crew thrown by maneuvering
#		if crew.current_state != CrewData.CrewState.IDLE:
#			crew.current_state = CrewData.CrewState.IDLE
#
#		var pawn : Pawn = match_manager_ref.crew_pawn_lookup.get(crew, null)
#		var tiles_slid : int = 0
#		var hit_bulkhead : bool = false
#
#		for _step : int in range(max_steps):
#			var next_coord : Vector2i = crew.current_cell.coords + lateral_dir
#			var next_cell : CellData = ship.get_cell(next_coord)
#			if next_cell == null or not next_cell.is_walkable() or next_cell.has_living_crew():
#				hit_bulkhead = true
#				break
#
#			_move_crew_to_cell(crew, next_cell)
#			tiles_slid += 1
#
#			if is_instance_valid(pawn):
#				var dest_global : Vector2 = match_manager_ref.world_to_local_pos(next_cell.world_coords)
#				match_manager_ref.focus_camera_on_world_pos(pawn.global_position, dest_global, 0.12)
#				var slide_tween : Tween = create_tween()
#				slide_tween.tween_property(pawn, "global_position", dest_global, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
#				await slide_tween.finished
#			else:
#				await get_tree().create_timer(0.10).timeout
#
#		if tiles_slid > 0:
#			SignalBus.add_to_log.emit("%s was thrown %d tiles by high-G maneuvers!" % [crew.crew_name, tiles_slid])
#
#		if hit_bulkhead and tiles_slid > 0:
#			var impact_dmg : float = g_force * 2.5
#			var died : bool = crew.apply_damage(impact_dmg)
#			if died:
#				SignalBus.add_to_log.emit("%s was killed slamming into a bulkhead!" % crew.crew_name)
#				record_crew_death(crew)
#			else:
#				SignalBus.add_to_log.emit("%s slammed into a bulkhead for %.0f damage!" % [crew.crew_name, impact_dmg])
#func _execute_interruptible_move(crew : CrewData, move_path : Array[Vector2i]) -> void:
#	if not is_instance_valid(crew) or move_path.size() < 2:
#		return
#
#	var pawn : Pawn = match_manager_ref.crew_pawn_lookup.get(crew, null)
#	if is_instance_valid(pawn):
#		pawn.moving = true
#
#	for i : int in range(1, move_path.size()):
#		if not is_instance_valid(crew) or crew.current_state == CrewData.CrewState.DEAD:
#			break
#
#		var step_coord : Vector2i = move_path[i]
#		var step_cell : CellData = match_manager_ref.get_world_cell(step_coord)
#		if step_cell == null or not step_cell.is_walkable() or step_cell.has_living_crew():
#			break
#
#		var prev_coord : Vector2i = crew.current_cell.world_coords if crew.current_cell != null else move_path[i - 1]
#		var step_delta : Vector2i = step_coord - prev_coord
#		var face_dir : Vector2i = Vector2i(signi(step_delta.x), 0) if absi(step_delta.x) >= absi(step_delta.y) else Vector2i(0, signi(step_delta.y))
#
#		_move_crew_to_cell(crew, step_cell)
#
#		if is_instance_valid(pawn):
#			if face_dir != Vector2i.ZERO:
#				pawn.set_dir(face_dir)
#			var dest_global : Vector2 = match_manager_ref.world_to_local_pos(step_coord)
#			match_manager_ref.focus_camera_on_world_pos(pawn.global_position, dest_global, 0.14)
#			var walk_tween : Tween = create_tween()
#			walk_tween.tween_property(pawn, "global_position", dest_global, 0.14)
#			await walk_tween.finished
#		else:
#			await get_tree().create_timer(0.14).timeout
#
#		# Check overwatch triggers tile-by-tile along the movement path
#		var interrupted : bool = await _trigger_overwatch_chain(crew, step_cell, false)
#		if interrupted or crew.current_state != CrewData.CrewState.ACTING:
#			break
#
#	if is_instance_valid(pawn):
#		pawn.moving = false

#func _trigger_overwatch_chain(subject : CrewData, trigger_cell : CellData, target_is_peeking : bool = false) -> bool:
#	if not is_instance_valid(subject) or subject.current_state == CrewData.CrewState.DEAD or trigger_cell == null:
#		return false
#
#	var watchers : Array[CrewData] = _get_sorted_overwatchers_for_cell(subject, trigger_cell, target_is_peeking)
#	if watchers.is_empty():
#		return false
#
#	var subject_hit : bool = false
#
#	for watcher : CrewData in watchers:
#		if not is_instance_valid(watcher) or watcher.current_state != CrewData.CrewState.OVERWATCH:
#			continue
#		if subject.current_state == CrewData.CrewState.DEAD:
#			break
#
#		# Commit watcher to ACTING so counter-overwatch hits can interrupt its shot
#		watcher.current_state = CrewData.CrewState.ACTING
#		watcher.overwatch_order_id = -1
#
#		var watcher_pawn : Pawn = match_manager_ref.crew_pawn_lookup.get(watcher, null)
#		var subject_pawn : Pawn = match_manager_ref.crew_pawn_lookup.get(subject, null)
#		if is_instance_valid(watcher_pawn) and is_instance_valid(subject_pawn):
#			match_manager_ref.focus_camera_on_world_pos(watcher_pawn.global_position, subject_pawn.global_position, 0.20)
#
#		SignalBus.add_to_log.emit("%s triggers overwatch on %s!" % [watcher.crew_name, subject.crew_name])
#
#		# Watcher leans out and holds the peek while counter-overwatch resolves
#		await _begin_pawn_peek(watcher, trigger_cell)
#
#		var watcher_interrupted : bool = await _trigger_overwatch_chain(watcher, watcher.current_cell, true)
#		if watcher_interrupted or watcher.current_state != CrewData.CrewState.ACTING:
#			if watcher.current_state != CrewData.CrewState.DEAD:
#				watcher.current_state = CrewData.CrewState.IDLE
#				SignalBus.add_to_log.emit("%s was hit and their overwatch shot was interrupted!" % watcher.crew_name)
#			await _end_pawn_peek(watcher)
#			continue
#
#		var did_hit : bool = await _resolve_ranged_shot(watcher, subject, true)
#		if did_hit:
#			subject_hit = true
#
#		if watcher.current_state == CrewData.CrewState.ACTING:
#			watcher.current_state = CrewData.CrewState.IDLE
#		await _end_pawn_peek(watcher)
#
#	return subject_hit

#func advance_boarding_turn() -> void:
#	_check_boarding_wipe_victory()
#	if initiative_queue.is_empty():
#		return
#
#	turn_state = TurnState.RESOLUTION
#	if is_instance_valid(selected_crew) and not acted_this_round.has(selected_crew):
#		acted_this_round.append(selected_crew)
#	var next_unit : CrewData = _find_next_unacted_unit()
#
#	if next_unit == null:
#		acted_this_round.clear()
#		boarding_round += 1
#		_on_boarding_round_completed() # Decrements the 10-turn backup countdown
#		if match_manager_ref.current_match_state == MatchManager.MatchState.SUMMARY:
#			return
#		_rebuild_initiative_queue(match_manager_ref.own_crew, match_manager_ref.other_crew)
#		next_unit = _find_next_unacted_unit()
#
#	if next_unit == null:
#		return
#
#	selected_crew = next_unit
#	primed_action = TurnManager._get_default_action_for_crew(selected_crew)
#	next_unit.current_action_points = CrewData.MAX_ACTION_POINTS
#	if next_unit.current_state in [CrewData.CrewState.OVERWATCH, CrewData.CrewState.HUNKERED_DOWN]:
#		next_unit.current_state = CrewData.CrewState.IDLE
#		next_unit.overwatch_order_id = -1
#
#	turn_state = TurnState.READY
#	initiative_order_updated.emit()
#	await get_tree().create_timer(0.1).timeout
#	if match_manager_ref.own_crew.has(next_unit):
#		_refresh_selection_overlays()
#		
#		SignalBus.select_crew.emit(next_unit)
#	if is_instance_valid(next_unit) and match_manager_ref.other_crew.has(next_unit):
#		match_manager_ref.grid_overlay.clear_overlays()
#		await _execute_ai_boarding_turn(next_unit)

#func _execute_ai_boarding_turn(unit : CrewData) -> void:
#	if not is_instance_valid(unit) or unit.current_state == CrewData.CrewState.DEAD:
#		advance_boarding_turn()
#		return
#
#	var obj_cell : CellData = _get_boarding_target_objective_cell()
#	
#	var is_attacking : bool = (
#		is_instance_valid(phase_manager_ref)
#		and is_instance_valid(match_manager_ref)
#		and phase_manager_ref.disabled_ship == match_manager_ref.own_ship
#	)
#	
#
#	# 0. Unbuckle first if the AI unit is seated at a ship station (1 AP)
#	if CrewData.is_restrained_state(unit.current_state) and unit.can_execute_action(CrewData.ActionType.UNSTRAP, unit.current_cell):
#		await execute_crew_action(unit, CrewData.ActionType.UNSTRAP, unit.current_cell)
#		if not is_instance_valid(unit) or unit.current_state == CrewData.CrewState.DEAD or unit.current_action_points <= 0:
#			return
#
#	# 1. Reload if empty (1 AP)
#	if unit.current_ammo <= 0 and unit.can_execute_action(CrewData.ActionType.RELOAD, unit.current_cell):
#		await execute_crew_action(unit, CrewData.ActionType.RELOAD, unit.current_cell)
#		if not is_instance_valid(unit) or unit.current_state == CrewData.CrewState.DEAD or unit.current_action_points <= 0:
#			return
#
#	# 2. If attacking and already in range of the player's objective, capture it immediately (Ends Turn)
#	if is_attacking and obj_cell != null and unit.can_execute_action(CrewData.ActionType.INTERACT, obj_cell):
#		await execute_crew_action(unit, CrewData.ActionType.INTERACT, obj_cell)
#		return
#
#	# 3. Defenders shoot immediately if an enemy is in LOS; attackers move first to close distance
#	var shot_target : CrewData = _pick_best_los_target(unit)
#	if not is_attacking and shot_target != null and unit.can_execute_action(CrewData.ActionType.SHOOT, shot_target.current_cell):
#		await execute_crew_action(unit, CrewData.ActionType.SHOOT, shot_target.current_cell)
#		return
#
#	if not is_attacking and objective_defended == true:
#		obj_cell = _pick_spread_cover_cell_on_enemy_ship(unit)
#	else:
#		objective_defended = true
#	# 4. Move toward the disabled ship's objective—or the closest viable staging tile if blocked (1 AP)
#	if obj_cell != null and unit.current_action_points > 0:
#		var move_steps : int = clampi(int(unit.stats[GameData.StatType.AGILITY] / 12.0) + 3, 2, 7)
#		var sub_path : Array[Vector2i] = _find_best_ai_move_path(unit, obj_cell, move_steps)
#		if sub_path.size() >= 2:
#			var dest_cell : CellData = match_manager_ref.get_world_cell(sub_path[sub_path.size() - 1])
#			if dest_cell != null and unit.can_execute_action(CrewData.ActionType.MOVE, dest_cell):
#				await execute_crew_action(unit, CrewData.ActionType.MOVE, dest_cell, sub_path)
#	
#	# Stop if the unit was killed or spent all AP during movement
#	if not is_instance_valid(unit) or unit.current_state == CrewData.CrewState.DEAD or unit.current_action_points <= 0:
#		return
#
#	# 5. Re-evaluate after moving: Interact -> Shoot -> Overwatch -> Pass (all end turn)
#	match_manager_ref.refresh_all_line_of_sight()
#
#	if is_attacking and obj_cell != null and unit.can_execute_action(CrewData.ActionType.INTERACT, obj_cell):
#		await execute_crew_action(unit, CrewData.ActionType.INTERACT, obj_cell)
#		return
#
#	shot_target = _pick_best_los_target(unit)
#	if shot_target != null and unit.can_execute_action(CrewData.ActionType.SHOOT, shot_target.current_cell):
#		await execute_crew_action(unit, CrewData.ActionType.SHOOT, shot_target.current_cell)
#		return
#
#	if unit.current_ammo > 0 and unit.can_execute_action(CrewData.ActionType.SET_OVERWATCH, unit.current_cell):
#		await execute_crew_action(unit, CrewData.ActionType.SET_OVERWATCH, unit.current_cell)
#	else:
#		await execute_crew_action(unit, CrewData.ActionType.PASS, unit.current_cell)
