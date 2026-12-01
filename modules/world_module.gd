extends RefCounted
class_name WorldModule

const DIRECTIONS = [
	Vector2i(0,-1),
	Vector2i(1,-1),
	Vector2i(1,0),
	Vector2i(1,1),
	Vector2i(0,1),
	Vector2i(-1,1),
	Vector2i(-1,0),
	Vector2i(-1,-1),
]
const CARDINALS : Array[Vector2i] = [
	Vector2i(-1, 0), #W .LEFT
	Vector2i(1, 0), #E .RIGHT
	Vector2i(0, -1), #N .UP
	Vector2i(0, 1) #S .DOWN
]

## Directional bits
const E : int = 1 << 0
const S : int = 1 << 1
const N : int = 1 << 2
const W : int = 1 << 3

const BIT_TO_DIR : Dictionary[int, Array] = {
	E: [Vector2i(1, 0)],
	S: [Vector2i(0, 1)],
	N: [Vector2i(0, -1)],
	W: [Vector2i(-1, 0)],
	E | W: [Vector2i(1, 0), Vector2i(-1, 0)],
	N | S: [Vector2i(0, -1), Vector2i(0, 1)],
	E | S: [Vector2i(1, 0), Vector2i(0, 1)],
	E | N: [Vector2i(1, 0), Vector2i(0, -1)],
	S | W: [Vector2i(0, 1), Vector2i(-1, 0)],
	N | W: [Vector2i(0, -1), Vector2i(-1, 0)],
	E | S | W: [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)],
	E | N | W: [Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0)],
	E | N | S: [Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)],
	N | S | W: [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0)],
	E | S | N | W: [Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0)],
}

const INVALID_POS : Vector2i = Vector2i(-1000, -1000)
const INVALID_POS_V2 : Vector2 = Vector2(-1000.0, -1000.0)

const GROUND_TILE_SIZE : Vector2 = Vector2(680.0, 390.0)
const GROUND_WIDTH : float = GROUND_TILE_SIZE.x
const GROUND_HALF_WIDTH : float = GROUND_WIDTH * 0.5
const GROUND_HEIGHT : float = GROUND_TILE_SIZE.y
const GROUND_HALF_HEIGHT : float = GROUND_HEIGHT * 0.5
const CHUNK_RADIUS : int = 5
const CHUNK_DIAMETER : int = CHUNK_RADIUS * 2 + 1
const GROUND_TILES_PER_CHUNK : int = CHUNK_DIAMETER * CHUNK_DIAMETER


static func get_square_radius_Eighbors(center: Vector2i, radius : int = 1) -> Array[Vector2i]:
	var result : Array[Vector2i] = []
	var total_size : int = (radius * 2 + 1) * (radius * 2 + 1)
	result.resize(total_size)
	var i : int = 0
	for x in range(-radius, radius + 1):
		for y in range(-radius, radius + 1):
			#result.append(center + Vector2i(x, y))
			result[i] = center + Vector2i(x, y)
			i += 1
	return result

static func get_ring_of_Eighbors(center: Vector2i, radius : int = 1) -> Array[Vector2i]:
	var result : Array[Vector2i] = []
	if radius <= 0:
		return result
	var total_size : int = (radius * 8)
	result.resize(total_size)
	var i : int = 0
	for x in range(-radius, radius + 1):
		for y in range(-radius, radius + 1):
			if abs(x) == radius or abs(y) == radius:
				result[i] = center + Vector2i(x, y)
				i += 1
	return result

static func world_pos_to_ground_tile(world_pos: Vector2) -> Vector2i:
	var pixels_x : float = (world_pos.x - GROUND_HALF_WIDTH)  / GROUND_HALF_WIDTH
	var pixels_y : float = (world_pos.y - GROUND_HALF_HEIGHT) / GROUND_HALF_HEIGHT
	var ground_tile : Vector2i = Vector2i(
		roundi((pixels_x - pixels_y) * 0.5),
		roundi((pixels_x + pixels_y) * 0.5)
	)
	return ground_tile

# Not working
#static func world_pos_to_highway_tile(world_pos: Vector2) -> Vector2i:
#	var pixels_x : float = (world_pos.x - HIGHWAY_HALF_WIDTH) / HIGHWAY_HALF_WIDTH
#	var pixels_y : float = (world_pos.y - HIGHWAY_HALF_HEIGHT) / HIGHWAY_HALF_HEIGHT
#	var highway_tile : Vector2i = Vector2i(
#		floori((pixels_x - pixels_y) * 0.5),
#		floori((pixels_x + pixels_y) * 0.5)
#	)
#	return highway_tile

static func world_pos_to_chunk_coord(world_pos: Vector2) -> Vector2i:
	var ground_tile : Vector2i = world_pos_to_ground_tile(world_pos)
	var chunk_coord : Vector2i = ground_tile_to_chunk_coord(ground_tile)
	return chunk_coord

static func ground_tile_to_world_pos(ground_tile: Vector2i) -> Vector2:
	#return Vector2(
	#	(ground_tile.x - ground_tile.y) * GROUND_HALF_WIDTH + GROUND_HALF_WIDTH,
	#	(ground_tile.x + ground_tile.y) * GROUND_HALF_HEIGHT + GROUND_HALF_HEIGHT
	#)
	var world_pos : Vector2 = Vector2(
		(ground_tile.x + ground_tile.y + 1) * (GROUND_HALF_WIDTH),
		(ground_tile.y - ground_tile.x + 1) * (GROUND_HALF_HEIGHT)
	)
	return world_pos

static func ground_tile_to_highway_tile(ground_tile: Vector2i) -> Vector2i:
	var highway_tile : Vector2i = Vector2i(
		(floori(ground_tile.x * 0.5)),
		(floori((ground_tile.y - 1) * 0.5))
	)
	return highway_tile

