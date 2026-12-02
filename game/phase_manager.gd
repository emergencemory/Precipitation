extends Node
class_name PhaseManager

#TODO review this

enum SystemState {
	NONE,
	GENERATOR,
	SENSORS,
	HELM,
	WEAPONS,
	BOARDING,
}

const SYSTEM_STATE_TO_STRING_DICT : Dictionary = {
	SystemState.NONE : "None",
	SystemState.GENERATOR: "Generator",
	SystemState.SENSORS: "Sensors",
	SystemState.HELM: "Helm",
	SystemState.WEAPONS: "Weapons",
	SystemState.BOARDING: "Boarding",
}

static func _system_string(state : SystemState) -> String:
	return SYSTEM_STATE_TO_STRING_DICT[state]



enum CrewState {
	NONE,
	SELECTED,
	INITIATIVE_ORDER,
}

const CREW_STATE_TO_STRING_DICT : Dictionary = {
	CrewState.NONE : "None",
	CrewState.SELECTED: "Selected",
	CrewState.INITIATIVE_ORDER: "System Phase",
}
static func _crew_string(state : CrewState) -> String:
	return CREW_STATE_TO_STRING_DICT[state]

const SYSTEM_CYCLE : Array[SystemState] = [
	SystemState.GENERATOR,
	SystemState.SENSORS,
	SystemState.HELM,
	SystemState.WEAPONS,
]

const WEAPON_BASE_DAMAGE : Dictionary[ShipData.ShipWeaponType, float] = {
	ShipData.ShipWeaponType.PDC:     14.0,
	ShipData.ShipWeaponType.RAILGUN: 26.0,
	ShipData.ShipWeaponType.TORPEDO: 34.0,
}

# Weapon effectiveness by RangeBand: [CLOSE, MID, FAR]
const WEAPON_RANGE_EFFICIENCY : Dictionary[ShipData.ShipWeaponType, Array] = {
	ShipData.ShipWeaponType.PDC:     [1.35, 0.55, 0.15],
	ShipData.ShipWeaponType.RAILGUN: [0.50, 1.35, 0.45],
	ShipData.ShipWeaponType.TORPEDO: [0.15, 0.70, 1.30],
}
const MAX_BOARDING_TURNS : int = 20

var current_system_state : SystemState = SystemState.NONE:
	set(value):
		if value == current_system_state:
			if OS.is_debug_build():
				print("System state did not change: ", _system_string(current_system_state))
			return
		else:
			if OS.is_debug_build():
				print("System state changed from " + _system_string(current_system_state) + " to " + _system_string(value))
			current_system_state = value
			
		
var current_crew_state : CrewState = CrewState.NONE:
	set(value):
		if value == current_crew_state:
			if OS.is_debug_build():
				print("Crew state did not change: ", _crew_string(current_crew_state))
			return
		else:
			if OS.is_debug_build():
				print("Crew state changed from " + _crew_string(current_crew_state) + " to " + _crew_string(value))
			current_crew_state = value

var engagement_distance : float = 55.0  # 0..33 = CLOSE, 34..66 = MID, 67..100 = FAR
var nav_advantage : float = 0.0         # + favors Player, - favors Opponent (-50 to +50)
var boarding_turns_remaining : int = MAX_BOARDING_TURNS
var disabled_ship : ShipData = null

var match_manager_ref : MatchManager = null
var turn_manager_ref : TurnManager = null
var _resolving_system_phase : bool = false


func _ready() -> void:
	SignalBus.resolve_phase_requested.connect(_on_resolve_phase_requested) 
	if OS.is_debug_build():
		SignalBus.debug_disable_self.connect(_on_debug_disable_self)
		SignalBus.debug_disable_other.connect(_on_debug_disable_other)
		SignalBus.debug_win.connect(_on_debug_win)
		SignalBus.debug_lose.connect(_on_debug_lose)

func _on_debug_disable_self() -> void:
	if current_system_state == SystemState.BOARDING or not is_instance_valid(match_manager_ref):
		return
	for sys : ShipData.SystemType in match_manager_ref.own_ship.system_hp.keys():
		match_manager_ref.own_ship.system_hp[sys] = 0.0
	if _check_combat_transitions(match_manager_ref):
		return


