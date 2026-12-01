extends Node2D
class_name MatchManager

const BLUE_SHIP_SCENE : PackedScene = preload("res://map/map_blue_ship.tscn")
const GREEN_SHIP_SCENE : PackedScene = preload("res://map/map_green_ship.tscn")
const PAWN_SCENE : PackedScene = preload("res://actor/pawn.tscn")
const TILE_SIZE : float = 60.0



enum MatchState {
	NONE,
	PREP,
	SYSTEM_PHASE,
	BOARDING_PHASE,
	SUMMARY,
}

const MATCH_STATE_TO_STRING_DICT : Dictionary = {
	MatchState.NONE : "None",
	MatchState.PREP: "Prep",
	MatchState.SYSTEM_PHASE: "System Phase",
	MatchState.BOARDING_PHASE: "Boarding Phase",
	MatchState.SUMMARY: "Summary",
}
static func _state_string(state : MatchState) -> String:
	return MATCH_STATE_TO_STRING_DICT[state]

var phase_manager : PhaseManager = null
var turn_manager : TurnManager = null

var own_crew : Array[CrewData] = []
var other_crew : Array[CrewData] = []
var own_ship : ShipData = null
var other_ship : ShipData = null

var own_ship_map_instance : Map = null
var other_ship_map_instance : Map = null
var docking_offset : Vector2i = Vector2i.ZERO
var grid_overlay : GridOverlay = null

var crew_pawn_lookup : Dictionary[CrewData, Pawn] = {}
var world_cell_lookup : Dictionary[Vector2i, CellData] = {}

var current_match_state : MatchState = MatchState.NONE

func _ready() -> void:
	var err : Error = Error.OK
	err = SignalBus.request_match_state.connect(_on_request_match_state) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("MatchManager failed to connect request match state from signal bus.")
	err = SignalBus.request_system_state.connect(_on_request_system_state) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("MatchManager failed to connect request system state from signal bus.")
	reset_match_state()

func reset_match_state() -> void:
	if OS.is_debug_build():
		print("Resetting match state.")
	own_crew.clear()
	other_crew.clear()
	#if is_instance_valid(own_ship): #refcounted
	#	own_ship.queue_free()
	own_ship = null
	#if is_instance_valid(other_ship):
	#	other_ship.queue_free()
	other_ship = null
	if is_instance_valid(phase_manager):
		phase_manager.queue_free()
	phase_manager = null
	phase_manager = PhaseManager.new()
	add_child(phase_manager)
	phase_manager.name = "PhaseManager"
	if is_instance_valid(turn_manager):
		turn_manager.queue_free()
	turn_manager = null
	turn_manager = TurnManager.new()
	add_child(turn_manager)
	turn_manager.name = "TurnManager"
	phase_manager.initialize(self, turn_manager)
	turn_manager.initialize(self, phase_manager)
	
	if is_instance_valid(own_ship_map_instance):
		own_ship_map_instance.queue_free()
		own_ship_map_instance = null
	if is_instance_valid(other_ship_map_instance):
		other_ship_map_instance.queue_free()
		other_ship_map_instance = null
	world_cell_lookup.clear()
	for pawn : Pawn in crew_pawn_lookup.values():
		pawn.queue_free()
	crew_pawn_lookup.clear()
	docking_offset = Vector2i.ZERO
	if is_instance_valid(grid_overlay):
		grid_overlay.queue_free()
		grid_overlay = null