static func ground_tile_to_chunk_coord(ground_tile: Vector2i) -> Vector2i:
	var chunk_coord : Vector2i = Vector2i(
		floori(ground_tile.x / float(CHUNK_DIAMETER)),
		floori(ground_tile.y / float(CHUNK_DIAMETER))
	)
	if OS.is_debug_build():
		var all_tiles : Array[Vector2i] = get_all_chunk_ground_tiles(chunk_coord)
		if not all_tiles.has(ground_tile):
			printerr("ground_tile_to_chunk_coord: ground_tile not found in chunk: ", chunk_coord, ", tile: ", ground_tile, ", all_tiles: ", all_tiles)
	return chunk_coord

static func highway_tile_to_world_pos(highway_tile: Vector2i) -> Vector2:
	var ground_tile : Vector2i = highway_tile_to_ground_tile(highway_tile)
	var world_pos : Vector2 = ground_tile_to_world_pos(ground_tile)
	#var world_pos : Vector2 = Vector2(
	#	(highway_tile.x + highway_tile.y + 1) * (HIGHWAY_HALF_WIDTH),
	#	(highway_tile.y - highway_tile.x + 1) * (HIGHWAY_HALF_HEIGHT)
	#)
	return world_pos

static func highway_tile_to_ground_tile(highway_tile: Vector2i) -> Vector2i:
	var ground_tile : Vector2i = Vector2i(
		highway_tile.x * 2,
		highway_tile.y * 2
	)
	return ground_tile + Vector2i(0, 1)

static func get_highway_ground_tiles(highway_tile: Vector2i) -> Array[Vector2i]:
	var ground_tile : Vector2i = highway_tile_to_ground_tile(highway_tile)

	return [
		ground_tile, #origin #(0,1)
		ground_tile + Vector2i(-1,0), #southwest (-1, 1)
		ground_tile + Vector2i(0,1), #southeast (0,2)
		ground_tile + Vector2i(-1,1), #south (-1, 2)
	]

static func highway_tile_to_chunk_coord(highway_tile: Vector2i) -> Vector2i:
	var ground_tile : Vector2i = highway_tile_to_ground_tile(highway_tile)
	var chunk_coord : Vector2i = ground_tile_to_chunk_coord(ground_tile)
	return chunk_coord

static func chunk_coord_to_center_world_pos(chunk_coord: Vector2i) -> Vector2:
	var center_ground_tile : Vector2i = chunk_coord_to_center_ground_tile(chunk_coord)
	var world_pos : Vector2 = ground_tile_to_world_pos(center_ground_tile)
	return world_pos

static func chunk_coord_to_center_ground_tile(chunk_coord: Vector2i) -> Vector2i:
	var center_ground_tile : Vector2i = Vector2i(
		chunk_coord.x * CHUNK_DIAMETER + CHUNK_RADIUS,
		chunk_coord.y * CHUNK_DIAMETER + CHUNK_RADIUS
	)
	return center_ground_tile

static func chunk_coord_to_center_highway_tile(chunk_coord: Vector2i) -> Vector2i:
	var center_ground_tile : Vector2i = chunk_coord_to_center_ground_tile(chunk_coord)
	var center_highway_tile : Vector2i = ground_tile_to_highway_tile(center_ground_tile)
	return center_highway_tile

static func get_all_chunk_ground_tiles(chunk_coord: Vector2i, padding : int = 0) -> Array[Vector2i]:
	var center_ground_tile : Vector2i = chunk_coord_to_center_ground_tile(chunk_coord)
	var ground_tiles : Array[Vector2i] = get_square_radius_Eighbors(center_ground_tile, CHUNK_RADIUS + padding)
	return ground_tiles



static func get_all_chunk_highway_tiles(chunk_coord: Vector2i, padding : int = 0) -> Array[Vector2i]:
	var center_highway_tile : Vector2i = chunk_coord_to_center_highway_tile(chunk_coord)
	var highway_tiles : Array[Vector2i] = get_square_radius_Eighbors(center_highway_tile, ceili(CHUNK_RADIUS * 0.5) + padding)
	return highway_tiles

static func is_ground_tile_in_chunk(tile: Vector2i, chunk: Vector2i) -> bool:
	var min_x = chunk.x * CHUNK_DIAMETER
	var max_x = min_x + CHUNK_DIAMETER - 1

	var min_y = chunk.y * CHUNK_DIAMETER
	var max_y = min_y + CHUNK_DIAMETER - 1
	#if OS.is_debug_build():
	#	print("tile ", tile, " is not in chunk ", chunk)
	return (
		tile.x >= min_x and tile.x <= max_x and
		tile.y >= min_y and tile.y <= max_y
	)

static func _direction_bit(dir:Vector2i) -> int:
	match dir:
		Vector2i(1,0):
			return E
		Vector2i(-1,0):
			return W
		Vector2i(0,1):
			return S
		Vector2i(0,-1):
			return N

	return 0

static func _update_masks(cell_group : Array[Vector2i]) -> Dictionary[Vector2i, int]:
	var cell_masks : Dictionary[Vector2i, int] = {}
	for cell in cell_group:
		var mask : int = 0
		for dir in CARDINALS:
			var Eighbor : Vector2i = cell + dir
			if cell_group.has(Eighbor):
				mask |= _direction_bit(dir)
		cell_masks[cell] = mask
	return cell_masks

static func _to_cardinal_dir(delta : Vector2i) -> Vector2i:
	if delta == Vector2i.ZERO:
		return Vector2i.ZERO
	if absi(delta.x) >= absi(delta.y):
		return Vector2i(signi(delta.x), 0)
	return Vector2i(0, signi(delta.y))