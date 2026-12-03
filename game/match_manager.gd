extends Node2D
class_name MatchManager

const BLUE_SHIP_SCENE : PackedScene = preload("res://map/map_blue_ship.tscn")
const GREEN_SHIP_SCENE : PackedScene = preload("res://map/map_green_ship.tscn")
const PAWN_SCENE : PackedScene = preload("res://actor/pawn.tscn")
const SPACE_BACKDROP_SCENE : PackedScene = preload("res://game/space_backdrop.tscn")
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
var input_manager : InputManager = null

var own_crew : Array[CrewData] = []
var other_crew : Array[CrewData] = []
var own_ship : ShipData = null
var other_ship : ShipData = null

var own_ship_map_instance : Map = null
var other_ship_map_instance : TileMapLayer = null
var docking_offset : Vector2i = Vector2i.ZERO
var grid_overlay : GridOverlay = null

var crew_pawn_lookup : Dictionary[CrewData, Pawn] = {}
var world_cell_lookup : Dictionary[Vector2i, CellData] = {}

var current_match_state : MatchState = MatchState.NONE

var space_parallax : SpaceParallax = null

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
	if is_instance_valid(input_manager):
		input_manager.queue_free()
		input_manager = null
	input_manager = InputManager.new()
	add_child(input_manager)
	input_manager.name = "InputManager"
	input_manager.initialize(self, phase_manager, turn_manager)
	#if is_instance_valid(space_backdrop):
	#	space_backdrop.queue_free()
	#space_backdrop = SPACE_BACKDROP_SCENE.instantiate()
#
	#add_child(space_backdrop)
	#space_backdrop.name = "SpaceBackDrop"
		#space_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)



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
			reset_match_state()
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
			space_parallax = own_ship_map_instance.space_parallax
			_rebuild_world_cell_map(false)
			_spawn_pawns(own_crew, true)
			_on_request_system_state(PhaseManager.SystemState.GENERATOR)
			if is_instance_valid(turn_manager):
				turn_manager.loot_pool.clear()
				turn_manager.fallen_crew_names.clear()
			_setup_grid_overlay()
			if is_instance_valid(turn_manager):
				turn_manager.auto_select_unrestrained_crew()


		MatchState.BOARDING_PHASE:	
			
			other_ship_map_instance = GREEN_SHIP_SCENE.instantiate()
			add_child(other_ship_map_instance)
			other_ship_map_instance.name = "OtherShipMap"
			#other_ship_map_instance.initialize(other_ship)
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
	if is_instance_valid(own_ship_map_instance):
		own_ship_map_instance._on_match_state_changed(current_match_state)
	await get_tree().create_timer(0.2).timeout
	SignalBus.bind_turn_manager.emit(turn_manager)
	# generator_cell : CellData = own_ship.get_cell_of_type(CellData.CellType.GENERATOR_STATION)
	#if is_instance_valid(generator_cell) and is_instance_valid(generator_cell.crew_member):
	#	SignalBus.select_crew.emit(generator_cell.crew_member)

func _on_request_system_state(state : PhaseManager.SystemState) -> void:
	phase_manager._on_request_system_state(state)

func _spawn_pawns(roster : Array[CrewData], is_blue : bool) -> void:
	for crew : CrewData in roster:
		if not is_instance_valid(crew) or crew.current_cell == null or crew_pawn_lookup.has(crew):
			continue
		var is_dead : bool = crew.current_state == CrewData.CrewState.DEAD
		if is_dead and is_blue:
			continue
		
		var pawn : Pawn = PAWN_SCENE.instantiate() as Pawn
		add_child(pawn)
		pawn.initialize(crew)
		pawn.blue_team = is_blue
		pawn.z_index = 3
		pawn.position = world_to_local_pos(crew.current_cell.world_coords)
		pawn.name_label.text = crew.crew_name
		crew_pawn_lookup[crew] = pawn
		pawn.set_weapon(crew.current_item)
		
		if is_dead:
			pawn.die()
		else:
			_register_crew_lifecycle(crew)
			set_pawn_seated(true, pawn, crew.current_cell)

func _register_crew_lifecycle(crew : CrewData) -> void:
	var _err : Error = crew.died.connect(refresh_all_line_of_sight) as Error

