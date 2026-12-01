extends Node
class_name TurnManager

#TODO review this

enum TurnState {
	NONE,
	READY,
	ACTION,
	RESOLUTION,
}
#TODO eventually hover over enemy primes shoot if in LOS and overwatch if not, 
#otherwise move if over floor, hunker if over wall, 
#and repair, man station, strap in, unstrap, or interact if hover over self
const G_WALL_IMPACT_DAMAGE : float = 8.0

var turn_state : TurnState = TurnState.NONE
var selected_crew : CrewData = null
var primed_action : CrewData.ActionType = CrewData.ActionType.MOVE
var initiative_queue : Array[CrewData] = []
var acted_this_round : Array[CrewData] = []
var boarding_round : int = 1

var match_manager_ref : MatchManager = null
var phase_manager_ref : PhaseManager = null

signal initiative_order_updated

func _ready() -> void:
	SignalBus.select_crew.connect(_on_select_crew)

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
	if crew.can_take_action(CrewData.ActionType.UNSTRAP, null):
		return CrewData.ActionType.UNSTRAP
	return CrewData.ActionType.MOVE

# Called by HUD action buttons (Shoot, Repair, Strap In, Man System, etc.)
func prime_action(action_type : CrewData.ActionType) -> void:
	if turn_state in [TurnState.ACTION, TurnState.RESOLUTION]:
		return
	if not is_instance_valid(selected_crew):
		return
	primed_action = action_type
	_refresh_selection_overlays()

func handle_cell_hover(world_coord : Vector2i, _cell : CellData) -> void:
	#var match_mgr : MatchManager = get_parent() as MatchManager
	if not is_instance_valid(match_manager_ref) or not is_instance_valid(match_manager_ref.grid_overlay):
		return

	if turn_state in [TurnState.ACTION, TurnState.RESOLUTION]:
		match_manager_ref.grid_overlay.set_preview_path([])
		return

	if not is_instance_valid(selected_crew) or selected_crew.current_cell == null:
		match_manager_ref.grid_overlay.set_preview_path([])
		return

	if primed_action == CrewData.ActionType.MOVE and match_manager_ref.grid_overlay.reachable_cells.has(world_coord):
		var path : Array[Vector2i] = match_manager_ref.build_path_to(selected_crew.current_cell.world_coords, world_coord)
		match_manager_ref.grid_overlay.set_preview_path(path)
	else:
		match_manager_ref.grid_overlay.set_preview_path([])

func handle_cell_click(world_coord : Vector2i, cell : CellData) -> void:
	if OS.is_debug_build():
		print("Handling cell click in turn manager.")
	if turn_state in [TurnState.ACTION, TurnState.RESOLUTION]:
		return
	if  cell == null:
		if OS.is_debug_build():
			print("Deselect crew from turn manager.")
		SignalBus.select_crew.emit(null)
		return
	#var match_mgr : MatchManager = get_parent() as MatchManager
	#var phase_manager : PhaseManager = match_manager_ref.phase_manager
	if not is_instance_valid(match_manager_ref) or not is_instance_valid(phase_manager_ref):
		return
	# 1. System Phase: clicking a friendly crew member selects/switches to them
	if phase_manager_ref.current_crew_state == PhaseManager.CrewState.SELECTED:
		if is_instance_valid(cell.crew_member) and match_manager_ref.own_crew.has(cell.crew_member):
			# Allow self-click only if a self-targeted action (like STRAP_IN) is primed
			if cell.crew_member != selected_crew or primed_action == CrewData.ActionType.MOVE:
				SignalBus.select_crew.emit(cell.crew_member)
				return

	# Ignore board input if no player crew member is active
	if not is_instance_valid(selected_crew) or not match_manager_ref.own_crew.has(selected_crew):
		return
	var active_crew : CrewData = selected_crew
	# 2. Targeted action primed (SHOOT, REPAIR, MAN_SYSTEM, STRAP_IN)
	if primed_action != CrewData.ActionType.MOVE:
		if match_manager_ref.grid_overlay.targetable_cells.has(world_coord):
			var acting_crew : CrewData = selected_crew
			var path : Array[Vector2i] = match_manager_ref.build_path_to(acting_crew.current_cell.world_coords, world_coord)
			execute_crew_action(acting_crew, primed_action, cell, path)
			
		else:
			SignalBus.request_sfx.emit(GameManager.SFXType.INVALID)
		return

	# 3. Default MOVE click
	if match_manager_ref.grid_overlay.reachable_cells.has(world_coord):
		var path : Array[Vector2i] = match_manager_ref.build_path_to(selected_crew.current_cell.world_coords, world_coord)
		execute_crew_action(selected_crew, CrewData.ActionType.MOVE, cell, path)
			#match_manager_ref.step_pawn_single_tile(active_crew, path) 
		return

	# 4. Clicking empty invalid space in System Phase deselects
	if phase_manager_ref.current_crew_state == PhaseManager.CrewState.SELECTED:
		if OS.is_debug_build():
			print("Deselect crew from turn manager.")
		SignalBus.select_crew.emit(null)