func is_resolving_system_phase() -> bool:
	return (
		_resolving_system_phase
		and current_system_state != SystemState.NONE
		and current_system_state != SystemState.BOARDING
	)
	
func _on_debug_disable_other() -> void:
	if current_system_state == SystemState.BOARDING or not is_instance_valid(match_manager_ref):
		return
	for sys : ShipData.SystemType in match_manager_ref.other_ship.system_hp.keys():
		match_manager_ref.other_ship.system_hp[sys] = 0.0
	if _check_combat_transitions(match_manager_ref):
		return


func _on_debug_win() -> void:
	if not is_instance_valid(match_manager_ref):
		return
	if disabled_ship == match_manager_ref.own_ship:
		# Defending own ship: running out the clock triggers a Draw (surviving crew keep loot & kill XP)
		boarding_turns_remaining = 0
		SignalBus.add_to_log.emit("[DEBUG] Reinforcements arrived! Boarding ended in a Draw.")
		SignalBus.match_over.emit()
	else:
		# Attacking enemy ship: secures objective for a full Victory (+100 XP & loot)
		disabled_ship = match_manager_ref.other_ship
		SignalBus.add_to_log.emit("[DEBUG] Enemy objective secured! Victory!")
		SignalBus.match_over.emit()


func _on_debug_lose() -> void:
	if not is_instance_valid(match_manager_ref):
		return
	if disabled_ship == match_manager_ref.own_ship:
		# Defending own ship with turns remaining triggers Defeat
		boarding_turns_remaining = maxi(1, boarding_turns_remaining)
		SignalBus.add_to_log.emit("[DEBUG] Enemy captured our objective! Defeat!")
		SignalBus.match_over.emit()
	else:
		# Attacking enemy ship: running out the 10-turn clock triggers a Draw
		boarding_turns_remaining = 0
		SignalBus.add_to_log.emit("[DEBUG] Enemy reinforcements arrived! Boarding ended in a Draw.")
		SignalBus.match_over.emit()

func initialize(match_manager : MatchManager, turn_manager : TurnManager) -> void:
	match_manager_ref = match_manager
	turn_manager_ref = turn_manager

# called from matchmanager
func _on_request_system_state(state : SystemState) -> void:
	current_system_state = state
	#var match_manager_ref : MatchManager = get_parent() as MatchManager
	#var turn_manager_ref : TurnManager = turn_manager_ref if is_instance_valid(match_manager_ref) else null

	match state:
		SystemState.NONE:
			current_crew_state = CrewState.NONE
			if is_instance_valid(turn_manager_ref):
				turn_manager_ref.reset()

		SystemState.GENERATOR, SystemState.SENSORS, SystemState.HELM, SystemState.WEAPONS:
			current_crew_state = CrewState.SELECTED
			if is_instance_valid(match_manager_ref) and is_instance_valid(turn_manager_ref):
				turn_manager_ref.begin_system_phase_turn(match_manager_ref.own_crew)

			var own_ops : Dictionary = _snapshot_operators(match_manager_ref.own_ship)
			var gen_skill : float = _get_op_skill(own_ops, ShipData.SystemType.GENERATOR, GameData.StatType.GENERATORS)
			var helm_skill : float = _get_op_skill(own_ops, ShipData.SystemType.HELM, GameData.StatType.HELMESMANSHIP)

			SignalBus.request_overlay.emit(UIManager.OverlayType.SYSTEM_ACTION, {
				"system": state,
				"own_ship": match_manager_ref.own_ship,
				"gen_skill": gen_skill,
				"range_band": get_current_range_band(),
				"nav_advantage": nav_advantage,
				"predicted_ranges": predict_upcoming_ranges(match_manager_ref.own_ship, gen_skill, helm_skill),
			})

		SystemState.BOARDING:
			current_crew_state = CrewState.INITIATIVE_ORDER
			boarding_turns_remaining = MAX_BOARDING_TURNS
			if is_instance_valid(turn_manager_ref):
				turn_manager_ref.begin_boarding_combat(match_manager_ref.own_crew, match_manager_ref.other_crew)
			#await get_tree().create_timer(0.2).timeout
			#SignalBus.request_overlay.emit(UIManager.OverlayType.BOARDING_ACTION, {"system": state})