#func _get_random_walkable_cell(ship : ShipData) -> CellData:
#	var candidates : Array[CellData] = []
#	for cell : CellData in ship.cells:
#		if cell.is_walkable() and cell.crew_member == null:
#			candidates.append(cell)
#	return candidates.pick_random() if not candidates.is_empty() else null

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

func has_line_of_sight(from_coord : Vector2i, to_coord : Vector2i, allow_target_peek : bool = false) -> bool:
	var origin_candidates : Array[Vector2i] = _get_corner_peek_coords(from_coord)
	var target_candidates : Array[Vector2i] = [to_coord]
	if allow_target_peek:
		target_candidates = _get_corner_peek_coords(to_coord)

	for origin : Vector2i in origin_candidates:
		for target : Vector2i in target_candidates:
			if _has_direct_los(origin, target):
				return true
	return false


# Returns `coord` plus any walkable cardinal neighbor if `coord` is hugging a wall/high-cover corner.
func _get_corner_peek_coords(coord : Vector2i) -> Array[Vector2i]:
	var coords : Array[Vector2i] = [coord]
	var hugs_cover : bool = false
	var walkable_neighbors : Array[Vector2i] = []

	for dir : Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var adj_coord : Vector2i = coord + dir
		var adj_cell : CellData = get_world_cell(adj_coord)
		if adj_cell == null:
			continue
		if adj_cell.blocks_los():
			hugs_cover = true
		elif adj_cell.is_walkable():
			walkable_neighbors.append(adj_coord)

	if hugs_cover:
		coords.append_array(walkable_neighbors)
	return coords


# Symmetric grid raycast (Bresenham) checking intermediate tiles for WALL / HIGH_COVER
func _has_direct_los(from_coord : Vector2i, to_coord : Vector2i) -> bool:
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
			if cell == null or cell.blocks_los():
				return false

		if x0 == x1 and y0 == y1:
			break

		var e2 : int = 2 * err
		# Prevent diagonal rays from squeezing between two touching diagonal walls
		if e2 > -dy and e2 < dx:
			var step_x_cell : CellData = get_world_cell(Vector2i(x0 + sx, y0))
			var step_y_cell : CellData = get_world_cell(Vector2i(x0, y0 + sy))
			if (step_x_cell == null or step_x_cell.blocks_los()) and (step_y_cell == null or step_y_cell.blocks_los()):
				return false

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
	if is_instance_valid(input_manager):
		input_manager.bind_grid_overlay(grid_overlay)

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

func get_peek_world_coord(from_coord : Vector2i, to_coord : Vector2i) -> Vector2i:
	for origin : Vector2i in _get_corner_peek_coords(from_coord):
		for target : Vector2i in _get_corner_peek_coords(to_coord):
			if _has_direct_los(origin, target):
				return origin
	return from_coord

# Add to MatchManager.gd

func spawn_shot_vfx(from_global : Vector2, to_global : Vector2, did_hit : bool) -> void:
	var dir : Vector2 = (to_global - from_global).normalized()
	var end_pos : Vector2 = to_global if did_hit else (to_global + dir * 28.0 + Vector2(randf_range(-14.0, 14.0), randf_range(-14.0, 14.0)))

	# 1. Tracer streak
	var tracer := Line2D.new()
	tracer.width = 2.5
	tracer.default_color = Color(1.0, 0.92, 0.45, 1.0)
	tracer.z_index = 20
	var tail_pos : Vector2 = from_global.lerp(end_pos, 0.65)
	tracer.points = PackedVector2Array([from_global, tail_pos])
	add_child(tracer)

	var tween : Tween = create_tween()
	tween.tween_method(func(t : float) -> void:
		if is_instance_valid(tracer):
			var head : Vector2 = from_global.lerp(end_pos, t)
			var tail : Vector2 = from_global.lerp(end_pos, maxf(0.0, t - 0.35))
			tracer.points = PackedVector2Array([tail, head])
	, 0.0, 1.0, 0.08)
	tween.tween_callback(func() -> void:
		if is_instance_valid(tracer):
			tracer.queue_free()
		_spawn_impact_burst(end_pos, did_hit)
	)