func _refresh_selection_overlays() -> void:
	#var match_mgr : MatchManager = get_parent() as MatchManager
	if not is_instance_valid(match_manager_ref) or not is_instance_valid(match_manager_ref.grid_overlay):
		return

	match_manager_ref.grid_overlay.clear_overlays()

	if not is_instance_valid(selected_crew) or selected_crew.current_cell == null:
		SignalBus.request_free_overlay.emit(UIManager.OverlayType.BOARDING_ACTION)
		return
	if not match_manager_ref.own_crew.has(selected_crew) or selected_crew.current_action_points <= 0:
		return

	match primed_action:
		CrewData.ActionType.MOVE:
			# Restrained crew must UNSTRAP before moving
			if selected_crew.current_state == CrewData.CrewState.RESTRAINED:
				return
			var move_steps : int = clampi(int(selected_crew.stats[GameData.StatType.AGILITY] / 12.0) + 3, 2, 7)
			var reachable : Dictionary[Vector2i, int] = match_manager_ref.compute_reachable_cells(selected_crew.current_cell.world_coords, move_steps)
			var move_cost : int = CrewData.ACTION_POINT_COST[CrewData.ActionType.MOVE]
			var ends_turn : bool = (selected_crew.current_action_points - move_cost) <= 0
			match_manager_ref.grid_overlay.set_move_range(reachable, ends_turn)


		CrewData.ActionType.SHOOT:
			var targets : Array[Vector2i] = []
			for enemy : CrewData in selected_crew.line_of_sight_targets:
				if is_instance_valid(enemy) and enemy.current_state != CrewData.CrewState.DEAD and enemy.current_cell != null:
					targets.append(enemy.current_cell.world_coords)
			match_manager_ref.grid_overlay.set_targetable_cells(targets)

		#CrewData.ActionType.REPAIR, CrewData.ActionType.MAN_SYSTEM, CrewData.ActionType.STRAP_IN:
		#	var valid_tiles : Array[Vector2i] = _get_adjacent_interactable_coords(selected_crew, primed_action)
		#	match_manager_ref.grid_overlay.set_targetable_cells(valid_tiles)
		CrewData.ActionType.UNSTRAP, CrewData.ActionType.MAN_SYSTEM, CrewData.ActionType.STRAP_IN:
			if selected_crew.can_take_action(primed_action, selected_crew.current_cell):
				match_manager_ref.grid_overlay.set_targetable_cells([selected_crew.current_cell.world_coords])

		CrewData.ActionType.REPAIR, CrewData.ActionType.INTERACT:
			var valid_tiles : Array[Vector2i] = _get_orthogonal_interactable_coords(selected_crew, primed_action)
			match_manager_ref.grid_overlay.set_targetable_cells(valid_tiles)
	SignalBus.request_overlay.emit(UIManager.OverlayType.BOARDING_ACTION, {"crew_data" : selected_crew, "primed_action" : primed_action})

