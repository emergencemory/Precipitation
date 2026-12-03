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

const POWER_MULTIPLIERS : Dictionary = {
	PowerMode.CUT: 0.0,
	PowerMode.MAINTAIN: 1.0,
	PowerMode.BOOST: 1.35,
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
	NONE,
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
	SystemType.GENERATOR: PowerMode.MAINTAIN, # N/A
	SystemType.SENSORS: PowerMode.BOOST,
	SystemType.HELM: PowerMode.BOOST,
	SystemType.WEAPONS: PowerMode.BOOST,
}

var sensor_order : SensorMode = SensorMode.JAMMING
var helm_range_order : RangeBand = RangeBand.FAR
var helm_stance_order : HelmStance = HelmStance.OFFENSIVE
var weapon_order : ShipWeaponType = ShipWeaponType.NONE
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

func get_system_operator(system_type : SystemType) -> CrewData:
	var cell_type : CellData.CellType = SYSTEM_TO_CELL_TYPE[system_type]
	var cell_data : CellData = get_cell_of_type(cell_type)
	if cell_data == null or cell_data.crew_member == null:
		return null
	return cell_data.crew_member

func place_crew_member_in_cell(crew_member : CrewData, cell : CellData) -> Dictionary:
	var existing_occupant : CrewData = cell.crew_member
	var former_cell : CellData = crew_member.current_cell
	cell.crew_member = crew_member
	crew_member.current_cell = cell
	crew_member.current_state = CrewData._crew_state_from_station(cell.cell_type)
	#if OS.is_debug_build():
	#	print("Crew member " + crew_member.crew_name + " placed in cell " + str(cell.coords))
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

func get_system_efficiency(sys : SystemType) -> float:
	var hp_ratio : float = clampf(system_hp.get(sys, 0.0) / MAX_SYSTEM_HP, 0.0, 1.0)
	if hp_ratio <= 0.0:
		return 0.0

	var p_mode : PowerMode = power_orders.get(sys, PowerMode.BOOST)
	if p_mode == PowerMode.CUT:
		return 0.0

	var operator : CrewData = get_system_operator(sys)
	if not is_instance_valid(operator) or operator.current_state == CrewData.CrewState.DEAD:
		return 0.0

	var skill_val : float = operator.get_operator_skill_for_system(sys)
	var base_plus_skill : float = 0.60 + (clampf(skill_val / 100.0, 0.0, 1.0) * 0.55)
	return base_plus_skill * hp_ratio * float(POWER_MULTIPLIERS[p_mode])



func compute_helm_grid_g_vector(has_operator : bool, effective_helm_power : float) -> Vector2i:
	var helm_hp_ratio : float = clampf(system_hp.get(SystemType.HELM, 0.0) / MAX_SYSTEM_HP, 0.0, 1.0)

	# Destroyed Helm causes an uncontrolled 3G thruster tumble regardless of orders
	if helm_hp_ratio <= 0.0:
		var tumble_dirs : Array[Vector2i] = [
			Vector2i(-3, 0), Vector2i(3, 0), Vector2i(0, -3), Vector2i(0, 3),
			Vector2i(-2, -2), Vector2i(-2, 2), Vector2i(2, -2), Vector2i(2, 2),
		]
		return tumble_dirs.pick_random()

	if helm_stance_order == HelmStance.HOLD_STEADY:
		return Vector2i.ZERO

	var helm_mode : PowerMode = power_orders.get(SystemType.HELM, PowerMode.BOOST)
	if helm_mode == PowerMode.CUT:
		# Minimal 1G thruster drift
		var drift_y : int = [-1, 0, 1].pick_random() if helm_stance_order == HelmStance.DEFENSIVE_JINK else 0
		return Vector2i(-1, drift_y)

	# Base magnitude: 2G on MAINTAIN, 4G on BOOST (scaled slightly by operator presence & reactor output)
	var g_mag : int = 2 if helm_mode == PowerMode.MAINTAIN else 4
	if has_operator and effective_helm_power >= 1.15 and helm_mode == PowerMode.BOOST:
		g_mag = 5
	elif not has_operator:
		g_mag = maxi(1, g_mag - 1)

	match helm_stance_order:
		HelmStance.OFFENSIVE:
			# Hard forward acceleration slams unbuckled crew toward the stern (-X)
			var lateral : int = [-1, 0, 1].pick_random()
			return Vector2i(-g_mag, lateral)

		HelmStance.DEFENSIVE_JINK:
			# Violent lateral/diagonal evasive whips
			var side : int = -1 if randf() < 0.5 else 1
			var fore_aft : int = -maxi(1, g_mag / 2)
			return Vector2i(fore_aft, side * g_mag)

	return Vector2i.ZERO
