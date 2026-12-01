extends Node
class_name TurnManager

#TODO review this

enum TurnState {
	NONE,
	READY,
	ACTION,
	RESOLUTION,
}

const G_WALL_IMPACT_DAMAGE : float = 8.0

var turn_state : TurnState = TurnState.NONE
var selected_crew : CrewData = null
var primed_action : CrewData.ActionType = CrewData.ActionType.MOVE
var initiative_queue : Array[CrewData] = []
var acted_this_round : Array[CrewData] = []
var boarding_round : int = 1
var current_initiative_index : int = 0

var match_manager_ref : MatchManager = null
var phase_manager_ref : PhaseManager = null

signal initiative_order_updated

func _ready() -> void:
	SignalBus.select_crew.connect(_on_select_crew)

func reset() -> void:
	turn_state = TurnState.NONE
	selected_crew = null
	initiative_queue.clear()
	current_initiative_index = 0

func initialize(match_manager : MatchManager, phase_manager : PhaseManager) -> void:
	match_manager_ref = match_manager
	phase_manager_ref = phase_manager

# Called by HUD action buttons (Shoot, Repair, Strap In, Man System, etc.)
func prime_action(action_type : CrewData.ActionType) -> void:
	if not is_instance_valid(selected_crew):
		return
	primed_action = action_type
	_refresh_selection_overlays()

func handle_cell_hover(world_coord : Vector2i, _cell : CellData) -> void:
	#var match_mgr : MatchManager = get_parent() as MatchManager
	if not is_instance_valid(match_manager_ref) or not is_instance_valid(match_manager_ref.grid_overlay):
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
	if turn_state == TurnState.RESOLUTION or cell == null:
		return

	#var match_mgr : MatchManager = get_parent() as MatchManager
	#var phase_manager : PhaseManager = match_manager_ref.phase_manager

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
			execute_crew_action(selected_crew, primed_action, cell)
		else:
			SignalBus.request_sfx.emit(GameManager.SFXType.INVALID)
		return

	# 3. Default MOVE click
	if match_manager_ref.grid_overlay.reachable_cells.has(world_coord):
		var path : Array[Vector2i] = match_manager_ref.build_path_to(selected_crew.current_cell.world_coords, world_coord)
		if execute_crew_action(selected_crew, CrewData.ActionType.MOVE, cell):
			match_manager_ref.move_pawn_along_path(active_crew, path)
		return

	# 4. Clicking empty invalid space in System Phase deselects
	if phase_manager_ref.current_crew_state == PhaseManager.CrewState.SELECTED:
		SignalBus.select_crew.emit(null)

func _refresh_selection_overlays() -> void:
	#var match_mgr : MatchManager = get_parent() as MatchManager
	if not is_instance_valid(match_manager_ref) or not is_instance_valid(match_manager_ref.grid_overlay):
		return

	match_manager_ref.grid_overlay.clear_overlays()

	if not is_instance_valid(selected_crew) or selected_crew.current_cell == null:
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

		CrewData.ActionType.REPAIR, CrewData.ActionType.MAN_SYSTEM, CrewData.ActionType.STRAP_IN:
			var valid_tiles : Array[Vector2i] = _get_adjacent_interactable_coords(selected_crew, primed_action)
			match_manager_ref.grid_overlay.set_targetable_cells(valid_tiles)