func _on_request_match_state(state : MatchState, context : Dictionary = {}) -> void :
	if current_match_state == state:
		if OS.is_debug_build():
			printerr("Match state already set to " + _state_string(state) + ".")
		return
	if OS.is_debug_build():
		print("Match state changed from " + _state_string(current_match_state) + " to " + _state_string(state) + ".")
	
	match state:
		MatchState.NONE:
			reset_match_state()
		MatchState.PREP:
			own_crew.clear()
			if context.get("profile_data", null) is Dictionary:
				var profile_data : Dictionary = context["profile_data"]
				var _own_crew : Array = profile_data.get("crew", [])
				for _crew : Variant in _own_crew:
					if _crew is CrewData:
						var crew : CrewData = _crew
						own_crew.append(crew)
						crew.reset_state()

			own_ship = ShipData.from_blueprint(GameData.BLUE_SHIP_STRUCTURE, GameData.BLUE_SHIP_CELLS, GameData.BLUE_SHIP_SEAT_DIR)
			other_crew.clear()
			other_crew = ProfileModule.fill_missing_crew(other_crew)
			other_ship = ShipData.from_blueprint(GameData.GREEN_SHIP_STRUCTURE, GameData.GREEN_SHIP_CELLS, GameData.GREEN_SHIP_SEAT_DIR)

		MatchState.SYSTEM_PHASE:
			own_ship_map_instance = BLUE_SHIP_SCENE.instantiate()
			add_child(own_ship_map_instance)
			own_ship_map_instance.name = "OwnShipMap"
			own_ship_map_instance.initialize(own_ship)
			_rebuild_world_cell_map(false)
			_spawn_pawns(own_crew, true)
			 # start phase / turn manager / generate opponent crew / ship
			_on_request_system_state(PhaseManager.SystemState.GENERATOR)

			_setup_grid_overlay()
			SignalBus.select_crew.emit(null)


		MatchState.BOARDING_PHASE:	
			other_ship_map_instance = GREEN_SHIP_SCENE.instantiate()
			add_child(other_ship_map_instance)
			other_ship_map_instance.name = "OtherShipMap"
			other_ship_map_instance.initialize(other_ship)
			var tile_offset : int = 10
			var side_roll : int = randi() % 2
			if side_roll == 0:
				tile_offset *= -1
			docking_offset = Vector2i(-4, tile_offset)
			other_ship_map_instance.position = Vector2(docking_offset) * TILE_SIZE
			_rebuild_world_cell_map(true)
			_spawn_pawns(other_crew, false)
			# sort turns by initiative / render other ship/crew
			_on_request_system_state(PhaseManager.SystemState.BOARDING)
			
			

		MatchState.SUMMARY:
			phase_manager._on_request_system_state(PhaseManager.SystemState.NONE) # stop phase / turn manager
			

	current_match_state = state
	await get_tree().create_timer(0.2).timeout
	SignalBus.bind_turn_manager.emit(turn_manager)
	# generator_cell : CellData = own_ship.get_cell_of_type(CellData.CellType.GENERATOR_STATION)
	#if is_instance_valid(generator_cell) and is_instance_valid(generator_cell.crew_member):
	#	SignalBus.select_crew.emit(generator_cell.crew_member)

func _on_request_system_state(state : PhaseManager.SystemState) -> void:
	phase_manager._on_request_system_state(state)

func _spawn_pawns(roster : Array[CrewData], is_blue : bool) -> void:
	for crew : CrewData in roster:
		if not is_instance_valid(crew) or crew.current_state == CrewData.CrewState.DEAD:
			continue
		if crew.current_cell == null or crew_pawn_lookup.has(crew):
			continue
		_register_crew_lifecycle(crew)
		var pawn : Pawn = PAWN_SCENE.instantiate() as Pawn
		add_child(pawn)
		pawn.initialize(crew)
		pawn.blue_team = is_blue
		pawn.z_index = 3
		pawn.position = world_to_local_pos(crew.current_cell.world_coords)
		pawn.name_label.text = crew.crew_name
		crew_pawn_lookup[crew] = pawn
		pawn.set_weapon(crew.current_item)
		set_pawn_seated(true, pawn, crew.current_cell)

func _register_crew_lifecycle(crew : CrewData) -> void:
	var _err : Error = crew.died.connect(refresh_all_line_of_sight) as Error