func _on_resolve_phase_requested() -> void:
	if _resolving_system_phase or current_system_state == SystemState.BOARDING:
		return

	if not is_instance_valid(match_manager_ref):
		return

	_resolving_system_phase = true
	if is_instance_valid(match_manager_ref.space_parallax):
		match_manager_ref.space_parallax.set_maneuver_resolution(true)

	# Refresh AI opponent orders for the matching system phase
	_update_ai_orders_for_phase(match_manager_ref.other_ship, current_system_state)

	# 1. Late-Binding snapshot of live station operators on both ships
	var own_ops : Dictionary = _snapshot_operators(match_manager_ref.own_ship)
	var enemy_ops : Dictionary = _snapshot_operators(match_manager_ref.other_ship)

	# 2. Resolve Generator power distribution & ongoing crew repairs
	var own_power : Dictionary = match_manager_ref.own_ship.get_effective_system_power(_get_op_skill(own_ops, ShipData.SystemType.GENERATOR, GameData.StatType.GENERATORS))
	var enemy_power : Dictionary = match_manager_ref.other_ship.get_effective_system_power(_get_op_skill(enemy_ops, ShipData.SystemType.GENERATOR, GameData.StatType.GENERATORS))
	_process_ongoing_repairs(match_manager_ref.own_ship, match_manager_ref.own_crew)
	_process_ongoing_repairs(match_manager_ref.other_ship, match_manager_ref.other_crew)

	# 3. Resolve Sensors & Helm (updates engagement_distance and nav_advantage)
	_resolve_maneuver_and_sensors(match_manager_ref.own_ship, match_manager_ref.other_ship, own_ops, enemy_ops, own_power, enemy_power)
	await get_tree().create_timer(0.45).timeout

	# 4. Resolve Weapons & Incoming Damage (systems + crew hits)
	await _resolve_ship_combat(
		match_manager_ref.own_ship,
		match_manager_ref.other_ship,
		match_manager_ref.own_crew,
		match_manager_ref.other_crew,
		own_ops,
		enemy_ops,
		own_power,
		enemy_power
	)
	# 5. Apply G-Forces to unrestrained crew on both ships (skipped if Helm stance is HOLD_STEADY)
	var own_g : Vector2i = _get_phase_g_vector(match_manager_ref.own_ship, own_ops)
	if own_g != Vector2i.ZERO:
		await turn_manager_ref.apply_g_force_displacement(match_manager_ref.own_ship, match_manager_ref.own_crew, own_g)

	var enemy_g : Vector2i = _get_phase_g_vector(match_manager_ref.other_ship, enemy_ops)
	if enemy_g != Vector2i.ZERO:
		await turn_manager_ref.apply_g_force_displacement(match_manager_ref.other_ship, match_manager_ref.other_crew, enemy_g)

	_end_system_resolution_visuals()

	# 6. Check for Boarding transition or Total Crew Wipe
	if _check_combat_transitions(match_manager_ref):
		return

	# 7. Advance to next phase in the 4-beat loop
	var next_idx : int = (SYSTEM_CYCLE.find(current_system_state) + 1) % SYSTEM_CYCLE.size()
	_on_request_system_state(SYSTEM_CYCLE[next_idx])


func _end_system_resolution_visuals() -> void:
	_resolving_system_phase = false
	if is_instance_valid(match_manager_ref) and is_instance_valid(match_manager_ref.space_parallax):
		match_manager_ref.space_parallax.set_maneuver_resolution(false)


func get_current_range_band() -> ShipData.RangeBand:
	if engagement_distance <= 33.0:
		return ShipData.RangeBand.CLOSE
	elif engagement_distance <= 66.0:
		return ShipData.RangeBand.MID
	return ShipData.RangeBand.FAR

# Predicts RangeBand over the next 3 beats for the Weapons UI
func predict_upcoming_ranges(ship : ShipData, gen_skill : float, helm_skill : float) -> Array[ShipData.RangeBand]:
	var predictions : Array[ShipData.RangeBand] = []
	var sim_dist : float = engagement_distance
	var power : Dictionary = ship.get_effective_system_power(gen_skill)
	var thrust_rate : float = (6.0 + (helm_skill * 0.08)) * power[ShipData.SystemType.HELM]
	if ship.helm_stance_order == ShipData.HelmStance.HOLD_STEADY:
		thrust_rate *= 0.25

	var target_dist : float = 15.0 if ship.helm_range_order == ShipData.RangeBand.CLOSE else (50.0 if ship.helm_range_order == ShipData.RangeBand.MID else 85.0)

	for _step : int in range(3):
		sim_dist = move_toward(sim_dist, target_dist, thrust_rate)
		if sim_dist <= 33.0:
			predictions.append(ShipData.RangeBand.CLOSE)
		elif sim_dist <= 66.0:
			predictions.append(ShipData.RangeBand.MID)
		else:
			predictions.append(ShipData.RangeBand.FAR)
	return predictions


