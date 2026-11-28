extends RefCounted
class_name CellData

enum CellType {
	EMPTY,
	FLOOR,
	WALL,
	AUX_SEAT,
	GENERATOR_STATION,
	SENSORS_STATION,
	HELM_STATION,
	WEAPONS_STATION,
}

enum CoverType {
	NONE,
	LOW,
	HIGH,
}

var coords : Vector2i = WorldModule.INVALID_POS
var adjacent_system : CellType = CellType.EMPTY
var cell_type : CellType = CellType.EMPTY
var cover : CoverType = CoverType.NONE
var crew_member : CrewData = null

func has_restraint() -> bool:
	if cell_type in [CellType.AUX_SEAT, CellType.GENERATOR_STATION, CellType.SENSORS_STATION, CellType.HELM_STATION, CellType.WEAPONS_STATION]:
		return true
	return false