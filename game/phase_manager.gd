extends Node
class_name PhaseManager

const MAX_BOARDING_TURNS : int = 15

const BASE_MANEUVER_DURATION : float = 1.25 # x 1.5

const BASE_STAR_IMPULSE_BOOST : float = 260.0
const BASE_STAR_IMPULSE_CUT : float = 140.0 * 0.5

const BASE_SPEED_MULT_OFFENSE : float = 4.6
const BASE_TURN_TWIST_MOD_OFFENSE : float = 0.73 # max angle rad (43 deg) for star streak bends

const BASE_SPEED_MULT_DEFENSE : float = 4.0 * 1.5
const BASE_SWING_DEFENSE : float = 1.35 * 1.5 # oscillation TAU*2.2
const BASE_TURN_TWIST_MOD_DEFENSE : float = 0.65 * 2.0
const BASE_SPEED_MULT_STEADY : float = 1.6
const BASE_TURN_TWIST_MOD_STEADY : float = 0.12
const BASE_TURN_TWIST_VERTICAL : float = PI * 0.5 # 90 deg

const BASE_SPEED_MULT_SLEW_RAILGUN : float = 9.5
const BASE_STAR_IMPULSE_SLEW_RAILGUN : float = 380.0
const BASE_SLEW_IN_DURATION_RAILGUN : float = 0.20 * 4.0
const BASE_STAR_IMPULSE_FIRE_RAILGUN : float = 340.0
const BASE_SLEW_OUT_DURATION_RAILGUN : float = 0.24 * 4.0

const BASE_RESOLUTION_CADENCE : float = 0.20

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
	ShipData.ShipWeaponType.NONE :	 0.0,
	ShipData.ShipWeaponType.PDC:     14.0,
	ShipData.ShipWeaponType.RAILGUN: 26.0,
	ShipData.ShipWeaponType.TORPEDO: 34.0,
}

# Weapon effectiveness by RangeBand: [CLOSE, MID, FAR]
const WEAPON_RANGE_EFFICIENCY : Dictionary[ShipData.ShipWeaponType, Array] = {
	ShipData.ShipWeaponType.NONE:    [0.0, 0.0, 0.0],
	ShipData.ShipWeaponType.PDC:     [1.35, 0.55, 0.15],
	ShipData.ShipWeaponType.RAILGUN: [0.50, 1.35, 0.45],
	ShipData.ShipWeaponType.TORPEDO: [0.15, 0.70, 1.30],
}
const WEAPON_CYCLE_BEATS : Dictionary[ShipData.ShipWeaponType, float] = {
	ShipData.ShipWeaponType.NONE:    2.50,
	ShipData.ShipWeaponType.PDC:     1.35, # Fires almost every beat when boosted/manned
	ShipData.ShipWeaponType.RAILGUN: 2.35, # Heavy capacitor charge (~2 beats)
	ShipData.ShipWeaponType.TORPEDO: 2.50, # Tube reload (~2-3 beats)
}

var engagement_distance : float = 85.0  # Starts in FAR (67..100)
var radar_norm_pos : Vector2 = Vector2(-0.88, 0.0)
var own_weapon_cd : float = 2.50
var own_weapon_cd_max : float = 2.50
var enemy_weapon_cd : float = 2.50
var enemy_weapon_cd_max : float = 2.50
var _last_own_weapon : ShipData.ShipWeaponType = ShipData.ShipWeaponType.NONE
var _last_enemy_weapon : ShipData.ShipWeaponType = ShipData.ShipWeaponType.NONE
var player_withdrew : bool = false


var current_system_state : SystemState = SystemState.NONE:
	set(value):
		if value == current_system_state:
			#if OS.is_debug_build():
			#	print("System state did not change: ", _system_string(current_system_state))
			return
		else:
			#if OS.is_debug_build():
			#	print("System state changed from " + _system_string(current_system_state) + " to " + _system_string(value))
			current_system_state = value
			
		
var current_crew_state : CrewState = CrewState.NONE:
	set(value):
		if value == current_crew_state:
			#if OS.is_debug_build():
			#	print("Crew state did not change: ", _crew_string(current_crew_state))
			return
		else:
			#if OS.is_debug_build():
			#	print("Crew state changed from " + _crew_string(current_crew_state) + " to " + _crew_string(value))
			current_crew_state = value

#var engagement_distance : float = 55.0  # 0..33 = CLOSE, 34..66 = MID, 67..100 = FAR
var nav_advantage : float = 0.0         # + favors Player, - favors Opponent (-50 to +50)
var boarding_turns_remaining : int = MAX_BOARDING_TURNS
var disabled_ship : ShipData = null

var match_manager_ref : MatchManager = null
var turn_manager_ref : TurnManager = null
var _resolving_system_phase : bool = false

var enemy_bearing_rad : float = -PI * 0.5    # 0 = ahead (right on screen, up on radar)
#var radar_norm_pos : Vector2 = Vector2(-0.58, 0.0)
var _flank_side : float = 1.0                # +1.0 starboard, -1.0 port
var _maneuver_elapsed : float = 0.0
var _maneuver_duration : float = 0.65
var _maneuver_start_bearing : float = -PI * 0.5
var _maneuver_target_bearing : float = -PI * 0.5
var _maneuver_start_radar_pos : Vector2 = Vector2(-0.58, 0.0)
var _maneuver_target_radar_pos : Vector2 = Vector2(-0.58, 0.0)
var _maneuver_swing_phase : float = 0.0
var _is_railgun_slewing : bool = false


var active_torpedoes : Array[Dictionary] = []
var _next_torpedo_id : int = 1