# ==============================================================================
# RESOLUTION HELPERS
# ==============================================================================

func _snapshot_operators(ship : ShipData) -> Dictionary:
	var result : Dictionary = {}
	if ship == null:
		return result
	for sys : ShipData.SystemType in ShipData.SYSTEM_TO_CELL_TYPE:
		var target_cell_type : CellData.CellType = ShipData.SYSTEM_TO_CELL_TYPE[sys]
		for cell : CellData in ship.cells:
			if cell.cell_type == target_cell_type and is_instance_valid(cell.crew_member):
				if cell.crew_member.current_state != CrewData.CrewState.DEAD:
					result[sys] = cell.crew_member
				break
	return result

func _get_op_skill(ops : Dictionary, sys : ShipData.SystemType, stat : GameData.StatType) -> float:
	var crew : CrewData = ops.get(sys, null)
	if is_instance_valid(crew):
		return crew.stats[stat]
	return 10.0 # Unmanned baseline

func _resolve_maneuver_and_sensors(
	own_ship : ShipData, enemy_ship : ShipData,
	own_ops : Dictionary, enemy_ops : Dictionary,
	own_power : Dictionary, enemy_power : Dictionary
) -> void:
	var own_helm_score : float = _get_op_skill(own_ops, ShipData.SystemType.HELM, GameData.StatType.HELMESMANSHIP) * own_power[ShipData.SystemType.HELM]
	var enemy_helm_score : float = _get_op_skill(enemy_ops, ShipData.SystemType.HELM, GameData.StatType.HELMESMANSHIP) * enemy_power[ShipData.SystemType.HELM]

	var own_sensor_score : float = _get_op_skill(own_ops, ShipData.SystemType.SENSORS, GameData.StatType.SENSORS) * own_power[ShipData.SystemType.SENSORS]
	var enemy_sensor_score : float = _get_op_skill(enemy_ops, ShipData.SystemType.SENSORS, GameData.StatType.SENSORS) * enemy_power[ShipData.SystemType.SENSORS]

	# Sensor Jamming debuffs opponent helm effectiveness
	if own_ship.sensor_order == ShipData.SensorMode.JAMMING:
		enemy_helm_score *= maxf(0.4, 1.0 - (own_sensor_score / 150.0))
	if enemy_ship.sensor_order == ShipData.SensorMode.JAMMING:
		own_helm_score *= maxf(0.4, 1.0 - (enemy_sensor_score / 150.0))

	if own_ship.helm_stance_order == ShipData.HelmStance.HOLD_STEADY:
		own_helm_score *= 0.25
	if enemy_ship.helm_stance_order == ShipData.HelmStance.HOLD_STEADY:
		enemy_helm_score *= 0.25

	# Ship with higher helm score pulls engagement distance toward its preferred range band
	var dominant_ship : ShipData = own_ship if own_helm_score >= enemy_helm_score else enemy_ship
	var target_dist : float = 15.0 if dominant_ship.helm_range_order == ShipData.RangeBand.CLOSE else (50.0 if dominant_ship.helm_range_order == ShipData.RangeBand.MID else 85.0)
	var net_thrust : float = clampf(absf(own_helm_score - enemy_helm_score) * 0.25 + 4.0, 2.0, 22.0)
	engagement_distance = move_toward(engagement_distance, target_dist, net_thrust)

	# Range band governs how rapidly tactical advantage swings (Close = fast, Far = slow)
	var range_band : ShipData.RangeBand = get_current_range_band()
	var swing_mult : float = 1.5 if range_band == ShipData.RangeBand.CLOSE else (1.0 if range_band == ShipData.RangeBand.MID else 0.5)
	var stance_bonus : float = 1.25 if own_ship.helm_stance_order == ShipData.HelmStance.OFFENSIVE else 1.0

	var advantage_delta : float = ((own_helm_score * stance_bonus) - enemy_helm_score) * 0.15 * swing_mult
	nav_advantage = clampf(nav_advantage + advantage_delta, -50.0, 50.0)