func _get_orthogonal_interactable_coords(crew : CrewData, action : CrewData.ActionType) -> Array[Vector2i]:
	var results : Array[Vector2i] = []
	var origin : Vector2i = crew.current_cell.world_coords
	for offset : Vector2i in [Vector2i.ZERO, Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var check_coord : Vector2i = origin + offset
		var cell : CellData = match_manager_ref.get_world_cell(check_coord)
		if cell != null and crew.can_take_action(action, cell):
			results.append(check_coord)
	return results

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


# ==============================================================================
# SYSTEM PHASE (On-Demand Individual Crew Turns)
# ==============================================================================




func begin_system_phase_turn(own_crew : Array[CrewData]) -> void:
	selected_crew = null
	primed_action = CrewData.ActionType.MOVE
	for crew : CrewData in own_crew:
		if crew.current_state != CrewData.CrewState.DEAD:
			crew.current_action_points = CrewData.MAX_ACTION_POINTS
			crew.current_action = CrewData.ActionType.PASS
			#SignalBus.crew_state_changed.emit(crew)
	turn_state = TurnState.READY
	_refresh_selection_overlays()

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

func execute_crew_action(crew : CrewData, action_type : CrewData.ActionType, target_cell : CellData, move_path : Array[Vector2i] = []) -> bool:
	if not is_instance_valid(crew) or not crew.can_take_action(action_type, target_cell):
		return false

	if not is_instance_valid(match_manager_ref) or not is_instance_valid(match_manager_ref.grid_overlay):
		return false

	turn_state = TurnState.ACTION
	match_manager_ref.grid_overlay.clear_overlays()

	crew.take_action(action_type, target_cell)

	if CrewData._provokes_overwatch(action_type):
		if action_type == CrewData.ActionType.MOVE:
			await _execute_interruptible_move(crew, move_path)
		else:
			await _trigger_overwatch_chain(crew, crew.current_cell)
		if crew.current_state == CrewData.CrewState.ACTING:
			if action_type in [CrewData.ActionType.STRAP_IN, CrewData.ActionType.MAN_SYSTEM] and target_cell != null and target_cell != crew.current_cell:
				_move_crew_to_cell(crew, target_cell)
				await match_manager_ref.step_pawn_single_tile(crew, target_cell.world_coords)
			await _apply_action_world_effects(crew, action_type, target_cell)
			if crew.current_state == CrewData.CrewState.ACTING:
				crew.resolve_action(action_type, target_cell)
		elif crew.current_state != CrewData.CrewState.DEAD:
			SignalBus.add_to_log.emit("%s's %s was interrupted by enemy fire!" % [crew.crew_name, CrewData._action_string(action_type)])
	match_manager_ref.refresh_all_line_of_sight()
	
	#SignalBus.crew_state_changed.emit()
	primed_action = TurnManager._get_default_action_for_crew(crew)
	var activation_ended : bool = false
	if crew.current_state == CrewData.CrewState.DEAD or crew.current_action_points <= 0 or CrewData.ends_unit_activation(action_type):
		activation_ended = true
	
	# In boarding mode, advance initiative queue automatically once AP is spent or turn-ending action taken
	#var phase_manager : PhaseManager = get_parent().phase_manager
	if is_instance_valid(phase_manager_ref) and phase_manager_ref.current_crew_state == PhaseManager.CrewState.INITIATIVE_ORDER:
		if crew.current_action_points <= 0 or action_type in [CrewData.ActionType.PASS, CrewData.ActionType.HUNKER, CrewData.ActionType.SET_OVERWATCH]:
			advance_boarding_turn()
		else:
			turn_state = TurnState.READY
			_refresh_selection_overlays()
	else:
		turn_state = TurnState.READY
		if activation_ended:
			SignalBus.select_crew.emit(null)
		else:
			_refresh_selection_overlays()

	return true

func _execute_interruptible_move(crew : CrewData, move_path : Array[Vector2i]) -> void:
	for i : int in range(1, move_path.size()):
		if crew.current_state != CrewData.CrewState.ACTING:
			break
		var step_coord : Vector2i = move_path[i]
		var step_cell : CellData = match_manager_ref.get_world_cell(step_coord)
		if step_cell == null or not step_cell.is_walkable() or step_cell.crew_member != null:
			break

		_move_crew_to_cell(crew, step_cell)
		await match_manager_ref.step_pawn_single_tile(crew, step_coord)
		match_manager_ref.refresh_all_line_of_sight()

		var hit_on_step : bool = await _trigger_overwatch_chain(crew, step_cell)
		if hit_on_step or crew.current_state != CrewData.CrewState.ACTING:
			if i < move_path.size() - 1 and crew.current_state != CrewData.CrewState.DEAD:
				SignalBus.add_to_log.emit("%s was hit and stopped mid-move!" % crew.crew_name)
			break

# Resolves all overwatch reactions watching `trigger_cell` from OLDEST to NEWEST.
# Each watcher's shot attempt recursively checks counter-overwatch before firing.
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

		# Consume overwatch immediately as watcher commits to the reaction shot (prevents loops)
		watcher.current_state = CrewData.CrewState.IDLE
		watcher.overwatch_order_id = -1
		#SignalBus.crew_state_changed.emit(watcher)
		SignalBus.add_to_log.emit("%s triggers overwatch on %s!" % [watcher.crew_name, subject.crew_name])

		# Attempting an overwatch shot provokes counter-overwatch on the watcher's tile
		var watcher_interrupted : bool = await _trigger_overwatch_chain(watcher, watcher.current_cell)
		if watcher_interrupted or watcher.current_state == CrewData.CrewState.DEAD:
			SignalBus.add_to_log.emit("%s was hit and their overwatch shot was interrupted!" % watcher.crew_name)
			continue

		var did_hit : bool = await _resolve_ranged_shot(watcher, subject, true)
		if did_hit:
			subject_hit = true

	return subject_hit

func _get_sorted_overwatchers_for_cell(subject : CrewData, trigger_cell : CellData) -> Array[CrewData]:
	var subject_is_own : bool = match_manager_ref.own_crew.has(subject)
	var candidates : Array[CrewData] = match_manager_ref.other_crew if subject_is_own else match_manager_ref.own_crew
	var valid_watchers : Array[CrewData] = []

	for unit : CrewData in candidates:
		if not is_instance_valid(unit) or unit.current_state != CrewData.CrewState.OVERWATCH:
			continue
		if unit.current_ammo <= 0 or unit.current_cell == null:
			continue
		if match_manager_ref.has_line_of_sight(unit.current_cell.world_coords, trigger_cell.world_coords):
			valid_watchers.append(unit)

	# Oldest overwatch (lowest overwatch_order_id) triggers first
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
				await _resolve_ranged_shot(crew, target_cell.crew_member, false)
		CrewData.ActionType.REPAIR:
			var target_ship : ShipData = match_manager_ref.own_ship if match_manager_ref.own_crew.has(crew) else match_manager_ref.other_ship
			execute_system_repair(crew, target_ship, target_cell)
		CrewData.ActionType.INTERACT:
			execute_objective_interaction(crew, target_cell)

func _resolve_ranged_shot(shooter : CrewData, target : CrewData, is_overwatch : bool = false) -> bool:
	# Overwatch reaction shots consume ammo here; voluntary SHOOT consumes ammo in CrewData.resolve_action()
	if is_overwatch:
		shooter.current_ammo = maxi(0, shooter.current_ammo - 1)

	var shooter_pawn : Pawn = match_manager_ref.crew_pawn_lookup.get(shooter, null)
	if is_instance_valid(shooter_pawn) and shooter.current_cell != null and target.current_cell != null:
		var delta : Vector2i = target.current_cell.world_coords - shooter.current_cell.world_coords
		var face_dir : Vector2i = Vector2i(signi(delta.x), 0) if absi(delta.x) >= absi(delta.y) else Vector2i(0, signi(delta.y))
		shooter_pawn.set_dir(face_dir)

	await get_tree().create_timer(0.22).timeout

	var hit_chance : float = 0.55 + (shooter.stats[GameData.StatType.MARKSMANSHIP] * 0.004)
	if is_overwatch:
		hit_chance -= 0.10
	if target.current_state == CrewData.CrewState.HUNKERED_DOWN:
		hit_chance -= 0.25

	if randf() > clampf(hit_chance, 0.10, 0.95):
		SignalBus.add_to_log.emit("%s's shot missed %s." % [shooter.crew_name, target.crew_name])
		return false

	var damage : float = 18.0 + (shooter.stats[GameData.StatType.MARKSMANSHIP] * 0.15)
	var died : bool = target.apply_damage(damage)
	#SignalBus.crew_state_changed.emit(target)
	if not died:
		SignalBus.add_to_log.emit("%s hit %s for %.0f damage!" % [shooter.crew_name, target.crew_name, damage])
	else:
		SignalBus.add_to_log.emit("%s killed %s!" % [shooter.crew_name, target.crew_name])
	return true


func _move_crew_to_cell(crew : CrewData, target_cell : CellData) -> void:
	if crew.current_cell != null:
		crew.current_cell.crew_member = null
	crew.current_cell = target_cell
	target_cell.crew_member = crew

# ==============================================================================
# G-FORCE DISPLACEMENT (Unrestrained Crew Slide & Bulkhead Impact)
# ==============================================================================

func apply_g_force_displacement(ship : ShipData, crew_list : Array[CrewData], g_vector : Vector2i) -> void:
	if ship == null or g_vector == Vector2i.ZERO:
		return

	var step_dir := Vector2i(signi(g_vector.x), signi(g_vector.y))
	var max_steps : int = maxi(absi(g_vector.x), absi(g_vector.y))

	for crew : CrewData in crew_list:
		if crew.current_state == CrewData.CrewState.DEAD or crew.current_cell == null:
			continue
		# Restrained crew (strapped in or manning a console) ignore G-force sliding
		if _is_crew_restrained(crew):
			continue

		var tiles_slid : int = 0
		var hit_bulkhead : bool = false

		for _step : int in range(max_steps):
			var next_coord : Vector2i = crew.current_cell.coords + step_dir
			var next_cell : CellData = ship.get_cell(next_coord)
			if next_cell == null or not next_cell.is_walkable() or next_cell.crew_member != null:
				hit_bulkhead = true
				break
			_move_crew_to_cell(crew, next_cell)
			tiles_slid += 1

		# Braced rule: only take impact damage if displaced into a wall/obstacle
		if hit_bulkhead and tiles_slid > 0:
			var slam_damage : float = float(tiles_slid) * G_WALL_IMPACT_DAMAGE
			crew.apply_damage(slam_damage)
			SignalBus.add_to_log.emit("%s slammed into bulkhead for %.0f G-force damage!" % [crew.crew_name, slam_damage])

func _is_crew_restrained(crew : CrewData) -> bool:
	if not is_instance_valid(crew):
		return false
	return CrewData.is_restrained_state(crew.current_state)
	#if crew.current_cell != null and crew.current_cell.has_restraint():
	#	return true
	#return crew.current_state in [
	#	CrewData.CrewState.RESTRAINED,
	#	CrewData.CrewState.HELM,
	#	CrewData.CrewState.SHIP_WEAPONS,
	#	CrewData.CrewState.SENSORS,
	#	CrewData.CrewState.GENERATOR,
	#]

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

	if initiative_queue.is_empty():
		return

	turn_state = TurnState.RESOLUTION
	if is_instance_valid(selected_crew) and not acted_this_round.has(selected_crew):
		acted_this_round.append(selected_crew)
	var next_unit : CrewData = _find_next_unacted_unit()

	if next_unit == null:
		acted_this_round.clear()
		boarding_round += 1
		_on_boarding_round_completed() # Decrements the 10-turn backup countdown
		if match_manager_ref.current_match_state == MatchManager.MatchState.SUMMARY:
			return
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

	if match_manager_ref.own_crew.has(next_unit):
		_refresh_selection_overlays()
		await get_tree().create_timer(0.1).timeout
		SignalBus.select_crew.emit(next_unit)
	else:
		match_manager_ref.grid_overlay.clear_overlays()
		_execute_ai_boarding_turn(next_unit)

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
	return true


# Boarding Phase: Attacker interacts with the disabled ship's OBJECTIVE cell to win
func execute_objective_interaction(crew : CrewData, target_cell : CellData) -> bool:
	if target_cell.cell_type != CellData.CellType.OBJECTIVE:
		return false
	var delta : Vector2i = (target_cell.world_coords - crew.current_cell.world_coords).abs()
	if (delta.x + delta.y) > 1:
		return false

	var is_player_crew : bool = match_manager_ref.own_crew.has(crew)

	# Only the non-disabled (attacking) team wins by interacting with the objective
	if is_player_crew and phase_manager_ref.disabled_ship == match_manager_ref.other_ship:
		SignalBus.add_to_log.emit("%s secured the enemy objective! Victory!" % crew.crew_name)
		SignalBus.match_over.emit()
		return true
	elif not is_player_crew and phase_manager_ref.disabled_ship == match_manager_ref.own_ship:
		SignalBus.add_to_log.emit("Enemy breached and captured our objective! Defeat!")
		SignalBus.match_over.emit()
		return true

	return false

# Call this each time the initiative queue completes a full round during Boarding
func _on_boarding_round_completed() -> void:
	phase_manager_ref.boarding_turns_remaining -= 1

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
			if candidate.can_take_action(CrewData.ActionType.UNSTRAP, candidate.current_cell):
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
				if dest_cell != null and candidate.can_take_action(CrewData.ActionType.MOVE, dest_cell):
					await execute_crew_action(candidate, CrewData.ActionType.MOVE, dest_cell, sub_path)

		# 3. Execute REPAIR or MAN_SYSTEM if in range with AP remaining
		if candidate.current_action_points > 0:
			if needs_repair and candidate.can_take_action(CrewData.ActionType.REPAIR, station_cell):
				await execute_crew_action(candidate, CrewData.ActionType.REPAIR, station_cell)
			elif not needs_repair and candidate.can_take_action(CrewData.ActionType.MAN_SYSTEM, station_cell):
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
	if not is_instance_valid(unit) or unit.current_state == CrewData.CrewState.DEAD or unit.current_cell == null:
		advance_boarding_turn()
		return

	match_manager_ref.refresh_all_line_of_sight()

	# 1. Reload if empty
	if unit.current_ammo <= 0 and unit.can_take_action(CrewData.ActionType.RELOAD, unit.current_cell):
		await execute_crew_action(unit, CrewData.ActionType.RELOAD, unit.current_cell)
		return

	# 2. If attacking and already adjacent to the player's objective, capture it immediately
	var obj_cell : CellData = _get_boarding_target_objective_cell()
	if obj_cell != null and unit.can_take_action(CrewData.ActionType.INTERACT, obj_cell):
		if phase_manager_ref.disabled_ship == match_manager_ref.own_ship:
			await execute_crew_action(unit, CrewData.ActionType.INTERACT, obj_cell)
			return

	# 3. If an enemy is already in LOS, take the shot
	var shot_target : CrewData = _pick_best_los_target(unit)
	if shot_target != null and unit.can_take_action(CrewData.ActionType.SHOOT, shot_target.current_cell):
		await execute_crew_action(unit, CrewData.ActionType.SHOOT, shot_target.current_cell)
		return

	# 4. Otherwise, move as far as possible toward the objective (1 AP)
	if obj_cell != null and unit.current_action_points > 0:
		var full_path : Array[Vector2i] = match_manager_ref.find_path_towards_target(
			unit.current_cell.world_coords,
			obj_cell.world_coords,
			true
		)
		if full_path.size() >= 2:
			var move_steps : int = clampi(int(unit.stats[GameData.StatType.AGILITY] / 12.0) + 3, 2, 7)
			var max_idx : int = mini(move_steps, full_path.size() - 1)
			var sub_path : Array[Vector2i] = full_path.slice(0, max_idx + 1)
			var dest_cell : CellData = match_manager_ref.get_world_cell(sub_path[sub_path.size() - 1])
			if dest_cell != null and unit.can_take_action(CrewData.ActionType.MOVE, dest_cell):
				await execute_crew_action(unit, CrewData.ActionType.MOVE, dest_cell, sub_path)

	# Stop if the unit was killed or spent all AP during movement
	if not is_instance_valid(unit) or unit.current_state == CrewData.CrewState.DEAD or unit.current_action_points <= 0:
		return

	# 5. Re-evaluate after moving: Interact -> Shoot -> Overwatch
	match_manager_ref.refresh_all_line_of_sight()

	if obj_cell != null and phase_manager_ref.disabled_ship == match_manager_ref.own_ship:
		if unit.can_take_action(CrewData.ActionType.INTERACT, obj_cell):
			await execute_crew_action(unit, CrewData.ActionType.INTERACT, obj_cell)
			return

	shot_target = _pick_best_los_target(unit)
	if shot_target != null and unit.can_take_action(CrewData.ActionType.SHOOT, shot_target.current_cell):
		await execute_crew_action(unit, CrewData.ActionType.SHOOT, shot_target.current_cell)
		return

	if unit.current_ammo > 0 and unit.can_take_action(CrewData.ActionType.SET_OVERWATCH, unit.current_cell):
		await execute_crew_action(unit, CrewData.ActionType.SET_OVERWATCH, unit.current_cell)
	else:
		await execute_crew_action(unit, CrewData.ActionType.PASS, unit.current_cell)


func _get_boarding_target_objective_cell() -> CellData:
	# If player ship is disabled, enemy rushes player's objective; otherwise enemy converges on its own objective to defend
	var target_ship : ShipData = match_manager_ref.own_ship if phase_manager_ref.disabled_ship == match_manager_ref.own_ship else match_manager_ref.other_ship
	if target_ship == null:
		return null
	for cell : CellData in target_ship.cells:
		if cell.cell_type == CellData.CellType.OBJECTIVE:
			return cell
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
