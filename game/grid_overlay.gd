extends Node2D
class_name GridOverlay

#TODO review this

signal cell_hovered(world_coord : Vector2i, cell_data : CellData)
signal cell_clicked(world_coord : Vector2i, cell_data : CellData)

const TILE_SIZE : float = MatchManager.TILE_SIZE
const HALF_TILE : Vector2 = Vector2(TILE_SIZE * 0.5, TILE_SIZE * 0.5)

const MOVE_FILL_COLOR : Color = Color(0.15, 0.55, 0.95, 0.22)
const MOVE_BORDER_COLOR : Color = Color(0.35, 0.78, 1.0, 0.85)
const ATTACK_FILL_COLOR : Color = Color(0.95, 0.22, 0.22, 0.28)
const ATTACK_BORDER_COLOR : Color = Color(1.0, 0.35, 0.35, 0.9)
const HOVER_COLOR : Color = Color(1.0, 1.0, 1.0, 0.9)
const INVALID_HOVER_COLOR : Color = Color(1.0, 0.3, 0.3, 0.6)
const PATH_COLOR : Color = Color(0.55, 0.92, 1.0, 0.9)
const END_TURN_MOVE_FILL_COLOR : Color = Color(0.95, 0.78, 0.15, 0.22)
const END_TURN_MOVE_BORDER_COLOR : Color = Color(1.0, 0.85, 0.25, 0.9)
const END_TURN_PATH_COLOR : Color = Color(1.0, 0.88, 0.35, 0.95)

var match_manager : MatchManager = null
var hovered_coord : Vector2i = WorldModule.INVALID_POS
var move_ends_turn : bool = false
# Active tactical overlays (keyed/stored in unified world_coords)
var reachable_cells : Dictionary[Vector2i, int] = {} # world_coord -> step cost
var targetable_cells : Dictionary[Vector2i, bool] = {}
var preview_path : Array[Vector2i] = []

func _ready() -> void:
	z_index = 5
	match_manager = get_parent() as MatchManager

func _unhandled_input(event : InputEvent) -> void:
	if not visible or not is_instance_valid(match_manager):
		return

	if event is InputEventMouseMotion:
		var new_coord : Vector2i = match_manager.local_pos_to_world(get_local_mouse_position())
		if new_coord != hovered_coord:
			hovered_coord = new_coord
			var cell : CellData = match_manager.get_world_cell(hovered_coord)
			cell_hovered.emit(hovered_coord, cell)
			queue_redraw()

	elif event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var cell : CellData = match_manager.get_world_cell(hovered_coord)
			#if cell != null:
			cell_clicked.emit(hovered_coord, cell)
			get_viewport().set_input_as_handled()
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			SignalBus.request_zoom.emit(false)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			SignalBus.request_zoom.emit(true)




# ==============================================================================
# PUBLIC API FOR TURN MANAGER / HUD
# ==============================================================================

#func set_move_range(cells_with_cost : Dictionary[Vector2i, int]) -> void:
func set_move_range(cells_with_cost : Dictionary[Vector2i, int], ends_turn : bool = false) -> void:
	reachable_cells = cells_with_cost
	move_ends_turn = ends_turn
	queue_redraw()
func set_targetable_cells(coords_list : Array[Vector2i]) -> void:
	targetable_cells.clear()
	for c : Vector2i in coords_list:
		targetable_cells[c] = true
	queue_redraw()

func set_preview_path(path : Array[Vector2i]) -> void:
	preview_path = path
	queue_redraw()

func clear_overlays() -> void:
	reachable_cells.clear()
	targetable_cells.clear()
	preview_path.clear()
	queue_redraw()

# ==============================================================================
# RENDERING (Single Batched Draw Pass)
# ==============================================================================

func _draw() -> void:
	if not is_instance_valid(match_manager):
		return

	# 1. Draw XCOM-style movement range fill + outer perimeter outline
	var fill_col : Color = END_TURN_MOVE_FILL_COLOR if move_ends_turn else MOVE_FILL_COLOR
	var border_col : Color = END_TURN_MOVE_BORDER_COLOR if move_ends_turn else MOVE_BORDER_COLOR
	for coord : Vector2i in reachable_cells:
		var rect : Rect2 = _get_tile_rect(coord)
		draw_rect(rect, fill_col, true)
		_draw_perimeter_edges(coord, rect, reachable_cells, border_col, 2.0)

	# 2. Draw attack / interactable target cells
	for coord : Vector2i in targetable_cells:
		var rect : Rect2 = _get_tile_rect(coord)
		draw_rect(rect, ATTACK_FILL_COLOR, true)
		draw_rect(rect.grow(-3.0), ATTACK_BORDER_COLOR, false, 2.0)
		
	# 3. Draw breadcrumb movement path preview
	if preview_path.size() >= 2:
		var points := PackedVector2Array()
		for coord : Vector2i in preview_path:
			points.append(match_manager.world_to_local_pos(coord))
		draw_polyline(points, PATH_COLOR, 3.0, true)
		draw_circle(points[points.size() - 1], 6.0, PATH_COLOR)

	# 4. Draw crisp corner brackets on hovered valid ship tile
	var hovered_cell : CellData = match_manager.get_world_cell(hovered_coord)
	if hovered_cell != null and hovered_cell.structure_type != CellData.StructureType.EMPTY:
		var rect : Rect2 = _get_tile_rect(hovered_coord)
		var bracket_color : Color = HOVER_COLOR if hovered_cell.is_walkable()  else INVALID_HOVER_COLOR #and not hovered_cell.has_living_crew()
		_draw_corner_reticle(rect.grow(-2.0), bracket_color, 12.0, 2.5)
	
	# 5. Draw contextual cover shields on hovered move destination or valid SHOOT targets
	_draw_contextual_cover_shields()