func _resolve_ship_combat(
	own_ship : ShipData,
	other_ship : ShipData,
	own_crew : Array[CrewData],
	other_crew : Array[CrewData],
	own_ops : Dictionary,
	enemy_ops : Dictionary,
	own_power : Dictionary,
	enemy_power : Dictionary
) -> void:
	# Only fire ship weapons during the WEAPONS beat (or every beat if your design fires each round)
	if current_system_state != SystemState.WEAPONS:
		return

	# Player ship fires at Enemy ship
	await _fire_ship_weapon_volley(own_ship, other_ship, other_crew, own_ops, enemy_ops, own_power, enemy_power, true)

	# Enemy ship fires at Player ship (if still operational)
	if not other_ship.is_disabled():
		await _fire_ship_weapon_volley(other_ship, own_ship, own_crew, enemy_ops, own_ops, enemy_power, own_power, false)


func _fire_ship_weapon_volley(
	attacker : ShipData,
	defender : ShipData,
	defender_crew : Array[CrewData],
	atk_ops : Dictionary,
	def_ops : Dictionary,
	atk_power : Dictionary,
	def_power : Dictionary,
	is_player_firing : bool
) -> void:
	if attacker.system_hp[ShipData.SystemType.WEAPONS] <= 0.0:
		return

	var weap_power : float = float(atk_power.get(ShipData.SystemType.WEAPONS, 0.0))
	if weap_power <= 0.0:
		return

	var weapon_type : ShipData.ShipWeaponType = attacker.weapon_order
	var band : ShipData.RangeBand = get_current_range_band()

	# Base hit chance by weapon vs range band
	var hit_chance : float = 0.65
	match weapon_type:
		ShipData.ShipWeaponType.PDC:
			hit_chance = 0.85 if band == ShipData.RangeBand.CLOSE else (0.50 if band == ShipData.RangeBand.MID else 0.20)
		ShipData.ShipWeaponType.RAILGUN:
			hit_chance = 0.55 if band == ShipData.RangeBand.CLOSE else (0.82 if band == ShipData.RangeBand.MID else 0.55)
		ShipData.ShipWeaponType.TORPEDO:
			hit_chance = 0.35 if band == ShipData.RangeBand.CLOSE else (0.65 if band == ShipData.RangeBand.MID else 0.85)

	var weap_skill : float = _get_op_skill(atk_ops, ShipData.SystemType.WEAPONS, GameData.StatType.SHIP_WEAPONS)
	var helm_skill : float = _get_op_skill(def_ops, ShipData.SystemType.HELM, GameData.StatType.HELMESMANSHIP)
	hit_chance += (weap_skill - helm_skill) * 0.005
	hit_chance *= clampf(weap_power, 0.4, 1.35)

	if attacker.sensor_order == ShipData.SensorMode.WEAPONS_LOCK:
		hit_chance += 0.12
	if defender.sensor_order == ShipData.SensorMode.DEFENSIVE_ECM:
		hit_chance -= 0.12 * float(def_power.get(ShipData.SystemType.SENSORS, 1.0))
	if defender.helm_stance_order == ShipData.HelmStance.DEFENSIVE_JINK:
		hit_chance -= 0.15

	var did_hit : bool = randf() <= clampf(hit_chance, 0.10, 0.95)

	# Pick a target system on the defender (preferring systems still online)
	var candidate_systems : Array[ShipData.SystemType] = [
		ShipData.SystemType.GENERATOR,
		ShipData.SystemType.SENSORS,
		ShipData.SystemType.HELM,
		ShipData.SystemType.WEAPONS,
	]
	var online_systems : Array[ShipData.SystemType] = candidate_systems.filter(func(s : ShipData.SystemType) -> bool:
		return defender.system_hp[s] > 0.0
	)
	var target_sys : ShipData.SystemType = (online_systems if not online_systems.is_empty() else candidate_systems).pick_random()
	var target_station_type : CellData.CellType = ShipData.SYSTEM_TO_CELL_TYPE[target_sys]
	var target_cell : CellData = null
	for cell : CellData in defender.cells:
		if cell.cell_type == target_station_type:
			target_cell = cell
			break

	var atk_label : String = "Our" if is_player_firing else "Enemy"
	var weap_name : String = ShipData.ShipWeaponType.keys()[weapon_type]
	var sys_name : String = ShipData.SystemType.keys()[target_sys].capitalize()

	if is_instance_valid(match_manager_ref):
		if not is_player_firing and target_cell != null:
			match_manager_ref.focus_camera_on_world_pos(match_manager_ref.world_to_local_pos(target_cell.world_coords), Vector2.INF, 0.20)
		await match_manager_ref.spawn_ship_weapon_vfx(weapon_type, is_player_firing, target_cell, did_hit)

	if not did_hit:
		SignalBus.add_to_log.emit("%s %s missed!" % [atk_label, weap_name])
		return

	var base_dmg : float = 22.0 if weapon_type == ShipData.ShipWeaponType.PDC else (32.0 if weapon_type == ShipData.ShipWeaponType.RAILGUN else 42.0)
	var final_dmg : float = base_dmg * clampf(weap_power, 0.5, 1.4)
	defender.apply_system_damage(target_sys, final_dmg)
	SignalBus.add_to_log.emit("%s %s hit %s for %.0f damage (%d%% HP)!" % [
		atk_label,
		weap_name,
		sys_name,
		final_dmg,
		int(defender.system_hp[target_sys]),
	])

	# Apply shrapnel damage to any crew member at or adjacent to the struck system
	if target_cell != null:
		var blast_cells : Array[CellData] = match_manager_ref.get_adjacent_cells(target_cell.world_coords)
		blast_cells.append(target_cell)
		for crew : CrewData in defender_crew:
			if is_instance_valid(crew) and crew.current_state != CrewData.CrewState.DEAD and blast_cells.has(crew.current_cell):
				var crew_dmg : float = final_dmg * 0.45
				var died : bool = crew.apply_damage(crew_dmg)
				if died:
					SignalBus.add_to_log.emit("%s was killed by hull shrapnel!" % crew.crew_name)
					if is_instance_valid(turn_manager_ref):
						turn_manager_ref.record_crew_death(crew)

