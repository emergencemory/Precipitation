extends RefCounted
class_name ShipData

const GRID_WIDTH : int = 23
const GRID_HEIGHT : int = 10
const MAX_SYSTEM_HP : float = 100.0

enum SystemType {
	GENERATOR,
	SENSORS,
	HELM,
	WEAPONS,
}

enum PowerMode {
	CUT,
	MAINTAIN,
	BOOST,
}

enum SensorMode {
	DEFENSIVE_ECM, # Reduces incoming hit chance and damage
	JAMMING,       # Debuffs opponent navigation/maneuvering
	WEAPONS_LOCK,  # Boosts outgoing weapon accuracy and damage
}

enum RangeBand {
	CLOSE, # PDC optimal; rapid advantage swing, high damage multiplier
	MID,   # Railgun optimal; moderate advantage swing and damage
	FAR,   # Torpedo optimal; minimal advantage swing and damage
}

enum HelmStance {
	OFFENSIVE,      # High G-force; boosts advantage gain and weapon accuracy
	DEFENSIVE_JINK, # High G-force; boosts evasion against incoming fire
	HOLD_STEADY,    # Zero G-force; crew can move/repair safely, no maneuver bonus
}

enum ShipWeaponType {
	PDC,
	RAILGUN,
	TORPEDO,
}
const SYSTEM_TO_CELL_TYPE : Dictionary[SystemType, CellData.CellType] = {
	SystemType.GENERATOR: CellData.CellType.GENERATOR_STATION,
	SystemType.SENSORS: CellData.CellType.SENSORS_STATION,
	SystemType.HELM: CellData.CellType.HELM_STATION,
	SystemType.WEAPONS: CellData.CellType.WEAPONS_STATION,
}

const CELL_TO_SYSTEM_TYPE : Dictionary[CellData.CellType, SystemType] = {
	CellData.CellType.GENERATOR_STATION: SystemType.GENERATOR,
	CellData.CellType.SENSORS_STATION: SystemType.SENSORS,
	CellData.CellType.HELM_STATION: SystemType.HELM,
	CellData.CellType.WEAPONS_STATION: SystemType.WEAPONS,
}
const CRITICAL_SYSTEMS : Array[SystemType] = [
	SystemType.GENERATOR,
	SystemType.HELM,
]

var cell_map : Dictionary[Vector2i, CellData] = {}
var cells : Array[CellData] = [] # Ordered 1D view for Prep GridContainer

var system_hp : Dictionary[SystemType, float] = {
	SystemType.GENERATOR: MAX_SYSTEM_HP,
	SystemType.SENSORS: MAX_SYSTEM_HP,
	SystemType.HELM: MAX_SYSTEM_HP,
	SystemType.WEAPONS: MAX_SYSTEM_HP,
}
var power_orders : Dictionary[SystemType, PowerMode] = {
	SystemType.SENSORS: PowerMode.MAINTAIN,
	SystemType.HELM: PowerMode.MAINTAIN,
	SystemType.WEAPONS: PowerMode.MAINTAIN,
}
var sensor_order : SensorMode = SensorMode.WEAPONS_LOCK
var helm_range_order : RangeBand = RangeBand.MID
var helm_stance_order : HelmStance = HelmStance.OFFENSIVE
var weapon_order : ShipWeaponType = ShipWeaponType.RAILGUN
var _disable_signal_emitted : bool = false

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

func get_cell(coords : Vector2i) -> CellData:
	return cell_map.get(coords, null)

func get_doors() -> Array[CellData]:
	var doors : Array[CellData] = []
	for cell : CellData in cells:
		if cell.cell_type == CellData.CellType.DOOR:
			doors.append(cell)
	return doors

func get_unoccupied_cell_of_type(cell_type : CellData.CellType) -> CellData:
	for cell : CellData in cells:
		if cell.cell_type == cell_type and cell.crew_member == null:
			return cell
	return null

func get_cell_of_type(cell_type : CellData.CellType) -> CellData:
	for cell : CellData in cells:
		if cell.cell_type == cell_type:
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


func get_system_health_ratio(sys : SystemType) -> float:
	return clampf(system_hp.get(sys, 0.0) / MAX_SYSTEM_HP, 0.0, 1.0)


func is_disabled() -> bool:
	# Disabled if Generator is destroyed or total ship system integrity drops below 25%
	for sys : SystemType in CRITICAL_SYSTEMS:
		if system_hp.get(sys, 0.0) <= 0.0:
			return true
	var total_hp : float = 0.0
	for sys : SystemType in system_hp:
		total_hp += system_hp[sys]
	return (total_hp / (MAX_SYSTEM_HP * 4.0)) <= 0.25

func get_disabled_critical_system() -> SystemType:
	for sys : SystemType in CRITICAL_SYSTEMS:
		if system_hp.get(sys, 0.0) <= 0.0:
			return sys
	return SystemType.GENERATOR

func apply_system_damage(sys : SystemType, amount : float) -> void:
	system_hp[sys] = maxf(0.0, system_hp.get(sys, 0.0) - amount)
	if is_disabled() and not _disable_signal_emitted:
		_disable_signal_emitted = true
		SignalBus.ship_disabled.emit(self)


func repair_system(sys : SystemType, amount : float) -> float:
	var before : float = system_hp[sys]
	system_hp[sys] = minf(MAX_SYSTEM_HP, before + amount)
	return system_hp[sys] - before

func get_effective_system_power(gen_skill : float) -> Dictionary[SystemType, float]:
	var gen_integrity : float = get_system_health_ratio(SystemType.GENERATOR)
	var base_multipliers : Dictionary[SystemType, float] = {}
	var boosted : Array[SystemType] = []
	var cut_surplus : float = 0.0

	for sys : SystemType in [SystemType.SENSORS, SystemType.HELM, SystemType.WEAPONS]:
		match power_orders[sys]:
			PowerMode.CUT:
				base_multipliers[sys] = 0.5
				cut_surplus += 0.5
			PowerMode.MAINTAIN:
				base_multipliers[sys] = 1.0
			PowerMode.BOOST:
				base_multipliers[sys] = 1.0
				boosted.append(sys)

	# Generator operator skill adds up to +0.60 total boost pool, scaled by Generator HP
	var operator_bonus : float = (gen_skill / 100.0) * 0.60 * gen_integrity
	var total_boost_pool : float = (cut_surplus + operator_bonus) * gen_integrity

	if not boosted.is_empty():
		var share : float = total_boost_pool / float(boosted.size())
		for sys : SystemType in boosted:
			base_multipliers[sys] += share

	# Scale final output by each individual system's own structural health
	var final_output : Dictionary[SystemType, float] = {
		SystemType.GENERATOR: gen_integrity,
		SystemType.SENSORS: base_multipliers[SystemType.SENSORS] * get_system_health_ratio(SystemType.SENSORS),
		SystemType.HELM: base_multipliers[SystemType.HELM] * get_system_health_ratio(SystemType.HELM),
		SystemType.WEAPONS: base_multipliers[SystemType.WEAPONS] * get_system_health_ratio(SystemType.WEAPONS),
	}
	return final_output