func _get_adjacent_interactable_coords(crew : CrewData, action : CrewData.ActionType) -> Array[Vector2i]:
	var results : Array[Vector2i] = []
	var origin : Vector2i = crew.current_cell.world_coords
	for offset : Vector2i in [Vector2i.ZERO, Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var check_coord : Vector2i = origin + offset
		var cell : CellData = match_manager_ref.get_world_cell(check_coord)
		if cell == null:
			continue
		if action == CrewData.ActionType.REPAIR and ShipData.CELL_TO_SYSTEM_TYPE.has(cell.cell_type):
			results.append(check_coord)
		elif action in [CrewData.ActionType.MAN_SYSTEM, CrewData.ActionType.STRAP_IN] and cell.has_restraint():
			if cell.crew_member == null or cell.crew_member == crew:
				results.append(check_coord)
	return results


# ==============================================================================
# SYSTEM PHASE (On-Demand Individual Crew Turns)
# ==============================================================================




func begin_system_phase_turn(own_crew : Array[CrewData]) -> void:
	selected_crew = null
	for crew : CrewData in own_crew:
		if crew.current_state != CrewData.CrewState.DEAD:
			crew.current_action_points = CrewData.MAX_ACTION_POINTS
			crew.current_action = CrewData.ActionType.PASS
			SignalBus.crew_state_changed.emit(crew)
	turn_state = TurnState.READY

func _on_select_crew(crew : CrewData) -> void:
	#var phase_manager : PhaseManager = get_parent().phase_manager
	if not is_instance_valid(phase_manager_ref):
		return
	#if phase_manager_ref.current_crew_state != PhaseManager.CrewState.INITIATIVE_ORDER:
	#	return
	if phase_manager_ref.current_crew_state != PhaseManager.CrewState.SELECTED:
		return
	if not is_instance_valid(selected_crew) or crew.current_state == CrewData.CrewState.DEAD:
		turn_state = TurnState.READY
		return
	selected_crew = crew
	if selected_crew.can_take_action(CrewData.ActionType.MOVE, null):
		primed_action = CrewData.ActionType.MOVE
	elif selected_crew.can_take_action(CrewData.ActionType.UNSTRAP, null):
		primed_action = CrewData.ActionType.UNSTRAP
	else:
		if OS.is_debug_build():
			print("Crew can't take expected action")
	turn_state = TurnState.ACTION
	_refresh_selection_overlays()

func execute_crew_action(crew : CrewData, action_type : CrewData.ActionType, target_cell : CellData) -> bool:
	if not is_instance_valid(crew) or not crew.can_take_action(action_type, target_cell):
		return false

	turn_state = TurnState.ACTION
	crew.take_action(action_type, target_cell)

	# Execute immediate spatial/state changes
	match action_type:
		CrewData.ActionType.MOVE:
			_move_crew_to_cell(crew, target_cell)
		CrewData.ActionType.UNSTRAP:
			crew.current_state = CrewData.CrewState.IDLE
		CrewData.ActionType.STRAP_IN, CrewData.ActionType.MAN_SYSTEM:
			if target_cell != null and target_cell != crew.current_cell:
				_move_crew_to_cell(crew, target_cell)
		CrewData.ActionType.RELOAD:
			crew.reload_weapon()

	crew.resolve_action(action_type, target_cell if target_cell != null else crew.current_cell)
	SignalBus.crew_state_changed.emit()

	# In boarding mode, advance initiative queue automatically once AP is spent or turn-ending action taken
	#var phase_manager : PhaseManager = get_parent().phase_manager
	if is_instance_valid(phase_manager_ref) and phase_manager_ref.current_crew_state == PhaseManager.CrewState.INITIATIVE_ORDER:
		if crew.current_action_points <= 0 or action_type in [CrewData.ActionType.PASS, CrewData.ActionType.HUNKER, CrewData.ActionType.SET_OVERWATCH]:
			advance_boarding_turn()
		else:
			_refresh_selection_overlays()
	else:
		turn_state = TurnState.READY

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
			crew.resolve_action(CrewData.ActionType.TAKE_DAMAGE, crew.current_cell, {"damage": slam_damage})
			SignalBus.add_to_log.emit("%s slammed into bulkhead for %.0f G-force damage!" % [crew.crew_name, slam_damage])

func _is_crew_restrained(crew : CrewData) -> bool:
	if crew.current_cell != null and crew.current_cell.has_restraint():
		return true
	return crew.current_state in [
		CrewData.CrewState.RESTRAINED,
		CrewData.CrewState.HELM,
		CrewData.CrewState.SHIP_WEAPONS,
		CrewData.CrewState.SENSORS,
		CrewData.CrewState.GENERATOR,
	]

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
	primed_action = CrewData.ActionType.MOVE
	next_unit.current_action_points = CrewData.MAX_ACTION_POINTS
	if next_unit.current_state in [CrewData.CrewState.OVERWATCH, CrewData.CrewState.HUNKERED_DOWN]:
		next_unit.current_state = CrewData.CrewState.IDLE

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

# Repairs the system station the crew member is standing on (or orthogonally adjacent to)
func execute_system_repair(crew : CrewData, ship : ShipData, target_cell : CellData) -> bool:
	if not ShipData.CELL_TO_SYSTEM_TYPE.has(target_cell.cell_type):
		return false
	if crew.current_cell.coords.distance_to(target_cell.coords) > 1.5:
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
	crew.take_action(CrewData.ActionType.REPAIR, target_cell)
	crew.resolve_action(CrewData.ActionType.REPAIR, target_cell)

	SignalBus.add_to_log.emit("%s repaired %s (+%.1f HP)." % [crew.crew_name, ShipData.SystemType.keys()[sys_type], restored])
	return true


# Boarding Phase: Attacker interacts with the disabled ship's OBJECTIVE cell to win
func execute_objective_interaction(crew : CrewData, target_cell : CellData) -> bool:
	if target_cell.cell_type != CellData.CellType.OBJECTIVE:
		return false
	if crew.current_cell.coords.distance_to(target_cell.coords) > 1.5:
		return false

	#var match_mgr : MatchManager = get_parent() as MatchManager
	#var phase_manager : PhaseManager = match_mgr.phase_manager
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
	#var match_mgr : MatchManager = get_parent() as MatchManager
	#var phase_manager : PhaseManager = match_mgr.phase_manager
	phase_manager_ref.boarding_turns_remaining -= 1

	if phase_manager_ref.boarding_turns_remaining <= 0:
		SignalBus.add_to_log.emit("Reinforcements arrived! Boarding action ended in a Draw.")
		SignalBus.match_over.emit()
	else:
		SignalBus.add_to_log.emit("Backup arrives in %d turns." % phase_manager_ref.boarding_turns_remaining)


func _execute_ai_boarding_turn(next_unit : CrewData) -> void:
	var success : bool = execute_crew_action(next_unit, CrewData.ActionType.PASS, next_unit.current_cell)
	if not success and OS.is_debug_build():
		printerr("AI failed to pass turn.")