#func _resolve_ship_combat(
#	own_ship : ShipData, enemy_ship : ShipData,
#	own_crew : Array[CrewData], enemy_crew : Array[CrewData],
#	own_ops : Dictionary, enemy_ops : Dictionary,
#	own_power : Dictionary, enemy_power : Dictionary
#) -> void:
#	var range_band : ShipData.RangeBand = get_current_range_band()
#	var range_dmg_mult : float = 1.35 if range_band == ShipData.RangeBand.CLOSE else (1.0 if range_band == ShipData.RangeBand.MID else 0.75)
#
#	# Player fires at Opponent
#	var own_dmg : float = _compute_volley_damage(own_ship, enemy_ship, own_ops, enemy_ops, own_power, enemy_power, range_band, range_dmg_mult, nav_advantage)
#	if own_dmg > 0.0:
#		_apply_incoming_ship_hit(enemy_ship, enemy_crew, own_dmg, "Enemy")
#
#	# Opponent fires at Player
#	var enemy_dmg : float = _compute_volley_damage(enemy_ship, own_ship, enemy_ops, own_ops, enemy_power, own_power, range_band, range_dmg_mult, -nav_advantage)
#	if enemy_dmg > 0.0:
#		_apply_incoming_ship_hit(own_ship, own_crew, enemy_dmg, "Player")

