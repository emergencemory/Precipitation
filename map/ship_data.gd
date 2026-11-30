extends RefCounted
class_name ShipData

const GRID_WIDTH : int = 23
const GRID_HEIGHT : int = 10

var cell_map : Dictionary[Vector2i, CellData] = {}
var cells : Array[CellData] = [] # Ordered 1D view for Prep GridContainer

func get_cell(coords : Vector2i) -> CellData:
	return cell_map.get(coords, null)

func get_doors() -> Array[CellData]:
	var doors : Array[CellData] = []
	for cell : CellData in cells:
		if cell.cell_type == CellData.CellType.DOOR:
			doors.append(cell)
	return doors

static func from_blueprint(structure_rows : Array[String], station_rows : Array[String], orientation_rows : Array[String]) -> ShipData:
	var ship : ShipData = ShipData.new()
	var err : Error = ship.cells.resize(GRID_WIDTH * GRID_HEIGHT) as Error
	if err != OK:
		if OS.is_debug_build():
			printerr("Failed to initialize ship data: " , err)

	for y : int in range(GRID_HEIGHT):
		var struct_row : String = structure_rows[y]
		var station_row : String = station_rows[y]
		var orientation_row : String = orientation_rows[y]
		for x : int in range(GRID_WIDTH):
			var idx : int = y * GRID_WIDTH + x
			var pos : Vector2i = Vector2i(x, y)
			var cell : CellData = CellData.new()
			cell.coords = pos

			match struct_row[x]:
				"W": cell.structure_type = CellData.StructureType.WALL
				"F": cell.structure_type = CellData.StructureType.FLOOR
				"L": cell.structure_type = CellData.StructureType.LOW_COVER
				"H": cell.structure_type = CellData.StructureType.HIGH_COVER
				_:   cell.structure_type = CellData.StructureType.EMPTY

			match station_row[x]:
				"G": cell.cell_type = CellData.CellType.GENERATOR_STATION
				"W": cell.cell_type = CellData.CellType.WEAPONS_STATION
				"S": cell.cell_type = CellData.CellType.SENSORS_STATION
				"H": cell.cell_type = CellData.CellType.HELM_STATION
				"A": cell.cell_type = CellData.CellType.AUX_SEAT
				"O": cell.cell_type = CellData.CellType.OBJECTIVE
				"D":
					cell.cell_type = CellData.CellType.DOOR
					cell.structure_type = CellData.StructureType.FLOOR
				_:
					cell.cell_type = CellData.CellType.NONE
			match orientation_row[x]:
				"N": cell.seat_orientation = Vector2i.UP
				"E": cell.seat_orientation = Vector2i.RIGHT
				"S": cell.seat_orientation = Vector2i.DOWN
				"W" : cell.seat_orientation = Vector2i.LEFT
				_:   cell.seat_orientation = Vector2i.ZERO

			ship.cells[idx] = cell
			ship.cell_map[pos] = cell

	return ship

func get_unoccupied_cell_of_type(cell_type : CellData.CellType) -> CellData:
	for cell : CellData in cells:
		if cell.cell_type == cell_type and cell.crew_member == null:
			return cell
	return null

func place_crew_member_in_cell(crew_member : CrewData, cell : CellData) -> Dictionary:
	var existing_occupant : CrewData = cell.crew_member
	var former_cell : CellData = crew_member.current_cell
	cell.crew_member = crew_member
	crew_member.current_cell = cell
	crew_member.current_state = CrewData._crew_state_from_station(cell.cell_type)
	if OS.is_debug_build():
		print("Crew member " + crew_member.crew_name + " placed in cell " + str(cell.coords))
	return {
		"existing_occupant" : existing_occupant,
		"former_cell" : former_cell
	}

func apply_world_offset(offset : Vector2i) -> void:
	for cell : CellData in cells:
		cell.world_coords = cell.coords + offset