func _get_tile_rect(world_coord : Vector2i) -> Rect2:
	# world_to_local_pos() returns tile center via map_to_local(), so offset by HALF_TILE
	var top_left : Vector2 = match_manager.world_to_local_pos(world_coord) - HALF_TILE
	return Rect2(top_left, Vector2(TILE_SIZE, TILE_SIZE))

# Draws borders only on edges adjacent to tiles outside the highlighted set
func _draw_perimeter_edges(coord : Vector2i, rect : Rect2, active_set : Dictionary, color : Color, width : float) -> void:
	var tl : Vector2 = rect.position
	var tr : Vector2 = rect.position + Vector2(rect.size.x, 0.0)
	var bl : Vector2 = rect.position + Vector2(0.0, rect.size.y)
	var br : Vector2 = rect.end

	if not active_set.has(coord + Vector2i.UP):
		draw_line(tl, tr, color, width)
	if not active_set.has(coord + Vector2i.DOWN):
		draw_line(bl, br, color, width)
	if not active_set.has(coord + Vector2i.LEFT):
		draw_line(tl, bl, color, width)
	if not active_set.has(coord + Vector2i.RIGHT):
		draw_line(tr, br, color, width)

func _draw_corner_reticle(rect : Rect2, color : Color, arm_len : float, width : float) -> void:
	var tl : Vector2 = rect.position
	var tr : Vector2 = rect.position + Vector2(rect.size.x, 0.0)
	var bl : Vector2 = rect.position + Vector2(0.0, rect.size.y)
	var br : Vector2 = rect.end

	draw_polyline(PackedVector2Array([tl + Vector2(0, arm_len), tl, tl + Vector2(arm_len, 0)]), color, width)
	draw_polyline(PackedVector2Array([tr + Vector2(-arm_len, 0), tr, tr + Vector2(0, arm_len)]), color, width)
	draw_polyline(PackedVector2Array([bl + Vector2(0, -arm_len), bl, bl + Vector2(arm_len, 0)]), color, width)
	draw_polyline(PackedVector2Array([br + Vector2(-arm_len, 0), br, br + Vector2(0, -arm_len)]), color, width)

func _draw_contextual_cover_shields() -> void:
	if not is_instance_valid(match_manager) or not is_instance_valid(match_manager.turn_manager):
		return

	var tm : TurnManager = match_manager.turn_manager
	var active_crew : CrewData = tm.selected_crew
	if not is_instance_valid(active_crew) or active_crew.current_cell == null:
		return

	var focus_coords : Array[Vector2i] = []
	if tm.primed_action == CrewData.ActionType.MOVE and reachable_cells.has(hovered_coord):
		focus_coords.append(hovered_coord)
	elif tm.primed_action == CrewData.ActionType.SHOOT:
		for t_coord : Vector2i in targetable_cells.keys():
			focus_coords.append(t_coord)

	for coord : Vector2i in focus_coords:
		var center : Vector2 = match_manager.world_to_local_pos(coord)
		for dir : Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var adj_cell : CellData = match_manager.get_world_cell(coord + dir)
			if adj_cell == null:
				continue
			var is_full : bool = adj_cell.structure_type in [CellData.StructureType.HIGH_COVER, CellData.StructureType.WALL]
			var is_half : bool = adj_cell.structure_type == CellData.StructureType.LOW_COVER
			if not is_full and not is_half:
				continue

			var edge_pos : Vector2 = center + Vector2(dir) * (HALF_TILE.x - 5.0)
			_draw_shield_badge(edge_pos, is_full)


func _draw_shield_badge(pos : Vector2, full_cover : bool) -> void:
	var r : float = 5.5
	var pts := PackedVector2Array([
		pos + Vector2(-r, -r * 0.8),
		pos + Vector2(r, -r * 0.8),
		pos + Vector2(r, r * 0.1),
		pos + Vector2(0.0, r),
		pos + Vector2(-r, r * 0.1),
	])
	var col := Color(0.35, 0.85, 1.0, 0.95) if full_cover else Color(1.0, 0.82, 0.3, 0.95)
	if full_cover:
		draw_colored_polygon(pts, col)
	else:
		draw_polyline(pts + PackedVector2Array([pts[0]]), col, 1.8)
		# Half-fill lower triangle for half cover
		draw_colored_polygon(PackedVector2Array([pts[2], pts[3], pts[4]]), col)