func _compute_volley_damage(
	attacker : ShipData, defender : ShipData,
	att_ops : Dictionary, def_ops : Dictionary,
	att_power : Dictionary, def_power : Dictionary,
	range_band : ShipData.RangeBand, range_dmg_mult : float,
	attacker_advantage : float
) -> float:
	if attacker.system_hp[ShipData.SystemType.WEAPONS] <= 0.0:
		return 0.0

	var gunnery : float = _get_op_skill(att_ops, ShipData.SystemType.WEAPONS, GameData.StatType.SHIP_WEAPONS)
	var att_sensors : float = _get_op_skill(att_ops, ShipData.SystemType.SENSORS, GameData.StatType.SENSORS) * att_power[ShipData.SystemType.SENSORS]
	var def_sensors : float = _get_op_skill(def_ops, ShipData.SystemType.SENSORS, GameData.StatType.SENSORS) * def_power[ShipData.SystemType.SENSORS]

	var hit_chance : float = 0.55 + (gunnery * 0.003) + (attacker_advantage * 0.005)
	if attacker.sensor_order == ShipData.SensorMode.WEAPONS_LOCK:
		hit_chance += att_sensors * 0.0025
	if defender.sensor_order == ShipData.SensorMode.DEFENSIVE_ECM:
		hit_chance -= def_sensors * 0.003
	if defender.helm_stance_order == ShipData.HelmStance.DEFENSIVE_JINK:
		hit_chance -= 0.15

	if randf() > clampf(hit_chance, 0.1, 0.95):
		return 0.0

	var weapon : ShipData.ShipWeaponType = attacker.weapon_order
	var base : float = WEAPON_BASE_DAMAGE[weapon]
	var weapon_range_mod : float = WEAPON_RANGE_EFFICIENCY[weapon][range_band]
	var power_mod : float = att_power[ShipData.SystemType.WEAPONS]
	var ecm_mitigation : float = maxf(0.5, 1.0 - (def_sensors * 0.003)) if defender.sensor_order == ShipData.SensorMode.DEFENSIVE_ECM else 1.0

	return base * weapon_range_mod * range_dmg_mult * power_mod * ecm_mitigation

func _apply_incoming_ship_hit(target_ship : ShipData, target_crew : Array[CrewData], damage : float, label : String) -> void:
	# 75% chance to strike a ship system, 25% chance to hit an internal crew compartment
	if randf() < 0.75:
		var active_systems : Array[ShipData.SystemType] = []
		for sys : ShipData.SystemType in target_ship.system_hp:
			if target_ship.system_hp[sys] > 0.0:
				active_systems.append(sys)
		if not active_systems.is_empty():
			var hit_sys : ShipData.SystemType = active_systems.pick_random()
			target_ship.apply_system_damage(hit_sys, damage)
			SignalBus.add_to_log.emit("%s %s took %.1f damage (%.0f HP left)." % [label, ShipData.SystemType.keys()[hit_sys], damage, target_ship.system_hp[hit_sys]])
			return

	var living_crew : Array[CrewData] = target_crew.filter(func(c : CrewData) -> bool: return c.current_state != CrewData.CrewState.DEAD)
	if not living_crew.is_empty():
		var victim : CrewData = living_crew.pick_random()
		var crew_dmg : float = damage * 0.45
		victim.resolve_action(CrewData.ActionType.TAKE_DAMAGE, victim.current_cell, {"damage": crew_dmg})
		SignalBus.add_to_log.emit("%s crew member %s hit by hull shrapnel for %.1f damage!" % [label, victim.crew_name, crew_dmg])

func _get_phase_g_vector(ship : ShipData, ops : Dictionary) -> Vector2i:
	if ship.helm_stance_order == ShipData.HelmStance.HOLD_STEADY:
		return Vector2i.ZERO
	match current_system_state:
		SystemState.HELM:
			var y_drift : int = [-1, 0, 1].pick_random() if ops.get(ShipData.SystemType.HELM, null) != null else 0
			return Vector2i(-2, y_drift)
		SystemState.WEAPONS:
			return Vector2i(-1, 0) if ship.weapon_order == ShipData.ShipWeaponType.RAILGUN else Vector2i.ZERO
	return Vector2i.ZERO


func _update_ai_orders_for_phase(ai_ship : ShipData, phase : SystemState) -> void:
	if ai_ship == null:
		return

	match phase:
		SystemState.GENERATOR:
			ai_ship.power_orders[ShipData.SystemType.HELM] = ShipData.PowerMode.BOOST
			ai_ship.power_orders[ShipData.SystemType.SENSORS] = ShipData.PowerMode.MAINTAIN
			ai_ship.power_orders[ShipData.SystemType.WEAPONS] = ShipData.PowerMode.MAINTAIN

		SystemState.SENSORS:
			ai_ship.sensor_order = ShipData.SensorMode.WEAPONS_LOCK

		SystemState.HELM:
			# nav_advantage < 0 favors the opponent; >= 0 favors the player
			if nav_advantage < 0.0:
				ai_ship.helm_range_order = ShipData.RangeBand.CLOSE
			else:
				ai_ship.helm_range_order = ShipData.RangeBand.FAR
			ai_ship.helm_stance_order = ShipData.HelmStance.HOLD_STEADY

		SystemState.WEAPONS:
			var band : ShipData.RangeBand = get_current_range_band()
			match band:
				ShipData.RangeBand.CLOSE:
					ai_ship.weapon_order = ShipData.ShipWeaponType.PDC
				ShipData.RangeBand.MID:
					ai_ship.weapon_order = ShipData.ShipWeaponType.RAILGUN
				ShipData.RangeBand.FAR:
					ai_ship.weapon_order = ShipData.ShipWeaponType.TORPEDO