func _spawn_impact_burst(pos : Vector2, did_hit : bool) -> void:
	var spark_color : Color = Color(1.0, 0.35, 0.15, 1.0) if did_hit else Color(0.75, 0.85, 1.0, 0.9)
	var count : int = 7 if did_hit else 4
	for i : int in range(count):
		var spark := Line2D.new()
		spark.width = 2.0
		spark.default_color = spark_color
		spark.z_index = 21
		var angle : float = (TAU / float(count)) * float(i) + randf_range(-0.3, 0.3)
		var ray : Vector2 = Vector2.from_angle(angle) * randf_range(10.0, 22.0)
		spark.points = PackedVector2Array([pos, pos + ray * 0.25])
		add_child(spark)

		var t : Tween = create_tween()
		t.set_parallel(true)
		t.tween_method(func(p : float) -> void:
			if is_instance_valid(spark):
				spark.points = PackedVector2Array([pos + ray * (p * 0.4), pos + ray * p])
		, 0.1, 1.0, 0.16)
		t.tween_property(spark, "modulate:a", 0.0, 0.16)
		t.chain().tween_callback(spark.queue_free)

#var _camera_tween : Tween = null

func focus_camera_on_world_pos(pos_a : Vector2, pos_b : Vector2 = Vector2.INF, duration : float = 0.22) -> void:
	if not is_instance_valid(own_ship_map_instance):
		return
	await get_tree().create_timer(0.1).timeout
	var target_global : Vector2 = pos_a if pos_b == Vector2.INF else pos_a.lerp(pos_b, 0.5)
	var target_local : Vector2 = own_ship_map_instance.to_local(target_global)
	own_ship_map_instance.reposition_camera(target_local)

	if not is_instance_valid(own_ship_map_instance) or not is_instance_valid(own_ship_map_instance.camera_2d):
		return
	var camera : Camera2D = own_ship_map_instance.camera_2d
	var target_pos : Vector2 = pos_a if pos_b == Vector2.INF else pos_a.lerp(pos_b, 0.3)
	#if is_instance_valid(_camera_tween):
	#	_camera_tween.kill()
	camera.position = target_pos

func _get_ship_weapon_origin(ship : ShipData) -> Vector2:
	for cell : CellData in ship.cells:
		if cell.cell_type == CellData.CellType.WEAPONS_STATION:
			return world_to_local_pos(cell.world_coords)
	if not ship.cells.is_empty():
		return world_to_local_pos(ship.cells[0].world_coords)
	return Vector2.ZERO

	
func spawn_ship_weapon_vfx(
	weapon_type : ShipData.ShipWeaponType,
	from_player : bool,
	target_cell : CellData,
	did_hit : bool
) -> void:
	if not is_instance_valid(own_ship):
		return

	var player_origin : Vector2 = _get_ship_weapon_origin(own_ship)
	var enemy_origin : Vector2 = get_enemy_offscreen_world_pos(48.0)

	var start_pos : Vector2 = player_origin if from_player else enemy_origin
	var end_pos : Vector2 = enemy_origin

	if not from_player:
		if target_cell != null:
			end_pos = world_to_local_pos(target_cell.world_coords)
		else:
			end_pos = player_origin + Vector2(randf_range(-48.0, 48.0), randf_range(-48.0, 48.0))

	if not did_hit:
		var miss_dir : Vector2 = (end_pos - start_pos).normalized().rotated(PI * 0.5)
		end_pos += miss_dir * randf_range(55.0, 110.0) * (-1.0 if randf() < 0.5 else 1.0)

	match weapon_type:
		ShipData.ShipWeaponType.PDC:
			await _spawn_ship_pdc_burst(start_pos, end_pos, did_hit)
		ShipData.ShipWeaponType.RAILGUN:
			await _spawn_ship_railgun_slug(start_pos, end_pos, did_hit)
		ShipData.ShipWeaponType.TORPEDO:
			await _spawn_ship_torpedo(start_pos, end_pos, did_hit)



func _spawn_ship_pdc_burst(from_pos : Vector2, to_pos : Vector2, did_hit : bool) -> void:
	SignalBus.request_sfx.emit(GameManager.SFXType.PDC_LONG)
	for i : int in range(6):
		var spread := Vector2(randf_range(-14.0, 14.0), randf_range(-14.0, 14.0))
		spawn_shot_vfx(from_pos + spread * 0.4, to_pos + spread, did_hit and i % 2 == 0)
		await get_tree().create_timer(0.05).timeout
	await get_tree().create_timer(0.08).timeout