# Tweens a pawn exactly 1 tile and awaits completion so movement can be interrupted mid-path
func step_pawn_single_tile(crew : CrewData, target_world_coord : Vector2i) -> void:
	var pawn : Pawn = crew_pawn_lookup.get(crew, null)
	if not is_instance_valid(pawn):
		return

	var current_coord : Vector2i = local_pos_to_world(pawn.position)
	var delta : Vector2i = target_world_coord - current_coord
	if delta == Vector2i.ZERO:
		return

	var cardinal_dir : Vector2i = Vector2i(signi(delta.x), 0) if absi(delta.x) >= absi(delta.y) else Vector2i(0, signi(delta.y))
	pawn.set_dir(cardinal_dir)
	pawn.moving = true

	var tween : Tween = create_tween()
	tween.tween_property(pawn, "position", world_to_local_pos(target_world_coord), 0.32)
	await tween.finished

	if is_instance_valid(pawn):
		pawn.moving = false

# Recomputes line_of_sight_targets for every living crew member across both ships
func refresh_all_line_of_sight() -> void:
	var all_units : Array[CrewData] = own_crew + other_crew
	for observer : CrewData in all_units:
		observer.line_of_sight_targets.clear()
		if not is_instance_valid(observer) or observer.current_state == CrewData.CrewState.DEAD or observer.current_cell == null:
			continue
		var observer_is_own : bool = own_crew.has(observer)
		for target : CrewData in all_units:
			if target == observer or not is_instance_valid(target) or target.current_state == CrewData.CrewState.DEAD or target.current_cell == null:
				continue
			if own_crew.has(target) == observer_is_own:
				continue
			if has_line_of_sight(observer.current_cell.world_coords, target.current_cell.world_coords):
				observer.line_of_sight_targets.append(target)
# TODO review this
# Bresenham grid raycast across world_cell_map (walls and vacuum block LOS; floors & doors allow LOS)
func has_line_of_sight(from_coord : Vector2i, to_coord : Vector2i) -> bool:
	if from_coord == to_coord:
		return true

	var x0 : int = from_coord.x
	var y0 : int = from_coord.y
	var x1 : int = to_coord.x
	var y1 : int = to_coord.y

	var dx : int = absi(x1 - x0)
	var dy : int = absi(y1 - y0)
	var sx : int = 1 if x0 < x1 else -1
	var sy : int = 1 if y0 < y1 else -1
	var err : int = dx - dy

	while true:
		var current := Vector2i(x0, y0)
		if current != from_coord and current != to_coord:
			var cell : CellData = get_world_cell(current)
			# Empty void between ships or solid walls block sightlines
			if cell == null or cell.structure_type == CellData.StructureType.WALL:
				return false
		if x0 == x1 and y0 == y1:
			break
		var e2 : int = 2 * err
		if e2 > -dy:
			err -= dy
			x0 += sx
		if e2 < dx:
			err += dx
			y0 += sy

	return true


func set_pawn_seated(seated: bool, pawn : Pawn, cell : CellData) -> void:
	pawn.set_dir(cell.seat_orientation)
	if cell.cell_type == CellData.CellType.AUX_SEAT:
		pawn.set_seated_offset(seated)

## Helpers

func get_world_cell(world_coord : Vector2i) -> CellData:
	return world_cell_lookup.get(world_coord, null)

# Grid coord to render pos
func world_to_local_pos(world_coord : Vector2i) -> Vector2:
	if is_instance_valid(own_ship_map_instance):
		return own_ship_map_instance.map_to_local(world_coord)
	return (Vector2(world_coord) + Vector2(0.5, 0.5)) * TILE_SIZE

# Mouse Click to world coord
func local_pos_to_world(local_pos : Vector2) -> Vector2i:
	if is_instance_valid(own_ship_map_instance):
		return own_ship_map_instance.local_to_map(own_ship_map_instance.to_local(to_global(local_pos)))
	return Vector2i((local_pos / TILE_SIZE).floor())

func _rebuild_world_cell_map(include_other_ship : bool) -> void:
	world_cell_lookup.clear()
	if own_ship != null:
		own_ship.apply_world_offset(Vector2i.ZERO)
		for cell : CellData in own_ship.cells:
			if cell.structure_type != CellData.StructureType.EMPTY:
				world_cell_lookup[cell.world_coords] = cell

	if include_other_ship and other_ship != null:
		other_ship.apply_world_offset(docking_offset)
		for cell : CellData in other_ship.cells:
			if cell.structure_type != CellData.StructureType.EMPTY:
				world_cell_lookup[cell.world_coords] = cell