func _ready() -> void:
	var _err : Error = OK
	_err = SignalBus.resolve_phase_requested.connect(_on_resolve_phase_requested) as Error
	_err = SignalBus.request_boarding_withdraw.connect(_on_request_boarding_withdraw)  as Error
	if OS.is_debug_build():
		_err = SignalBus.debug_disable_self.connect(_on_debug_disable_self)  as Error
		_err = SignalBus.debug_disable_other.connect(_on_debug_disable_other)  as Error
		_err = SignalBus.debug_win.connect(_on_debug_win)  as Error
		_err = SignalBus.debug_lose.connect(_on_debug_lose)  as Error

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
			active_torpedoes.clear()
			SignalBus.radar_torpedoes_updated.emit(active_torpedoes)
			player_withdrew = false
			engagement_distance = 85.0
			nav_advantage = 0.0
			enemy_bearing_rad = -PI * 0.5
			radar_norm_pos = _bearing_to_radar_pos(enemy_bearing_rad, 0.88)
			_last_own_weapon = ShipData.ShipWeaponType.NONE
			_last_enemy_weapon = ShipData.ShipWeaponType.NONE
			own_weapon_cd_max = WEAPON_CYCLE_BEATS[ShipData.ShipWeaponType.NONE]
			own_weapon_cd = own_weapon_cd_max
			enemy_weapon_cd_max = WEAPON_CYCLE_BEATS[ShipData.ShipWeaponType.NONE]
			enemy_weapon_cd = enemy_weapon_cd_max
			current_crew_state = CrewState.NONE
			if is_instance_valid(turn_manager_ref):
				turn_manager_ref.reset()
			SignalBus.weapon_cooldown_updated.emit(0.0, false, ShipData.ShipWeaponType.NONE, 0.0, false, ShipData.ShipWeaponType.NONE)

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
			active_torpedoes.clear()
			SignalBus.radar_torpedoes_updated.emit(active_torpedoes)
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
	_begin_maneuver_motion(match_manager_ref.own_ship)
	await get_tree().create_timer(_maneuver_duration).timeout
	_finish_maneuver_motion()
	await _advance_active_torpedoes()
	await get_tree().create_timer(BASE_RESOLUTION_CADENCE).timeout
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

	# 5. Apply G-Forces to unrestrained crew on both ships (skipped if Helm stance is HOLD_STEADY & Helm intact)
	var own_g : Vector2i = _get_phase_g_vector(match_manager_ref.own_ship, own_ops, own_power)
	if own_g != Vector2i.ZERO:
		var own_g_mag : int = maxi(absi(own_g.x), absi(own_g.y))
		SignalBus.add_to_log.emit("Our ship pulling %dG maneuver." % own_g_mag)
		await turn_manager_ref.apply_g_force_displacement(match_manager_ref.own_ship, match_manager_ref.own_crew, own_g)

	var enemy_g : Vector2i = _get_phase_g_vector(match_manager_ref.other_ship, enemy_ops, enemy_power)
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
	var prev_adv : float = nav_advantage
	var prev_dist : float = engagement_distance
	nav_advantage *= 0.90 # decay

	var own_helm_raw : float = _get_op_skill(own_ops, ShipData.SystemType.HELM, GameData.StatType.HELMESMANSHIP) * own_power[ShipData.SystemType.HELM]
	var enemy_helm_raw : float = _get_op_skill(enemy_ops, ShipData.SystemType.HELM, GameData.StatType.HELMESMANSHIP) * enemy_power[ShipData.SystemType.HELM]
	var own_helm_score : float = own_helm_raw
	var enemy_helm_score : float = enemy_helm_raw

	var own_sensor_score : float = _get_op_skill(own_ops, ShipData.SystemType.SENSORS, GameData.StatType.SENSORS) * own_power[ShipData.SystemType.SENSORS]
	var enemy_sensor_score : float = _get_op_skill(enemy_ops, ShipData.SystemType.SENSORS, GameData.StatType.SENSORS) * enemy_power[ShipData.SystemType.SENSORS]

	# Sensor Jamming debuffs opponent helm effectiveness
	var own_jam_mult : float = 1.0
	var enemy_jam_mult : float = 1.0
	if own_ship.sensor_order == ShipData.SensorMode.JAMMING:
		enemy_jam_mult = maxf(0.4, 1.0 - (own_sensor_score / 150.0))
		enemy_helm_score *= enemy_jam_mult
	if enemy_ship.sensor_order == ShipData.SensorMode.JAMMING:
		own_jam_mult = maxf(0.4, 1.0 - (enemy_sensor_score / 150.0))
		own_helm_score *= own_jam_mult

	if own_ship.helm_stance_order == ShipData.HelmStance.HOLD_STEADY:
		own_helm_score *= 0.25
	if enemy_ship.helm_stance_order == ShipData.HelmStance.HOLD_STEADY:
		enemy_helm_score *= 0.25
	if own_ship.helm_stance_order == ShipData.HelmStance.DEFENSIVE_JINK:
		own_helm_score *= 0.65
	if enemy_ship.helm_stance_order == ShipData.HelmStance.DEFENSIVE_JINK:
		enemy_helm_score *= 0.65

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

	SignalBus.emit_roll_log("Maneuver", {
		"own_helm": "%.1f (raw %.1f, jam x%.2f)" % [own_helm_score, own_helm_raw, own_jam_mult],
		"enemy_helm": "%.1f (raw %.1f, jam x%.2f)" % [enemy_helm_score, enemy_helm_raw, enemy_jam_mult],
		"stance_x": stance_bonus,
		"band_x": swing_mult,
		"adv": "%+.1f -> %+.1f (%+.1f)" % [prev_adv, nav_advantage, advantage_delta],
		"dist": "%.0f -> %.0f" % [prev_dist, engagement_distance],
	})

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
	if own_ship.weapon_order != _last_own_weapon:
		var was_unarmed : bool = (_last_own_weapon == ShipData.ShipWeaponType.NONE)
		_last_own_weapon = own_ship.weapon_order
		own_weapon_cd_max = float(WEAPON_CYCLE_BEATS.get(own_ship.weapon_order, 2.0))
		own_weapon_cd = own_weapon_cd_max if was_unarmed else minf(own_weapon_cd, own_weapon_cd_max)

	if other_ship.weapon_order != _last_enemy_weapon:
		var was_unarmed : bool = (_last_enemy_weapon == ShipData.ShipWeaponType.NONE)
		_last_enemy_weapon = other_ship.weapon_order
		enemy_weapon_cd_max = float(WEAPON_CYCLE_BEATS.get(other_ship.weapon_order, 2.0))
		enemy_weapon_cd = enemy_weapon_cd_max if was_unarmed else minf(enemy_weapon_cd, enemy_weapon_cd_max)

	# 1. Advance & fire Player weapons
	var own_rate : float = _get_weapon_rearm_rate(own_ship, own_ops, own_power)
	if own_rate > 0.0:
		own_weapon_cd = maxf(0.0, own_weapon_cd - own_rate)
		if own_weapon_cd <= 0.0:
			var did_fire : bool = await _fire_ship_weapon_volley(own_ship, other_ship, other_crew, own_ops, enemy_ops, own_power, enemy_power, true)
			if did_fire:
				own_weapon_cd_max = float(WEAPON_CYCLE_BEATS.get(own_ship.weapon_order, 2.0))
				own_weapon_cd = own_weapon_cd_max
	await get_tree().create_timer(BASE_RESOLUTION_CADENCE).timeout
	# 2. Advance & fire Enemy weapons
	if not other_ship.is_disabled():
		var enemy_rate : float = _get_weapon_rearm_rate(other_ship, enemy_ops, enemy_power)
		if enemy_rate > 0.0:
			enemy_weapon_cd = maxf(0.0, enemy_weapon_cd - enemy_rate)
			if enemy_weapon_cd <= 0.0:
				var did_fire : bool = await _fire_ship_weapon_volley(other_ship, own_ship, own_crew, enemy_ops, own_ops, enemy_power, own_power, false)
				if did_fire:
					enemy_weapon_cd_max = float(WEAPON_CYCLE_BEATS.get(other_ship.weapon_order, 2.0))
					enemy_weapon_cd = enemy_weapon_cd_max

	_emit_weapon_cooldown_state(own_ship, other_ship, own_ops, enemy_ops, own_power, enemy_power)


func _find_interceptable_torpedo(defender_is_player : bool) -> Dictionary:
	var best_torp : Dictionary = {}
	var lowest_turns : int = 999
	for torp : Dictionary in active_torpedoes:
		# Enemy torpedoes relative to defender
		if bool(torp["from_player"]) == defender_is_player:
			continue
		var turns_left : int = int(torp.get("turns_left", 99))
		if turns_left <= 2 and turns_left < lowest_turns:
			lowest_turns = turns_left
			best_torp = torp
	return best_torp


func _attempt_pdc_intercept(
	defender : ShipData,
	def_ops : Dictionary,
	def_power : Dictionary,
	defender_is_player : bool,
	torp : Dictionary,
	terminal_last_ditch : bool
) -> bool:
	var def_weap_power : float = float(def_power.get(ShipData.SystemType.WEAPONS, 0.0))
	var def_gunnery : float = _get_op_skill(def_ops, ShipData.SystemType.WEAPONS, GameData.StatType.SHIP_WEAPONS)
	var turns_left : int = int(torp.get("turns_left", 1))

	# 2 turns out = low outer-perimeter chance; 1 turn out / terminal = high last-ditch chance
	var base_chance : float = 0.68 if (terminal_last_ditch or turns_left <= 1) else 0.24
	var intercept_chance : float = (base_chance + (def_gunnery * 0.0028)) * clampf(def_weap_power, 0.55, 1.35)
	if defender.sensor_order in [ShipData.SensorMode.WEAPONS_LOCK, ShipData.SensorMode.DEFENSIVE_ECM]:
		intercept_chance += 0.10

	var min_cap : float = 0.25 if (terminal_last_ditch or turns_left <= 1) else 0.10
	var max_cap : float = 0.92 if (terminal_last_ditch or turns_left <= 1) else 0.55
	var clamped_pdc : float = clampf(intercept_chance, min_cap, max_cap)
	var pdc_roll : float = randf()
	var shot_down : bool = pdc_roll <= clamped_pdc

	var def_label : String = "Our" if defender_is_player else "Enemy"
	var atk_label : String = "enemy" if defender_is_player else "our"

	if is_instance_valid(match_manager_ref):
		var torp_r : float = clampf(float(torp.get("current_r", 0.3)), 0.12, 0.90)
		var torp_bearing : float = float(torp.get("bearing_rad", enemy_bearing_rad))
		var torp_radar_pos : Vector2 = Vector2.from_angle(torp_bearing - PI * 0.5) * torp_r
		SignalBus.radar_volley_fired.emit(ShipData.ShipWeaponType.PDC, defender_is_player, torp_radar_pos, shot_down)
		await match_manager_ref.spawn_ship_weapon_vfx(ShipData.ShipWeaponType.PDC, defender_is_player, null, shot_down)

	var roll_payload : Dictionary = {
		"roll": "%.2f <= %.2f" % [pdc_roll, clamped_pdc],
		"gunnery": def_gunnery,
		"pwr": def_weap_power,
		"result": "DESTROYED" if shot_down else "MISSED",
	}

	if shot_down:
		var idx : int = active_torpedoes.find(torp)
		if idx != -1:
			active_torpedoes.remove_at(idx)
			SignalBus.radar_torpedoes_updated.emit(active_torpedoes)
		SignalBus.add_to_log.emit("%s PDCs intercepted and destroyed %s Torpedo (%s)!" % [
			def_label,
			atk_label,
			"terminal defense" if (terminal_last_ditch or turns_left <= 1) else "long-range flak",
		])
		SignalBus.emit_roll_log("%s PDC Intercept" % def_label, roll_payload)
		return true

	SignalBus.add_to_log.emit("%s PDC flak missed incoming Torpedo (%d turn%s out)!" % [
		def_label,
		maxi(1, turns_left),
		"" if turns_left <= 1 else "s",
	])
	SignalBus.emit_roll_log("%s PDC Intercept" % def_label, roll_payload)
	return false


