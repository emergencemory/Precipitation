extends RefCounted
class_name CellData

enum StructureType {
	EMPTY,
	FLOOR,
	WALL,
	LOW_COVER,
	HIGH_COVER,
}

enum CellType {
	NONE,
	AUX_SEAT,
	GENERATOR_STATION,
	SENSORS_STATION,
	HELM_STATION,
	WEAPONS_STATION,
	OBJECTIVE,
	DOOR,
}


var coords : Vector2i = WorldModule.INVALID_POS
var adjacent_system : CellType = CellType.NONE
var cell_type : CellType = CellType.NONE
var structure_type : StructureType = StructureType.EMPTY
var crew_member : CrewData = null

var world_coords : Vector2i = WorldModule.INVALID_POS
var seat_orientation : Vector2i = Vector2i.ZERO

func has_restraint() -> bool:
	return cell_type in [
		CellType.AUX_SEAT, 
		CellType.GENERATOR_STATION, 
		CellType.SENSORS_STATION, 
		CellType.HELM_STATION, 
		CellType.WEAPONS_STATION
	]

func is_system() -> bool:
	return cell_type in [
		CellType.GENERATOR_STATION, 
		CellType.SENSORS_STATION, 
		CellType.HELM_STATION, 
		CellType.WEAPONS_STATION
	]

func is_walkable() -> bool:
	return structure_type == StructureType.FLOOR

func blocks_los() -> bool:
	return structure_type in [
		StructureType.WALL, 
		StructureType.HIGH_COVER
	]

func provides_cover() -> bool:
	return structure_type in [
		StructureType.LOW_COVER,
		StructureType.HIGH_COVER, 
		StructureType.WALL
	]

func has_living_crew() -> bool:
	return is_instance_valid(crew_member) and crew_member.current_state != CrewData.CrewState.DEAD