## Pathfinding
#TODO review this

var bfs_parents : Dictionary[Vector2i, Vector2i] = {}

func _setup_grid_overlay() -> void:
	if is_instance_valid(grid_overlay):
		grid_overlay.queue_free()
	grid_overlay = GridOverlay.new()
	grid_overlay.name = "GridOverlay"
	add_child(grid_overlay)
	grid_overlay.cell_clicked.connect(_on_grid_cell_clicked)
	grid_overlay.cell_hovered.connect(_on_grid_cell_hovered)

func _on_grid_cell_clicked(world_coord : Vector2i, cell : CellData) -> void:
	if is_instance_valid(turn_manager):
		turn_manager.handle_cell_click(world_coord, cell)

func _on_grid_cell_hovered(world_coord : Vector2i, cell : CellData) -> void:
	if is_instance_valid(turn_manager):
		turn_manager.handle_cell_hover(world_coord, cell)

# Computes all reachable floor tiles within max_steps across both docked ships
func compute_reachable_cells(start_coord : Vector2i, max_steps : int) -> Dictionary[Vector2i, int]:
	var costs : Dictionary[Vector2i, int] = {}
	bfs_parents.clear()
	if max_steps <= 0:
		return costs

	var frontier : Array[Vector2i] = [start_coord]
	costs[start_coord] = 0

	while not frontier.is_empty():
		var current : Vector2i = frontier.pop_front()
		var current_cost : int = costs[current]
		if current_cost >= max_steps:
			continue

		for dir : Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next_coord : Vector2i = current + dir
			if costs.has(next_coord):
				continue
			var next_cell : CellData = get_world_cell(next_coord)
			if next_cell == null or not next_cell.is_walkable() or next_cell.crew_member != null:
				continue
			costs[next_coord] = current_cost + 1
			bfs_parents[next_coord] = current
			frontier.append(next_coord)

	costs.erase(start_coord) # Exclude origin tile from valid move destinations
	return costs

func build_path_to(start_coord : Vector2i, target_coord : Vector2i) -> Array[Vector2i]:
	var path : Array[Vector2i] = []
	if not bfs_parents.has(target_coord):
		return path
	var step : Vector2i = target_coord
	while step != start_coord and bfs_parents.has(step):
		path.push_front(step)
		step = bfs_parents[step]
	path.push_front(start_coord)
	return path

# Finds the shortest walkable path from start_coord to goal_coord (or an orthogonally adjacent tile
# if goal_coord itself is occupied or non-walkable, such as an Objective console or manned station).
func find_path_towards_target(start_coord : Vector2i, goal_coord : Vector2i, allow_adjacent_goal : bool = true) -> Array[Vector2i]:
	var empty_path : Array[Vector2i] = []
	if start_coord == goal_coord:
		return [start_coord]

	var frontier : Array[Vector2i] = [start_coord]
	var parents : Dictionary[Vector2i, Vector2i] = {start_coord: start_coord}
	var found_dest : Vector2i = WorldModule.INVALID_POS

	while not frontier.is_empty():
		var current : Vector2i = frontier.pop_front()

		if current == goal_coord:
			found_dest = current
			break
		if allow_adjacent_goal:
			var delta : Vector2i = (goal_coord - current).abs()
			if (delta.x + delta.y) == 1:
				found_dest = current
				break

		for dir : Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next_coord : Vector2i = current + dir
			if parents.has(next_coord):
				continue
			var next_cell : CellData = get_world_cell(next_coord)
			if next_cell == null or not next_cell.is_walkable():
				continue
			# Allow stepping onto goal_coord if empty, otherwise skip occupied tiles
			if next_cell.crew_member != null and next_coord != goal_coord:
				continue
			parents[next_coord] = current
			frontier.append(next_coord)

	if found_dest == WorldModule.INVALID_POS:
		return empty_path

	var path : Array[Vector2i] = []
	var step : Vector2i = found_dest
	while step != start_coord:
		path.push_front(step)
		step = parents[step]
	path.push_front(start_coord)
	return path