func _fire_ship_weapon_volley(
	attacker : ShipData,
	defender : ShipData,
	defender_crew : Array[CrewData],
	atk_ops : Dictionary,
	def_ops : Dictionary,
	atk_power : Dictionary,
	def_power : Dictionary,
	is_player_firing : bool
) -> bool:
	if attacker.system_hp[ShipData.SystemType.WEAPONS] <= 0.0:
		return false

	var weap_power : float = float(atk_power.get(ShipData.SystemType.WEAPONS, 0.0))
	if weap_power <= 0.0:
		return false

	var weapon_type : ShipData.ShipWeaponType = attacker.weapon_order
	if weapon_type == ShipData.ShipWeaponType.NONE:
		return false

	var band : ShipData.RangeBand = get_current_range_band()

	# PDC Logic: Prioritize incoming torpedoes <= 2 turns out; hold offensive fire at FAR range
	if weapon_type == ShipData.ShipWeaponType.PDC:
		var threat_torp : Dictionary = _find_interceptable_torpedo(is_player_firing)
		if not threat_torp.is_empty():
			await _attempt_pdc_intercept(attacker, atk_ops, atk_power, is_player_firing, threat_torp, false)
			return true
		if band == ShipData.RangeBand.FAR:
			# Hold ready at 100% charge until range closes or a torpedo enters the 2-turn envelope
			return false

	# Torpedoes launch as multi-turn tracked ordnance
	if weapon_type == ShipData.ShipWeaponType.TORPEDO:
		_launch_torpedo_salvo(is_player_firing)
		return true

	var weap_skill : float = _get_op_skill(atk_ops, ShipData.SystemType.WEAPONS, GameData.StatType.SHIP_WEAPONS)
	var signed_adv : float = clampf((nav_advantage if is_player_firing else -nav_advantage) / 50.0, -1.0, 1.0)
	var atk_sensors : float = _get_op_skill(atk_ops, ShipData.SystemType.SENSORS, GameData.StatType.SENSORS) * float(atk_power.get(ShipData.SystemType.SENSORS, 1.0))
	var def_sensors : float = _get_op_skill(def_ops, ShipData.SystemType.SENSORS, GameData.StatType.SENSORS) * float(def_power.get(ShipData.SystemType.SENSORS, 1.0))
	var hardware_factor : float = (0.60 + clampf(weap_skill / 100.0, 0.0, 1.0) * 0.40) * clampf(weap_power, 0.50, 1.35)

	var hit_chance : float = 0.65
	var sys_dmg : float = 20.0
	var crew_dmg : float = 20.0

	match weapon_type:
		ShipData.ShipWeaponType.PDC:
			var range_base : float = 0.90 if band == ShipData.RangeBand.CLOSE else 0.38
			hit_chance = (range_base * hardware_factor) + (signed_adv * 0.22)
			if attacker.sensor_order == ShipData.SensorMode.WEAPONS_LOCK:
				hit_chance += 0.12 + (atk_sensors * 0.0012)
			if defender.sensor_order == ShipData.SensorMode.DEFENSIVE_ECM:
				hit_chance -= 0.14 + (def_sensors * 0.0015)
			elif defender.sensor_order == ShipData.SensorMode.JAMMING:
				hit_chance -= 0.10 + (def_sensors * 0.0012)
			if defender.helm_stance_order == ShipData.HelmStance.DEFENSIVE_JINK:
				hit_chance -= 0.14
			sys_dmg = 12.0 * clampf(weap_power, 0.6, 1.35)
			crew_dmg = 34.0 * clampf(weap_power, 0.6, 1.35)

		ShipData.ShipWeaponType.RAILGUN:
			var range_base : float = 0.16 if band == ShipData.RangeBand.CLOSE else (0.56 if band == ShipData.RangeBand.MID else 0.36)
			hit_chance = (range_base * hardware_factor) + (signed_adv * 0.3)
			if attacker.sensor_order == ShipData.SensorMode.WEAPONS_LOCK:
				hit_chance += 0.06
			if defender.sensor_order in [ShipData.SensorMode.DEFENSIVE_ECM, ShipData.SensorMode.JAMMING]:
				hit_chance -= 0.05
			if defender.helm_stance_order == ShipData.HelmStance.DEFENSIVE_JINK:
				hit_chance -= 0.12
			sys_dmg = 44.0 * clampf(weap_power, 0.6, 1.35)
			crew_dmg = 36.0 * clampf(weap_power, 0.6, 1.35)

	var clamped_hit : float = clampf(hit_chance, 0.08, 0.96)
	var hit_roll : float = randf()
	var did_hit : bool = hit_roll <= clamped_hit
	var target_sys : ShipData.SystemType = _pick_target_system(defender)
	var target_cell : CellData = _get_system_cell(defender, target_sys)

	var atk_label : String = "Our" if is_player_firing else "Enemy"
	var weap_name : String = ShipData.ShipWeaponType.keys()[weapon_type]
	var sys_name : String = ShipData.SystemType.keys()[target_sys].capitalize()

	if is_instance_valid(match_manager_ref):
		if not is_player_firing and target_cell != null:
			match_manager_ref.focus_camera_on_world_pos(match_manager_ref.world_to_local_pos(target_cell.world_coords), Vector2.INF, 0.20)

		var pre_shot_bearing : float = enemy_bearing_rad
		var pre_shot_radar : Vector2 = radar_norm_pos
		var did_railgun_slew : bool = is_player_firing and weapon_type == ShipData.ShipWeaponType.RAILGUN
		#edits
		var bearing_delta : float = angle_difference(pre_shot_bearing, 0.0)
		var slew_scale : float = clampf(absf(bearing_delta) / (PI * 0.5), 0.45, 2.0)
		var slew_in_dur : float = BASE_SLEW_IN_DURATION_RAILGUN * slew_scale
		var slew_out_dur : float = BASE_SLEW_OUT_DURATION_RAILGUN * slew_scale
		# Enemy UP (-bearing) -> ship turns UP -> stars streak DOWN (-PI/2); Enemy DOWN -> stars streak UP (+PI/2)
		var vertical_twist_in : float = -signf(bearing_delta) * BASE_TURN_TWIST_VERTICAL if absf(bearing_delta) > 0.01 else BASE_TURN_TWIST_VERTICAL

		if did_railgun_slew:
			_is_railgun_slewing = true
			var aim_pos : Vector2 = _bearing_to_radar_pos(0.0, _get_band_radius_mult())
			var slew_in : Tween = create_tween()
			slew_in.tween_method(func(p : float) -> void:
				var streak_env : float = sin(p * PI)
				enemy_bearing_rad = wrapf(lerp_angle(pre_shot_bearing, 0.0, p), -PI, PI)
				radar_norm_pos = pre_shot_radar.lerp(aim_pos, p)
				SignalBus.star_maneuver_updated.emit(true, vertical_twist_in * streak_env, lerpf(1.0, BASE_SPEED_MULT_SLEW_RAILGUN, streak_env))
				SignalBus.tactical_kinematics_updated.emit(enemy_bearing_rad, nav_advantage, radar_norm_pos)
			, 0.0, 1.0, slew_in_dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
			await slew_in.finished
			SignalBus.star_maneuver_updated.emit(false, 0.0, 1.0)
			await get_tree().create_timer(BASE_RESOLUTION_CADENCE * 0.75).timeout
			SignalBus.star_impulse_requested.emit(Vector2.RIGHT, BASE_STAR_IMPULSE_FIRE_RAILGUN)

		SignalBus.radar_volley_fired.emit(weapon_type, is_player_firing, radar_norm_pos, did_hit)
		await match_manager_ref.spawn_ship_weapon_vfx(weapon_type, is_player_firing, target_cell, did_hit)

		if did_railgun_slew:
			# Let the horizontal recoil kick clear before starting the vertical return slew
			await get_tree().create_timer(BASE_RESOLUTION_CADENCE).timeout
			var aim_pos : Vector2 = radar_norm_pos
			var slew_out : Tween = create_tween()
			slew_out.tween_method(func(p : float) -> void:
				var streak_env : float = sin(p * PI)
				enemy_bearing_rad = wrapf(lerp_angle(0.0, pre_shot_bearing, p), -PI, PI)
				radar_norm_pos = aim_pos.lerp(pre_shot_radar, p)
				SignalBus.star_maneuver_updated.emit(true, -vertical_twist_in * streak_env, lerpf(1.0, BASE_SPEED_MULT_DEFENSE, streak_env))
				SignalBus.tactical_kinematics_updated.emit(enemy_bearing_rad, nav_advantage, radar_norm_pos)
			, 0.0, 1.0, slew_out_dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
			await slew_out.finished
			SignalBus.star_maneuver_updated.emit(false, 0.0, 1.0)
			_is_railgun_slewing = false


	if weapon_type == ShipData.ShipWeaponType.RAILGUN and is_instance_valid(turn_manager_ref):
		var atk_roster : Array[CrewData] = match_manager_ref.own_crew if is_player_firing else match_manager_ref.other_crew
		var ship_label : String = "Our" if is_player_firing else "Enemy"
		var weap_mode : ShipData.PowerMode = attacker.power_orders.get(ShipData.SystemType.WEAPONS, ShipData.PowerMode.BOOST)
		var recoil_g : int = 1 if weap_mode == ShipData.PowerMode.CUT else (2 if weap_mode == ShipData.PowerMode.MAINTAIN else 3)
		SignalBus.add_to_log.emit("%s Railgun recoil slams the deck (-%dG)!" % [ship_label, recoil_g])
		await turn_manager_ref.apply_g_force_displacement(attacker, atk_roster, Vector2i(-recoil_g, 0))
	var volley_roll_data : Dictionary = {
		"roll": "%.2f <= %.2f" % [hit_roll, clamped_hit],
		"band": ShipData.RangeBand.find_key(band),
		"hw_x": hardware_factor,
		"adv": signed_adv,
		"target": sys_name,
		"result": "HIT" if did_hit else "MISS",
	}

	if not did_hit:
		SignalBus.add_to_log.emit("%s %s missed!" % [atk_label, weap_name])
		SignalBus.emit_roll_log("%s %s" % [atk_label, weap_name], volley_roll_data)
		return true

	defender.apply_system_damage(target_sys, sys_dmg)
	SignalBus.add_to_log.emit("%s %s hit %s for %.0f system damage (%d%% HP)!" % [
		atk_label,
		weap_name,
		sys_name,
		sys_dmg,
		int(defender.system_hp[target_sys]),
	])
	SignalBus.emit_roll_log("%s %s" % [atk_label, weap_name], volley_roll_data)

	_apply_compartment_shrapnel(target_cell, defender_crew, crew_dmg)
	return true

func _get_weapon_rearm_rate(ship : ShipData, ops : Dictionary, power : Dictionary) -> float:
	if ship.weapon_order == ShipData.ShipWeaponType.NONE:
		return 0.0
	if ship.system_hp[ShipData.SystemType.WEAPONS] <= 0.0:
		return 0.0
	var weap_power : float = float(power.get(ShipData.SystemType.WEAPONS, 0.0))
	if weap_power <= 0.0:
		return 0.0
	# Requires a living operator at the Weapons station to rearm/re-aim continuously
	if not ops.has(ShipData.SystemType.WEAPONS):
		return 0.0

	var skill : float = _get_op_skill(ops, ShipData.SystemType.WEAPONS, GameData.StatType.SHIP_WEAPONS)
	var skill_mult : float = 0.65 + (clampf(skill / 100.0, 0.0, 1.0) * 0.45)
	return skill_mult * clampf(weap_power, 0.50, 1.45)


func _emit_weapon_cooldown_state(
	own_ship : ShipData,
	other_ship : ShipData,
	own_ops : Dictionary,
	enemy_ops : Dictionary,
	own_power : Dictionary,
	enemy_power : Dictionary
) -> void:
	var own_prog : float = 1.0 - clampf(own_weapon_cd / maxf(0.1, own_weapon_cd_max), 0.0, 1.0)
	var enemy_prog : float = 1.0 - clampf(enemy_weapon_cd / maxf(0.1, enemy_weapon_cd_max), 0.0, 1.0)
	var own_next_rate : float = _get_weapon_rearm_rate(own_ship, own_ops, own_power)
	var enemy_next_rate : float = _get_weapon_rearm_rate(other_ship, enemy_ops, enemy_power)
	var own_ready : bool = own_next_rate > 0.0 and own_weapon_cd <= own_next_rate
	var enemy_ready : bool = enemy_next_rate > 0.0 and enemy_weapon_cd <= enemy_next_rate
	SignalBus.weapon_cooldown_updated.emit(own_prog, own_ready, own_ship.weapon_order, enemy_prog, enemy_ready, other_ship.weapon_order)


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

func _get_phase_g_vector(ship : ShipData, ops : Dictionary, effective_power : Dictionary) -> Vector2i:
	if ship == null:
		return Vector2i.ZERO
	if current_system_state != SystemState.HELM and ship.system_hp.get(ShipData.SystemType.HELM, 0.0) > 0.0:
		return Vector2i.ZERO

	var has_helm_op : bool = ops.get(ShipData.SystemType.HELM, null) != null
	var helm_eff : float = float(effective_power.get(ShipData.SystemType.HELM, 1.0))
	return ship.compute_helm_grid_g_vector(has_helm_op, helm_eff)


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
			if nav_advantage < 0.0:
				ai_ship.helm_range_order = ShipData.RangeBand.CLOSE
			else:
				ai_ship.helm_range_order = ShipData.RangeBand.FAR

			var incoming_torp : bool = active_torpedoes.any(func(t : Dictionary) -> bool: return bool(t["from_player"]))
			if incoming_torp or nav_advantage > 20.0:
				ai_ship.helm_stance_order = ShipData.HelmStance.DEFENSIVE_JINK
			elif absf(engagement_distance - (15.0 if ai_ship.helm_range_order == ShipData.RangeBand.CLOSE else 85.0)) <= 10.0 and absf(nav_advantage) < 10.0:
				ai_ship.helm_stance_order = ShipData.HelmStance.HOLD_STEADY
			else:
				ai_ship.helm_stance_order = ShipData.HelmStance.OFFENSIVE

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
		var prev_hp : int = int(ship.system_hp[sys_type])
		var gen_stat : float = crew.stats[GameData.StatType.GENERATORS]
		var repair_amount : float = 12.0 + (gen_stat * 0.20)
		ship.repair_system(sys_type, repair_amount)
		var new_hp : int = int(ship.system_hp[sys_type])
		SignalBus.add_to_log.emit("%s repaired %s to %d%%." % [
			crew.crew_name,
			ShipData.SystemType.keys()[sys_type].capitalize(),
			new_hp,
		])
		SignalBus.emit_roll_log("Auto-Repair", {
			"crew": crew.crew_name,
			"gen_stat": gen_stat,
			"repaired": "+%.1f HP (%d%% -> %d%%)" % [repair_amount, prev_hp, new_hp],
		})

		# If topped off to 100%, immediately free the crew member for next turn's orders
		if ship.system_hp[sys_type] >= 100.0:
			crew.current_state = CrewData.CrewState.IDLE
			SignalBus.add_to_log.emit("%s fully restored %s!" % [
				crew.crew_name,
				ShipData.SystemType.keys()[sys_type].capitalize(),
			])
# Replace _process() and _update_tactical_kinematics() in PhaseManager.gd:
func _process(delta : float) -> void:
	if is_resolving_system_phase() and not _is_railgun_slewing:
		_update_tactical_kinematics(delta)


func _get_settled_bearing_for_advantage(adv : float, flank : float) -> float:
	# +50 -> 0.0 (dead ahead), 0 -> +/-PI*0.5 (abeam), -50 -> +/-PI (astern)
	var norm_adv : float = clampf(adv / 50.0, -1.0, 1.0)
	var abs_bearing : float = lerpf(PI, 0.0, (norm_adv + 1.0) * 0.5)
	return wrapf(abs_bearing * flank, -PI, PI)


func _get_band_radius_mult() -> float:
	match get_current_range_band():
		ShipData.RangeBand.CLOSE:
			return 0.28
		ShipData.RangeBand.MID:
			return 0.58
	return 0.88


func _bearing_to_radar_pos(bearing_rad : float, radius_mult : float) -> Vector2:
	# Radar forward is UP (-PI/2)
	return Vector2.from_angle(bearing_rad - PI * 0.5) * radius_mult


func _begin_maneuver_motion(own_ship : ShipData) -> void:
	_maneuver_elapsed = 0.0
	_maneuver_duration = BASE_MANEUVER_DURATION # 0.65
	_maneuver_start_bearing = enemy_bearing_rad
	_maneuver_start_radar_pos = radar_norm_pos
	_maneuver_swing_phase = randf() * TAU

	# Offensive maneuvers can cut straight across the ship's nose/stern to the opposite flank
	if own_ship.helm_stance_order == ShipData.HelmStance.OFFENSIVE and randf() < 0.70:
		_flank_side *= -1.0
	elif own_ship.helm_stance_order == ShipData.HelmStance.DEFENSIVE_JINK and randf() < 0.45:
		_flank_side *= -1.0

	var radius_mult : float = _get_band_radius_mult()
	_maneuver_target_bearing = _get_settled_bearing_for_advantage(nav_advantage, _flank_side)
	_maneuver_target_radar_pos = _bearing_to_radar_pos(_maneuver_target_bearing, radius_mult)

	# Trigger starfield impulse when Helm surges or cuts thrust
	#if own_ship.helm_stance_order != ShipData.HelmStance.DEFENSIVE_JINK:
	var helm_mode : ShipData.PowerMode = own_ship.power_orders.get(ShipData.SystemType.HELM, ShipData.PowerMode.BOOST)
	if helm_mode == ShipData.PowerMode.BOOST:
		SignalBus.star_impulse_requested.emit(Vector2.LEFT, BASE_STAR_IMPULSE_BOOST)
	elif helm_mode == ShipData.PowerMode.CUT:
		SignalBus.star_impulse_requested.emit(Vector2.RIGHT, BASE_STAR_IMPULSE_CUT)


func _update_tactical_kinematics(delta : float) -> void:
	if not is_instance_valid(match_manager_ref) or match_manager_ref.own_ship == null:
		return

	_maneuver_elapsed = minf(_maneuver_elapsed + delta, _maneuver_duration)
	var t : float = clampf(_maneuver_elapsed / maxf(0.01, _maneuver_duration), 0.0, 1.0)
	var smooth_t : float = ease(t, 0.6)#-1.6)#smoothstep(0.0, 1.0, t)
	var stance : ShipData.HelmStance = match_manager_ref.own_ship.helm_stance_order
	var turn_twist : float = 0.0
	var speed_mult : float = 2.2

	match stance:
		ShipData.HelmStance.OFFENSIVE:
			# Linear Cartesian cut straight across the radar disc without riding the outer ring
			radar_norm_pos = _maneuver_start_radar_pos.lerp(_maneuver_target_radar_pos, smooth_t)
			if radar_norm_pos.length_squared() > 0.0004:
				enemy_bearing_rad = wrapf(radar_norm_pos.angle() + PI * 0.5, -PI, PI)
			else:
				enemy_bearing_rad = lerpf(_maneuver_start_bearing, _maneuver_target_bearing, smooth_t)
			turn_twist = sin(t * PI) * BASE_TURN_TWIST_MOD_OFFENSE * _flank_side
			speed_mult = BASE_SPEED_MULT_OFFENSE

		ShipData.HelmStance.DEFENSIVE_JINK:
			var decel_t : float = ease(t, 0.45)
			radar_norm_pos = _maneuver_start_radar_pos.lerp(_maneuver_target_radar_pos, decel_t)
			if radar_norm_pos.length_squared() > 0.0004:
				enemy_bearing_rad = wrapf(radar_norm_pos.angle() + PI * 0.5, -PI, PI)
			else:
				enemy_bearing_rad = lerp_angle(_maneuver_start_bearing, _maneuver_target_bearing, decel_t)
			turn_twist = -sin(t * PI) * BASE_TURN_TWIST_MOD_DEFENSE * _flank_side
			speed_mult = lerpf(BASE_SPEED_MULT_DEFENSE, 1.0, t)



		ShipData.HelmStance.HOLD_STEADY:
			# Smooth, steady flight glide
			enemy_bearing_rad = wrapf(lerp_angle(_maneuver_start_bearing, _maneuver_target_bearing, smooth_t), -PI, PI)
			radar_norm_pos = _bearing_to_radar_pos(enemy_bearing_rad, _get_band_radius_mult())
			turn_twist = sin(t * PI) * BASE_TURN_TWIST_MOD_STEADY
			speed_mult = BASE_SPEED_MULT_STEADY

	SignalBus.star_maneuver_updated.emit(true, turn_twist, speed_mult)
	SignalBus.tactical_kinematics_updated.emit(enemy_bearing_rad, nav_advantage, radar_norm_pos)


func _finish_maneuver_motion() -> void:
	enemy_bearing_rad = _maneuver_target_bearing
	radar_norm_pos = _maneuver_target_radar_pos
	SignalBus.star_maneuver_updated.emit(false, 0.0, 1.0)
	SignalBus.tactical_kinematics_updated.emit(enemy_bearing_rad, nav_advantage, radar_norm_pos)
# ==============================================================================
# TORPEDO TRACKING, PDC INTERCEPT, & DETONATION
# ==============================================================================

func _launch_torpedo_salvo(is_player_firing : bool) -> void:
	var band : ShipData.RangeBand = get_current_range_band()
	if band == ShipData.RangeBand.CLOSE:
		SignalBus.add_to_log.emit("%s cannot lock Torpedoes at Close range!" % ("Our crew" if is_player_firing else "Enemy"))
		return

	var turns_to_impact : int = 2 if band == ShipData.RangeBand.MID else 3
	var band_r : float = _get_band_radius_mult()
	var spawn_r : float = 0.0 if is_player_firing else band_r
	var step_r : float = (band_r / float(turns_to_impact)) * (1.0 if is_player_firing else -1.0)

	active_torpedoes.append({
		"id": _next_torpedo_id,
		"from_player": is_player_firing,
		"spawn_r": spawn_r,
		"current_r": spawn_r,
		"step_r": step_r,
		"bearing_rad": enemy_bearing_rad,
		"turns_left": turns_to_impact,
		"degraded_guidance": band == ShipData.RangeBand.MID,
	})
	_next_torpedo_id += 1
	SignalBus.radar_torpedoes_updated.emit(active_torpedoes)
	SignalBus.add_to_log.emit("%s launched a Torpedo (%d turns to impact)!" % [
		"We" if is_player_firing else "WARNING: Enemy",
		turns_to_impact,
	])


func _advance_active_torpedoes() -> void:
	if active_torpedoes.is_empty():
		return

	for i : int in range(active_torpedoes.size() - 1, -1, -1):
		var torp : Dictionary = active_torpedoes[i]
		var is_player : bool = bool(torp["from_player"])
		torp["turns_left"] = int(torp["turns_left"]) - 1
		torp["bearing_rad"] = enemy_bearing_rad
		torp["current_r"] = clampf(float(torp["current_r"]) + float(torp["step_r"]), 0.0, 0.88)

		if int(torp["turns_left"]) <= 0:
			active_torpedoes.remove_at(i)
			SignalBus.radar_torpedoes_updated.emit(active_torpedoes)
			var atk : ShipData = match_manager_ref.own_ship if is_player else match_manager_ref.other_ship
			var def : ShipData = match_manager_ref.other_ship if is_player else match_manager_ref.own_ship
			var def_crew : Array[CrewData] = match_manager_ref.other_crew if is_player else match_manager_ref.own_crew
			await _detonate_torpedo_impact(atk, def, def_crew, is_player, bool(torp["degraded_guidance"]))
		else:
			SignalBus.radar_torpedoes_updated.emit(active_torpedoes)

func _detonate_torpedo_impact(
	attacker : ShipData,
	defender : ShipData,
	defender_crew : Array[CrewData],
	is_player_firing : bool,
	degraded_guidance : bool
) -> void:
	if not is_instance_valid(attacker) or not is_instance_valid(defender):
		return

	var atk_ops : Dictionary = _snapshot_operators(attacker)
	var def_ops : Dictionary = _snapshot_operators(defender)
	var atk_power : Dictionary = attacker.get_effective_system_power(_get_op_skill(atk_ops, ShipData.SystemType.GENERATOR, GameData.StatType.GENERATORS))
	var def_power : Dictionary = defender.get_effective_system_power(_get_op_skill(def_ops, ShipData.SystemType.GENERATOR, GameData.StatType.GENERATORS))

	var atk_label : String = "Our" if is_player_firing else "Enemy"
	var def_label : String = "Enemy" if is_player_firing else "Our"

	var defender_is_player : bool = not is_player_firing
	var def_rearm_rate : float = _get_weapon_rearm_rate(defender, def_ops, def_power)
	if defender.weapon_order == ShipData.ShipWeaponType.PDC and def_rearm_rate > 0.0:
		var def_cd : float = own_weapon_cd if defender_is_player else enemy_weapon_cd
		if def_cd <= def_rearm_rate:
			# Consume the PDC burst so it cannot fire twice this turn
			if defender_is_player:
				own_weapon_cd_max = float(WEAPON_CYCLE_BEATS[ShipData.ShipWeaponType.PDC])
				own_weapon_cd = own_weapon_cd_max
			else:
				enemy_weapon_cd_max = float(WEAPON_CYCLE_BEATS[ShipData.ShipWeaponType.PDC])
				enemy_weapon_cd = enemy_weapon_cd_max

			var dummy_torp : Dictionary = {
				"current_r": 0.15 if defender_is_player else 0.85,
				"bearing_rad": enemy_bearing_rad,
				"turns_left": 1,
			}
			var shot_down : bool = await _attempt_pdc_intercept(defender, def_ops, def_power, defender_is_player, dummy_torp, true)
			if shot_down:
				return

	# 2. Guidance vs. Sensor Jamming & Evasive Jinks
	var hit_chance : float = 0.62 if degraded_guidance else 0.90
	var signed_adv : float = clampf((nav_advantage if is_player_firing else -nav_advantage) / 50.0, -1.0, 1.0)
	hit_chance += signed_adv * 0.06

	var atk_sensors : float = _get_op_skill(atk_ops, ShipData.SystemType.SENSORS, GameData.StatType.SENSORS) * float(atk_power.get(ShipData.SystemType.SENSORS, 1.0))
	var def_sensors : float = _get_op_skill(def_ops, ShipData.SystemType.SENSORS, GameData.StatType.SENSORS) * float(def_power.get(ShipData.SystemType.SENSORS, 1.0))

	if attacker.sensor_order == ShipData.SensorMode.WEAPONS_LOCK:
		hit_chance += 0.12 + (atk_sensors * 0.0015)
	if defender.sensor_order == ShipData.SensorMode.DEFENSIVE_ECM:
		hit_chance -= 0.26 + (def_sensors * 0.0028)
	elif defender.sensor_order == ShipData.SensorMode.JAMMING:
		hit_chance -= 0.20 + (def_sensors * 0.0022)

	if defender.helm_stance_order == ShipData.HelmStance.DEFENSIVE_JINK and defender.system_hp[ShipData.SystemType.HELM] > 0.0:
		var def_helm_power : float = float(def_power.get(ShipData.SystemType.HELM, 1.0))
		hit_chance -= 0.24 * clampf(def_helm_power, 0.5, 1.35)

	var clamped_torp_hit : float = clampf(hit_chance, 0.08, 0.95)
	var torp_roll : float = randf()
	var did_hit : bool = torp_roll <= clamped_torp_hit
	var target_sys : ShipData.SystemType = _pick_target_system(defender)
	var target_cell : CellData = _get_system_cell(defender, target_sys)
	var sys_name : String = ShipData.SystemType.keys()[target_sys].capitalize()

	if is_instance_valid(match_manager_ref):
		if not is_player_firing and target_cell != null:
			match_manager_ref.focus_camera_on_world_pos(match_manager_ref.world_to_local_pos(target_cell.world_coords), Vector2.INF, 0.20)
		await match_manager_ref.spawn_ship_weapon_vfx(ShipData.ShipWeaponType.TORPEDO, is_player_firing, target_cell, did_hit)

	var torp_roll_data : Dictionary = {
		"roll": "%.2f <= %.2f" % [torp_roll, clamped_torp_hit],
		"degraded": degraded_guidance,
		"def_sensor": ShipData.SensorMode.find_key(defender.sensor_order),
		"def_stance": ShipData.HelmStance.find_key(defender.helm_stance_order),
		"target": sys_name,
		"result": "HIT" if did_hit else "MISS",
	}

	if not did_hit:
		SignalBus.add_to_log.emit("%s Torpedo lost lock and missed!" % atk_label)
		SignalBus.emit_roll_log("%s Torpedo" % atk_label, torp_roll_data)
		return

	if not is_player_firing:
		SignalBus.star_impulse_requested.emit(Vector2.from_angle(enemy_bearing_rad + PI * 0.5), BASE_STAR_IMPULSE_BOOST + 20.0)

	var atk_weap_power : float = clampf(float(atk_power.get(ShipData.SystemType.WEAPONS, 1.0)), 0.6, 1.35)
	var sys_dmg : float = 56.0 * atk_weap_power
	defender.apply_system_damage(target_sys, sys_dmg)
	SignalBus.add_to_log.emit("%s Torpedo detonated on %s for %.0f system damage (%d%% HP)!" % [
		atk_label,
		sys_name,
		sys_dmg,
		int(defender.system_hp[target_sys]),
	])
	SignalBus.emit_roll_log("%s Torpedo" % atk_label, torp_roll_data)

	_apply_compartment_shrapnel(target_cell, defender_crew, 22.0)


func _pick_target_system(defender : ShipData) -> ShipData.SystemType:
	var candidate_systems : Array[ShipData.SystemType] = [
		ShipData.SystemType.GENERATOR,
		ShipData.SystemType.SENSORS,
		ShipData.SystemType.HELM,
		ShipData.SystemType.WEAPONS,
	]
	var online_systems : Array[ShipData.SystemType] = candidate_systems.filter(func(s : ShipData.SystemType) -> bool:
		return defender.system_hp[s] > 0.0
	)
	return (online_systems if not online_systems.is_empty() else candidate_systems).pick_random()


func _get_system_cell(ship : ShipData, sys : ShipData.SystemType) -> CellData:
	var target_station_type : CellData.CellType = ShipData.SYSTEM_TO_CELL_TYPE[sys]
	for cell : CellData in ship.cells:
		if cell.cell_type == target_station_type:
			return cell
	return null


func _apply_compartment_shrapnel(target_cell : CellData, defender_crew : Array[CrewData], crew_dmg : float) -> void:
	if target_cell == null or not is_instance_valid(match_manager_ref):
		return
	var blast_cells : Array[CellData] = match_manager_ref.get_adjacent_cells(target_cell.world_coords)
	blast_cells.append(target_cell)
	for crew : CrewData in defender_crew:
		if is_instance_valid(crew) and crew.current_state != CrewData.CrewState.DEAD and blast_cells.has(crew.current_cell):
			var died : bool = crew.apply_damage(crew_dmg)
			if died:
				SignalBus.add_to_log.emit("%s was killed by hull shrapnel!" % crew.crew_name)
				if is_instance_valid(turn_manager_ref):
					turn_manager_ref.record_crew_death(crew)
			SignalBus.emit_roll_log("Shrapnel", {
				"crew": crew.crew_name,
				"raw_dmg": crew_dmg,
				"hp_left": "%.0f" % maxf(0.0, crew.current_health),
			})

func can_player_withdraw_from_boarding() -> bool:
	if current_system_state != SystemState.BOARDING or not is_instance_valid(match_manager_ref) or disabled_ship == match_manager_ref.own_ship:
		return false

	var any_alive : bool = false
	for crew : CrewData in match_manager_ref.own_crew:
		if not is_instance_valid(crew) or crew.current_state == CrewData.CrewState.DEAD:
			continue
		any_alive = true
		if crew.current_cell == null:
			return false
		var wc : Vector2i = crew.current_cell.world_coords
		# Own ship occupies local world coords (0..GRID_WIDTH-1, 0..GRID_HEIGHT-1)
		if wc.x < 0 or wc.x >= ShipData.GRID_WIDTH or wc.y < 0 or wc.y >= ShipData.GRID_HEIGHT:
			return false

	return any_alive


func _on_request_boarding_withdraw() -> void:
	if not can_player_withdraw_from_boarding():
		SignalBus.request_sfx.emit(GameManager.SFXType.INVALID)
		return
	player_withdrew = true
	boarding_turns_remaining = 0
	SignalBus.add_to_log.emit("All crew aboard — disengaged airlocks and withdrew! Boarding ended in a Draw.")
	SignalBus.match_over.emit()

# recycle
			#var damping : float = pow(1.0 - t, 1.6)
			#var jink_angle : float = _maneuver_swing_phase + t * TAU * 2.2
			#var swing : float = sin(jink_angle) * BASE_SWING_DEFENSE * damping
			#var base_bearing : float = lerp_angle(_maneuver_start_bearing, _maneuver_target_bearing, smooth_t)
			#enemy_bearing_rad = wrapf(base_bearing + swing, -PI, PI)
			#radar_norm_pos = _bearing_to_radar_pos(enemy_bearing_rad, _get_band_radius_mult())

			# Snap rotational velocity to straight vertical (+/- PI/2) during jink reversals, then settle at the end
			#var rot_wave : float = clampf(cos(jink_angle) * 2.6, -1.0, 1.0)
			#var end_settle : float = ease(t, 0.6)#1.0 - smoothstep(0.78, 1.0, t)
			#turn_twist = rot_wave * BASE_TURN_TWIST_VERTICAL * end_settle
			#speed_mult = lerpf(1.0, BASE_SPEED_MULT_DEFENSE, end_settle)
			#var damping : float = pow(1.0 - t, 1.6)
			#var swing : float = sin(_maneuver_swing_phase + t * TAU * 2.2) * BASE_SWING_DEFENSE * damping
			#var base_bearing : float = lerp_angle(_maneuver_start_bearing, _maneuver_target_bearing, smooth_t)
			#enemy_bearing_rad = wrapf(base_bearing + swing, -PI, PI)
			#radar_norm_pos = _bearing_to_radar_pos(enemy_bearing_rad, _get_band_radius_mult())
			#turn_twist = swing * BASE_TURN_TWIST_MOD_DEFENSE
			#speed_mult = BASE_SPEED_MULT_DEFENSE
		#if did_railgun_slew:
		#	_is_railgun_slewing = true
		#	var aim_pos : Vector2 = _bearing_to_radar_pos(0.0, _get_band_radius_mult())
		#	var slew_in : Tween = create_tween()
		#	slew_in.tween_method(func(p : float) -> void:
		#		enemy_bearing_rad = wrapf(lerp_angle(pre_shot_bearing, 0.0, p), -PI, PI)
		#		radar_norm_pos = pre_shot_radar.lerp(aim_pos, p)
		#		SignalBus.tactical_kinematics_updated.emit(enemy_bearing_rad, nav_advantage, radar_norm_pos)
		#	, 0.0, 1.0, BASE_SLEW_IN_DURATION_RAILGUN).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		#	await slew_in.finished
		#	SignalBus.star_impulse_requested.emit(Vector2.RIGHT, BASE_STAR_IMPULSE_RAILGUN)
		#await get_tree().create_timer(0.18).timeout
		#SignalBus.radar_volley_fired.emit(weapon_type, is_player_firing, radar_norm_pos, did_hit)
		#await match_manager_ref.spawn_ship_weapon_vfx(weapon_type, is_player_firing, target_cell, did_hit)
#
		#if did_railgun_slew:
		#	var aim_pos : Vector2 = radar_norm_pos
		#	var slew_out : Tween = create_tween()
		#	slew_out.tween_method(func(p : float) -> void:
		#		enemy_bearing_rad = wrapf(lerp_angle(0.0, pre_shot_bearing, p), -PI, PI)
		#		radar_norm_pos = aim_pos.lerp(pre_shot_radar, p)
		#		SignalBus.tactical_kinematics_updated.emit(enemy_bearing_rad, nav_advantage, radar_norm_pos)
		#	, 0.0, 1.0, BASE_SLEW_OUT_DURATION_RAILGUN).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		#	await slew_out.finished
		#	_is_railgun_slewing = false
#func _resolve_ship_combat(
#	own_ship : ShipData,
#	other_ship : ShipData,
#	own_crew : Array[CrewData],
#	other_crew : Array[CrewData],
#	own_ops : Dictionary,
#	enemy_ops : Dictionary,
#	own_power : Dictionary,
#	enemy_power : Dictionary
#) -> void:
#	# Sync cycle max if the player or AI switched weapon modes
#	if own_ship.weapon_order != _last_own_weapon:
#		var was_unarmed : bool = (_last_own_weapon == ShipData.ShipWeaponType.NONE)
#		_last_own_weapon = own_ship.weapon_order
#		own_weapon_cd_max = float(WEAPON_CYCLE_BEATS.get(own_ship.weapon_order, 2.0))
#		own_weapon_cd = own_weapon_cd_max if was_unarmed else minf(own_weapon_cd, own_weapon_cd_max)
#
#	if other_ship.weapon_order != _last_enemy_weapon:
#		var was_unarmed : bool = (_last_enemy_weapon == ShipData.ShipWeaponType.NONE)
#		_last_enemy_weapon = other_ship.weapon_order
#		enemy_weapon_cd_max = float(WEAPON_CYCLE_BEATS.get(other_ship.weapon_order, 2.0))
#		enemy_weapon_cd = enemy_weapon_cd_max if was_unarmed else minf(enemy_weapon_cd, enemy_weapon_cd_max)
#
#	# 1. Advance & fire Player weapons if manned, intact, and powered
#	var own_rate : float = _get_weapon_rearm_rate(own_ship, own_ops, own_power)
#	if own_rate > 0.0:
#		own_weapon_cd = maxf(0.0, own_weapon_cd - own_rate)
#		if own_weapon_cd <= 0.0:
#			await _fire_ship_weapon_volley(own_ship, other_ship, other_crew, own_ops, enemy_ops, own_power, enemy_power, true)
#			own_weapon_cd_max = float(WEAPON_CYCLE_BEATS.get(own_ship.weapon_order, 2.0))
#			own_weapon_cd = own_weapon_cd_max
#
#	# 2. Advance & fire Enemy weapons if still operational
#	if not other_ship.is_disabled():
#		var enemy_rate : float = _get_weapon_rearm_rate(other_ship, enemy_ops, enemy_power)
#		if enemy_rate > 0.0:
#			enemy_weapon_cd = maxf(0.0, enemy_weapon_cd - enemy_rate)
#			if enemy_weapon_cd <= 0.0:
#				await _fire_ship_weapon_volley(other_ship, own_ship, own_crew, enemy_ops, own_ops, enemy_power, own_power, false)
#				enemy_weapon_cd_max = float(WEAPON_CYCLE_BEATS.get(other_ship.weapon_order, 2.0))
#				enemy_weapon_cd = enemy_weapon_cd_max
#
#	_emit_weapon_cooldown_state(own_ship, other_ship, own_ops, enemy_ops, own_power, enemy_power)

#func _fire_ship_weapon_volley(
#	attacker : ShipData,
#	defender : ShipData,
#	defender_crew : Array[CrewData],
#	atk_ops : Dictionary,
#	def_ops : Dictionary,
#	atk_power : Dictionary,
#	def_power : Dictionary,
#	is_player_firing : bool
#) -> void:
#	if attacker.system_hp[ShipData.SystemType.WEAPONS] <= 0.0:
#		return
#
#	var weap_power : float = float(atk_power.get(ShipData.SystemType.WEAPONS, 0.0))
#	if weap_power <= 0.0:
#		return
#
#	var weapon_type : ShipData.ShipWeaponType = attacker.weapon_order
#
#	# Torpedoes launch as multi-turn tracked ordnance and roll accuracy/intercept on impact
#	if weapon_type == ShipData.ShipWeaponType.TORPEDO:
#		_launch_torpedo_salvo(is_player_firing)
#		return
#
#	var band : ShipData.RangeBand = get_current_range_band()
#	var weap_skill : float = _get_op_skill(atk_ops, ShipData.SystemType.WEAPONS, GameData.StatType.SHIP_WEAPONS)
#	var signed_adv : float = clampf((nav_advantage if is_player_firing else -nav_advantage) / 50.0, -1.0, 1.0)
#	var atk_sensors : float = _get_op_skill(atk_ops, ShipData.SystemType.SENSORS, GameData.StatType.SENSORS) * float(atk_power.get(ShipData.SystemType.SENSORS, 1.0))
#	var def_sensors : float = _get_op_skill(def_ops, ShipData.SystemType.SENSORS, GameData.StatType.SENSORS) * float(def_power.get(ShipData.SystemType.SENSORS, 1.0))
#
#	# Base hardware floor (0.60) + up to +0.40 from operator gunnery skill, scaled by weapon power
#	var hardware_factor : float = (0.60 + clampf(weap_skill / 100.0, 0.0, 1.0) * 0.40) * clampf(weap_power, 0.50, 1.35)
#
#	var hit_chance : float = 0.65
#	var sys_dmg : float = 20.0
#	var crew_dmg : float = 20.0
#
#	match weapon_type:
#		ShipData.ShipWeaponType.PDC:
#			var range_base : float = 0.9 if band == ShipData.RangeBand.CLOSE else (0.38 if band == ShipData.RangeBand.MID else 0.08)
#			hit_chance = (range_base * hardware_factor) + (signed_adv * 0.22)
#			if attacker.sensor_order == ShipData.SensorMode.WEAPONS_LOCK:
#				hit_chance += 0.12 + (atk_sensors * 0.0012)
#			if defender.sensor_order == ShipData.SensorMode.DEFENSIVE_ECM:
#				hit_chance -= 0.14 + (def_sensors * 0.0015)
#			elif defender.sensor_order == ShipData.SensorMode.JAMMING:
#				hit_chance -= 0.10 + (def_sensors * 0.0012)
#			if defender.helm_stance_order == ShipData.HelmStance.DEFENSIVE_JINK:
#				hit_chance -= 0.14
#			# PDCs penetrate hulls to shred crew, dealing light system damage
#			sys_dmg = 12.0 * clampf(weap_power, 0.6, 1.35)
#			crew_dmg = 34.0 * clampf(weap_power, 0.6, 1.35)
#
#		ShipData.ShipWeaponType.RAILGUN:
#			var range_base : float = 0.16 if band == ShipData.RangeBand.CLOSE else (0.56 if band == ShipData.RangeBand.MID else 0.36)
#			# Low base accuracy, heavily boosted by positioning advantage, minimally affected by jamming/ECM
#			hit_chance = (range_base * hardware_factor) + (signed_adv * 0.42)
#			if attacker.sensor_order == ShipData.SensorMode.WEAPONS_LOCK:
#				hit_chance += 0.06
#			if defender.sensor_order in [ShipData.SensorMode.DEFENSIVE_ECM, ShipData.SensorMode.JAMMING]:
#				hit_chance -= 0.05
#			if defender.helm_stance_order == ShipData.HelmStance.DEFENSIVE_JINK:
#				hit_chance -= 0.12
#			# High damage to both systems and crew
#			sys_dmg = 44.0 * clampf(weap_power, 0.6, 1.35)
#			crew_dmg = 36.0 * clampf(weap_power, 0.6, 1.35)
#
#	var did_hit : bool = randf() <= clampf(hit_chance, 0.08, 0.96)
#
#	var target_sys : ShipData.SystemType = _pick_target_system(defender)
#	var target_cell : CellData = _get_system_cell(defender, target_sys)
#
#	var atk_label : String = "Our" if is_player_firing else "Enemy"
#	var weap_name : String = ShipData.ShipWeaponType.keys()[weapon_type]
#	var sys_name : String = ShipData.SystemType.keys()[target_sys].capitalize()
#
#	if is_instance_valid(match_manager_ref):
#		if not is_player_firing and target_cell != null:
#			match_manager_ref.focus_camera_on_world_pos(match_manager_ref.world_to_local_pos(target_cell.world_coords), Vector2.INF, 0.20)
#
#		var pre_shot_bearing : float = enemy_bearing_rad
#		var pre_shot_radar : Vector2 = radar_norm_pos
#		var did_railgun_slew : bool = is_player_firing and weapon_type == ShipData.ShipWeaponType.RAILGUN
#
#		if did_railgun_slew:
#			_is_railgun_slewing = true
#			var aim_pos : Vector2 = _bearing_to_radar_pos(0.0, _get_band_radius_mult())
#			var slew_in : Tween = create_tween()
#			slew_in.tween_method(func(p : float) -> void:
#				enemy_bearing_rad = wrapf(lerp_angle(pre_shot_bearing, 0.0, p), -PI, PI)
#				radar_norm_pos = pre_shot_radar.lerp(aim_pos, p)
#				SignalBus.tactical_kinematics_updated.emit(enemy_bearing_rad, nav_advantage, radar_norm_pos)
#			, 0.0, 1.0, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
#			await slew_in.finished
#			SignalBus.star_impulse_requested.emit(Vector2.RIGHT, 340.0)
#
#		SignalBus.radar_volley_fired.emit(weapon_type, is_player_firing, radar_norm_pos, did_hit)
#		await match_manager_ref.spawn_ship_weapon_vfx(weapon_type, is_player_firing, target_cell, did_hit)
#
#		if did_railgun_slew:
#			var aim_pos : Vector2 = radar_norm_pos
#			var slew_out : Tween = create_tween()
#			slew_out.tween_method(func(p : float) -> void:
#				enemy_bearing_rad = wrapf(lerp_angle(0.0, pre_shot_bearing, p), -PI, PI)
#				radar_norm_pos = aim_pos.lerp(pre_shot_radar, p)
#				SignalBus.tactical_kinematics_updated.emit(enemy_bearing_rad, nav_advantage, radar_norm_pos)
#			, 0.0, 1.0, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
#			await slew_out.finished
#			_is_railgun_slewing = false
#
#	# Railgun firing slams the attacker's unrestrained crew backward (-X) regardless of hit/miss
#	if weapon_type == ShipData.ShipWeaponType.RAILGUN and is_instance_valid(turn_manager_ref):
#		var atk_roster : Array[CrewData] = match_manager_ref.own_crew if is_player_firing else match_manager_ref.other_crew
#		var ship_label : String = "Our" if is_player_firing else "Enemy"
#		SignalBus.add_to_log.emit("%s Railgun recoil slams the deck (-2G)!" % ship_label)
#		await turn_manager_ref.apply_g_force_displacement(attacker, atk_roster, Vector2i(-2, 0))
#
#	if not did_hit:
#		SignalBus.add_to_log.emit("%s %s missed!" % [atk_label, weap_name])
#		return
#
#	defender.apply_system_damage(target_sys, sys_dmg)
#	SignalBus.add_to_log.emit("%s %s hit %s for %.0f system damage (%d%% HP)!" % [
#		atk_label,
#		weap_name,
#		sys_name,
#		sys_dmg,
#		int(defender.system_hp[target_sys]),
#	])
#
#	_apply_compartment_shrapnel(target_cell, defender_crew, crew_dmg)