func _check_combat_transitions(match_manager_ref : MatchManager) -> bool:
	var own_alive : bool = match_manager_ref.own_crew.any(func(c : CrewData) -> bool: return c.current_state != CrewData.CrewState.DEAD)
	var enemy_alive : bool = match_manager_ref.other_crew.any(func(c : CrewData) -> bool: return c.current_state != CrewData.CrewState.DEAD)

	if not own_alive or not enemy_alive:
		SignalBus.match_over.emit()
		return true

	if match_manager_ref.other_ship.is_disabled():
		disabled_ship = match_manager_ref.other_ship
		var failed_sys : ShipData.SystemType =  match_manager_ref.other_ship.get_disabled_critical_system()
		if failed_sys == ShipData.SystemType.HELM:
			SignalBus.add_to_log.emit("Opponent's Helm was destroyed — ship dead in the water! Initiating boarding!")
		else:
			SignalBus.add_to_log.emit("Opponent's Generator was destroyed — ship disabled! Initiating boarding!")
		SignalBus.ship_disabled.emit()
		return true

	if match_manager_ref.own_ship.is_disabled():
		disabled_ship = match_manager_ref.own_ship
		var failed_sys : ShipData.SystemType = match_manager_ref.own_ship.get_disabled_critical_system()
		if failed_sys == ShipData.SystemType.HELM:
			SignalBus.add_to_log.emit("Your Helm was destroyed — ship dead in the water! Initiating boarding!")
		else:
			SignalBus.add_to_log.emit("Your Generator was destroyed — ship disabled! Initiating boarding!")
		SignalBus.ship_disabled.emit()
		return true

	return false

func _process_ongoing_repairs(ship : ShipData, roster : Array[CrewData]) -> void:
	if not is_instance_valid(ship) or not is_instance_valid(match_manager_ref):
		return

	for crew : CrewData in roster:
		if not is_instance_valid(crew) or crew.current_state != CrewData.CrewState.REPAIRING or crew.current_cell == null:
			continue

		var adj_cells : Array[CellData] = match_manager_ref.get_adjacent_cells(crew.current_cell.world_coords)
		var target_sys_cell : CellData = null
		for candidate : CellData in [crew.current_cell] + adj_cells:
			if crew.is_damaged_system_cell(candidate, ship):
				target_sys_cell = candidate
				break

		# No damaged system left in reach (fully repaired or destroyed): return crew to IDLE
		if target_sys_cell == null:
			crew.current_state = CrewData.CrewState.IDLE
			SignalBus.add_to_log.emit("%s finished repairs." % crew.crew_name)
			continue

		# Apply this round's automatic repair tick
		var sys_type : ShipData.SystemType = ShipData.CELL_TO_SYSTEM_TYPE[target_sys_cell.cell_type]
		var repair_amount : float = 12.0 + (crew.stats[GameData.StatType.GENERATORS] * 0.20)
		ship.repair_system(sys_type, repair_amount)
		var new_hp : int = int(ship.system_hp[sys_type])
		SignalBus.add_to_log.emit("%s repaired %s to %d%%." % [
			crew.crew_name,
			ShipData.SystemType.keys()[sys_type].capitalize(),
			new_hp,
		])

		# If topped off to 100%, immediately free the crew member for next turn's orders
		if ship.system_hp[sys_type] >= 100.0:
			crew.current_state = CrewData.CrewState.IDLE
			SignalBus.add_to_log.emit("%s fully restored %s!" % [
				crew.crew_name,
				ShipData.SystemType.keys()[sys_type].capitalize(),
			])