func _spawn_ship_railgun_slug(from_pos : Vector2, to_pos : Vector2, did_hit : bool) -> void:
	SignalBus.request_sfx.emit(GameManager.SFXType.SYMBOL_CRASH_1)
	var beam := Line2D.new()
	beam.width = 5.0
	beam.default_color = Color(0.45, 0.92, 1.0, 1.0)
	beam.z_as_relative = false
	beam.z_index = 100
	beam.points = PackedVector2Array([from_pos, to_pos])
	add_child(beam)

	var tween : Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(beam, "width", 0.5, 0.24)
	tween.tween_property(beam, "modulate:a", 0.0, 0.24)
	tween.chain().tween_callback(beam.queue_free)

	if did_hit:
		SignalBus.request_sfx.emit(GameManager.SFXType.EXPLOSION)
		_spawn_impact_burst(to_pos, true)
	await get_tree().create_timer(0.22).timeout


func _spawn_ship_torpedo(from_pos : Vector2, to_pos : Vector2, did_hit : bool) -> void:
	SignalBus.request_sfx.emit(GameManager.SFXType.MISSILE)
	var missile := Line2D.new()
	missile.width = 4.0
	missile.default_color = Color(1.0, 0.65, 0.2, 1.0)
	missile.z_as_relative = false
	missile.z_index = 100
	missile.points = PackedVector2Array([from_pos, from_pos])
	add_child(missile)

	var tween : Tween = create_tween()
	tween.tween_method(func(t : float) -> void:
		if is_instance_valid(missile):
			var head : Vector2 = from_pos.lerp(to_pos, t)
			var tail : Vector2 = from_pos.lerp(to_pos, maxf(0.0, t - 0.18))
			missile.points = PackedVector2Array([tail, head])
	, 0.0, 1.0, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	await tween.finished
	if is_instance_valid(missile):
		missile.queue_free()
	if did_hit:
		SignalBus.request_sfx.emit(GameManager.SFXType.EXPLOSION)
		_spawn_impact_burst(to_pos, true)
		_spawn_impact_burst(to_pos + Vector2(12, -10), true)

func get_adjacent_cells(coord : Vector2i) -> Array[CellData]:
	var neighbors : Array[CellData] = []
	for dir : Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var cell : CellData = get_world_cell(coord + dir)
		if cell != null:
			neighbors.append(cell)
	return neighbors

func get_enemy_offscreen_world_pos(margin_px : float = 48.0) -> Vector2:
	var player_origin : Vector2 = _get_ship_weapon_origin(own_ship) if is_instance_valid(own_ship) else Vector2.ZERO
	var bearing : float = phase_manager.enemy_bearing_rad if is_instance_valid(phase_manager) else -PI * 0.5
	var dir : Vector2 = Vector2.from_angle(bearing)

	if not is_instance_valid(own_ship_map_instance) or not is_instance_valid(own_ship_map_instance.camera_2d):
		return player_origin + dir * 360.0

	var view_size : Vector2 = get_viewport_rect().size / own_ship_map_instance.camera_2d.zoom
	var cam_center : Vector2 = own_ship_map_instance.camera_2d.get_screen_center_position()
	var half_extents : Vector2 = (view_size * 0.5) + Vector2(margin_px, margin_px)

	# Ray-box intersection from cam_center along `dir` to the viewport perimeter
	var tx : float = absf(half_extents.x / dir.x) if absf(dir.x) > 0.0001 else INF
	var ty : float = absf(half_extents.y / dir.y) if absf(dir.y) > 0.0001 else INF
	return cam_center + dir * minf(tx, ty)

# recycle
#
#
#func _spawn_ship_pdc_burst(from_pos : Vector2, to_pos : Vector2, did_hit : bool) -> void:
#	SignalBus.request_sfx.emit(GameManager.SFXType.PDC_LONG)
#	for i : int in range(6):
#		var spread := Vector2(randf_range(-18.0, 18.0), randf_range(-18.0, 18.0))
#		spawn_shot_vfx(from_pos + spread * 0.4, to_pos + spread, did_hit and i % 2 == 0)
#		await get_tree().create_timer(0.05).timeout
#
#
#func _spawn_ship_railgun_slug(from_pos : Vector2, to_pos : Vector2, did_hit : bool) -> void:
#	SignalBus.request_sfx.emit(GameManager.SFXType.SYMBOL_CRASH_1)
#	var beam := Line2D.new()
#	beam.width = 5.0
#	beam.default_color = Color(0.45, 0.92, 1.0, 1.0)
#	beam.z_index = 25
#	beam.points = PackedVector2Array([from_pos, to_pos])
#	add_child(beam)
#
#	var tween : Tween = create_tween()
#	tween.set_parallel(true)
#	tween.tween_property(beam, "width", 0.5, 0.24)
#	tween.tween_property(beam, "modulate:a", 0.0, 0.24)
#	tween.chain().tween_callback(beam.queue_free)
#
#	if did_hit:
#		SignalBus.request_sfx.emit(GameManager.SFXType.EXPLOSION)
#		_spawn_impact_burst(to_pos, true)
#
#
#func _spawn_ship_torpedo(from_pos : Vector2, to_pos : Vector2, did_hit : bool) -> void:
#	SignalBus.request_sfx.emit(GameManager.SFXType.MISSILE)
#	var missile := Line2D.new()
#	missile.width = 4.0
#	missile.default_color = Color(1.0, 0.65, 0.2, 1.0)
#	missile.z_index = 24
#	missile.points = PackedVector2Array([from_pos, from_pos])
#	add_child(missile)
#
#	var tween : Tween = create_tween()
#	tween.tween_method(func(t : float) -> void:
#		if is_instance_valid(missile):
#			var head : Vector2 = from_pos.lerp(to_pos, t)
#			var tail : Vector2 = from_pos.lerp(to_pos, maxf(0.0, t - 0.18))
#			missile.points = PackedVector2Array([tail, head])
#	, 0.0, 1.0, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
#
#	tween.tween_callback(func() -> void:
#		if is_instance_valid(missile):
#			missile.queue_free()
#		if did_hit:
#			SignalBus.request_sfx.emit(GameManager.SFXType.EXPLOSION)
#			_spawn_impact_burst(to_pos, true)
#			_spawn_impact_burst(to_pos + Vector2(12, -10), true))
	#_camera_tween = create_tween()
	#_camera_tween.tween_property(camera, "global_position", target_pos, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

#func cancel_camera_focus() -> void:
#	if is_instance_valid(_camera_tween):
#		_camera_tween.kill()

# Add to MatchManager.gd

#func spawn_ship_weapon_vfx(
#	weapon_type : ShipData.ShipWeaponType,
#	from_player : bool,
#	target_cell : CellData,
#	did_hit : bool
#) -> void:
#	if not is_instance_valid(own_ship):
#		return
#
#	# Resolve origin on own_ship's Weapons Station (or ship center)
#	var player_origin : Vector2 = _get_ship_weapon_origin(own_ship)
#	# Enemy ship sits off-screen above the player's ship during System Phase
#	var enemy_origin : Vector2 = player_origin + Vector2(randf_range(-180.0, 180.0), -650.0)
#
#	var start_pos : Vector2 = player_origin if from_player else enemy_origin
#	var end_pos : Vector2 = enemy_origin
#
#	if not from_player:
#		if target_cell != null:
#			end_pos = world_to_local_pos(target_cell.world_coords)
#		else:
#			end_pos = player_origin + Vector2(randf_range(-96.0, 96.0), randf_range(-96.0, 96.0))
#
#	if not did_hit:
#		var miss_dir : Vector2 = (end_pos - start_pos).normalized().rotated(PI * 0.5)
#		end_pos += miss_dir * randf_range(75.0, 140.0) * (-1.0 if randf() < 0.5 else 1.0)
#
#	match weapon_type:
#		ShipData.ShipWeaponType.PDC:
#			_spawn_ship_pdc_burst(start_pos, end_pos, did_hit)
#		ShipData.ShipWeaponType.RAILGUN:
#			_spawn_ship_railgun_slug(start_pos, end_pos, did_hit)
#		ShipData.ShipWeaponType.TORPEDO:
#			_spawn_ship_torpedo(start_pos, end_pos, did_hit)
#
#
