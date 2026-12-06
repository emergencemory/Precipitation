extends MarginContainer
class_name SystemAction

const SUBTEXT_FONT_SIZE : int = 9
const SUBTEXT_COLOR : Color = Color(0.84, 0.83, 0.90, 0.92)
const GOOD_COLOR : Color = Color(0.45, 0.95, 0.65, 0.95)
const WARN_COLOR : Color = Color(1.0, 0.68, 0.32, 0.98)

# ==============================================================================
# DATA-DRIVEN ORDER DEFINITIONS
# ==============================================================================

const POWER_CONFIG : Dictionary = {
	ShipData.PowerMode.CUT: {
		"label": "Cut Power",
		"tip": "Cut Power (50%): Diverts 50% reactor output to Boosted systems (or Maintained systems if none are boosted).",
	},
	ShipData.PowerMode.MAINTAIN: {
		"label": "Maintain",
		"tip": "Maintain (100%): Baseline allocation. Receives Cut surplus & operator overdrive if no systems are Boosted.",
	},
	ShipData.PowerMode.BOOST: {
		"label": "Boost",
		"tip": "Boost (100%+): Priority recipient of Cut power and Generator operator overdrive.",
	},
}

const SENSOR_CONFIG : Dictionary = {
	ShipData.SensorMode.DEFENSIVE_ECM: {
		"label": "Defensive ECM",
		"summary": "Spoofs enemy guidance & reduces incoming hit chance.",
		"tip": "Defensive ECM: Spoofs enemy guidance & reduces incoming hit chance.",
	},
	ShipData.SensorMode.JAMMING: {
		"label": "Sensor Jamming",
		"summary": "Disrupts enemy Helm tracking and torpedo lock.",
		"tip": "Sensor Jamming: Disrupts enemy Helm tracking and torpedo lock.",
	},
	ShipData.SensorMode.WEAPONS_LOCK: {
		"label": "Weapons Lock",
		"summary": "Sharpens target solution to boost outgoing accuracy.",
		"tip": "Weapons Lock: Sharpens target solution to boost outgoing accuracy.",
	},
}

const RANGE_CONFIG : Dictionary = {
	ShipData.RangeBand.CLOSE: {
		"label": "Target Range: Close",
		"tip": "Close Range: Optimal for PDCs; rapid advantage swings; Torpedoes locked out.",
	},
	ShipData.RangeBand.MID: {
		"label": "Target Range: Mid",
		"tip": "Mid Range: Optimal for Railguns; balanced advantage swings; 2-turn Torpedoes.",
	},
	ShipData.RangeBand.FAR: {
		"label": "Target Range: Far",
		"tip": "Far Range: Optimal for 3-turn Torpedoes; slow advantage swings.",
	},
}

const STANCE_CONFIG : Dictionary = {
	ShipData.HelmStance.OFFENSIVE: {
		"label": "Stance: Offensive",
		"tip": "Offensive Burn: High G-force; aggressive flanking cuts for +Advantage gain.",
	},
	ShipData.HelmStance.DEFENSIVE_JINK: {
		"label": "Stance: Defensive Jinks",
		"tip": "Defensive Jinks: High G-force; erratic evasive swings to dodge incoming fire.",
	},
	ShipData.HelmStance.HOLD_STEADY: {
		"label": "Stance: Hold Steady",
		"tip": "Hold Steady: 0 G-force so unbuckled crew can move and repair safely.",
	},
}

const WEAPON_CONFIG : Dictionary = {
	ShipData.ShipWeaponType.PDC: {
		"label": "PDC",
		"summary": "Point-defense & close-range flak; prioritizes incoming Torpedoes.",
		"tip": "PDC: High crew penetration, low system damage. Prioritizes incoming Torpedoes. Cannot hit enemy ship at Far range.",
	},
	ShipData.ShipWeaponType.RAILGUN: {
		"label": "Railgun",
		"summary": "Heavy kinetic slug; scales with Advantage & resists ECM.",
		"tip": "Railgun: High system & crew damage. Low base accuracy, heavily boosted by Advantage, resists ECM/Jamming.",
	},
	ShipData.ShipWeaponType.TORPEDO: {
		"label": "Torpedo",
		"summary": "Guided warhead (2 turns Mid, 3 turns Far; locked at Close).",
		"tip": "Torpedo: Heavy system damage + shrapnel. Invalid at Close; 2 turns at Mid (degraded lock); 3 turns at Far (high accuracy).",
	},
}

# ==============================================================================

@onready var vbox : VBoxContainer = $PanelContainer/VBoxContainer
@onready var accept_button : Button = $PanelContainer/VBoxContainer/HBoxContainer/AcceptButton
@onready var hbox : HBoxContainer = $PanelContainer/VBoxContainer/HBoxContainer

var debug_lose : Button = null
var debug_win : Button = null

var dynamic_container : VBoxContainer = null
var active_ship : ShipData = null
var enemy_ship : ShipData = null
var active_system : PhaseManager.SystemState = PhaseManager.SystemState.NONE
var current_range_band : ShipData.RangeBand = ShipData.RangeBand.MID
var nav_advantage : float = 0.0
var gen_skill : float = 10.0

var _eval_label : Label = null
var _detail_label : Label = null
var _gen_readout_labels : Dictionary[ShipData.SystemType, Label] = {}
var _gen_dropdowns : Dictionary[ShipData.SystemType, OptionButton] = {}
var _turn_manager_ref : TurnManager = null
var _base_accept_text : String = "Accept"

func _ready() -> void:
	var err : Error = accept_button.pressed.connect(_on_accept_button_pressed)
	if err != OK and OS.is_debug_build():
		printerr("System Action failed to connect accept button signal")

	if not accept_button.text.is_empty():
		_base_accept_text = accept_button.text

	dynamic_container = VBoxContainer.new()
	dynamic_container.name = "DynamicControls"
	dynamic_container.add_theme_constant_override("separation", 4)
	vbox.add_child(dynamic_container)
	vbox.move_child(dynamic_container, hbox.get_index())

	SignalBus.bind_turn_manager.connect(_on_bind_turn_manager)
	SignalBus.select_crew.connect(_on_select_crew_changed)
	var settings_node : Node = get_node_or_null("/root/GlobalSettings")
	if is_instance_valid(settings_node) and settings_node.has_signal("input_mode_changed"):
		settings_node.input_mode_changed.connect(_refresh_accept_button_label)

	_refresh_accept_button_label()


func _on_bind_turn_manager(turn_manager : TurnManager) -> void:
	_turn_manager_ref = turn_manager
	_refresh_accept_button_label()


func _on_select_crew_changed(_crew_data : CrewData) -> void:
	_refresh_accept_button_label()


func _is_controlling_character() -> bool:
	return is_instance_valid(_turn_manager_ref) and is_instance_valid(_turn_manager_ref.selected_crew)


func _get_hotkey_display(action_name : StringName) -> String:
	var use_controller : bool = (GlobalSettings.current_control_mode == GlobalSettings.ControlMode.CONTROLLER)
	var binding_dict : Dictionary[String, Array] = (
		GlobalSettings.controller_inputs
		if use_controller else
		GlobalSettings.mouse_keyboard_inputs
	)
	var tokens : Array = binding_dict.get(String(action_name), [])
	if tokens.is_empty():
		return ""
	var ev : InputEvent = GlobalSettings.create_input_event_from_string(str(tokens[0]))
	if ev == null:
		return ""
	return GlobalSettings.format_event_display_string(ev)


func _refresh_accept_button_label() -> void:
	if not is_instance_valid(accept_button):
		return

	if _is_controlling_character():
		var hud_key : String = _get_hotkey_display(&"focus_hud")
		if hud_key.is_empty():
			hud_key = _get_hotkey_display(&"cancel")
		accept_button.text = "%s (refocus - %s)" % [_base_accept_text, hud_key] if not hud_key.is_empty() else _base_accept_text
	else:
		var exec_key : String = _get_hotkey_display(&"execute")
		accept_button.text = "%s [%s]" % [_base_accept_text, exec_key] if not exec_key.is_empty() else _base_accept_text

func _can_accept_hud_hotkeys() -> bool:
	if not visible or not is_inside_tree():
		return false
	var parent_hud : CanvasItem = get_parent() as CanvasItem
	if is_instance_valid(parent_hud) and not parent_hud.visible:
		return false
	return true


func _unhandled_input(event : InputEvent) -> void:
	if not _can_accept_hud_hotkeys():
		return

	if not _is_controlling_character() and event.is_action_pressed("execute"):
		_on_accept_button_pressed()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("cancel"):
		accept_button.grab_focus()
		get_viewport().set_input_as_handled()
#func _unhandled_input(event: InputEvent) -> void:
#	if self.is_visible_in_tree() and event is InputEventKey and event.is_pressed() and event.is_action_pressed("execute"):
#		_on_accept_button_pressed()
#	elif event.is_action_pressed("cancel"):
#		accept_button.grab_focus()


func _on_accept_button_pressed() -> void:
	visible = false
	SignalBus.request_sfx.emit(GameManager.SFXType.CLICK_TAP_1)
	SignalBus.resolve_phase_requested.emit()


func initialize(context : Dictionary) -> void:
	for child : Node in dynamic_container.get_children():
		child.queue_free()
	_eval_label = null
	_detail_label = null
	_gen_readout_labels.clear()
	_gen_dropdowns.clear()

	active_system = context.get("system", PhaseManager.SystemState.NONE)
	active_ship = context.get("own_ship", null)
	enemy_ship = context.get("other_ship", null)
	gen_skill = float(context.get("gen_skill", 10.0))
	current_range_band = context.get("range_band", ShipData.RangeBand.MID)
	nav_advantage = float(context.get("nav_advantage", 0.0))

	if active_ship == null:
		return

	# Top row: System Orders title on left, live selection evaluation on right
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 10)

	var title_lbl := Label.new()
	title_lbl.text = "%s ORDERS" % PhaseManager._system_string(active_system).to_upper()
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(title_lbl)

	_eval_label = _make_sublabel("", "", GOOD_COLOR)
	_eval_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header_row.add_child(_eval_label)
	dynamic_container.add_child(header_row)

	visible = true
	_refresh_accept_button_label()
	match active_system:
		PhaseManager.SystemState.GENERATOR:
			_build_generator_controls()
			await get_tree().create_timer(0.2).timeout
			_refresh_generator_state()
		PhaseManager.SystemState.SENSORS:
			_build_sensor_controls()
		PhaseManager.SystemState.HELM:
			_build_helm_controls()
		PhaseManager.SystemState.WEAPONS:
			_build_weapon_controls(context.get("predicted_ranges", []))
	
	

	#visible = true


# ==============================================================================
# UI & OPERATOR HELPERS
# ==============================================================================

func _make_sublabel(text_val : String, tip : String = "", color : Color = SUBTEXT_COLOR) -> Label:
	var lbl := Label.new()
	lbl.text = text_val
	lbl.add_theme_font_size_override("font_size", SUBTEXT_FONT_SIZE)
	lbl.add_theme_color_override("font_color", color)
	if not tip.is_empty():
		lbl.tooltip_text = tip
		lbl.mouse_filter = Control.MOUSE_FILTER_STOP
	return lbl


func _make_order_dropdown(config : Dictionary, selected_id : int, on_changed : Callable, disabled_ids : Array[int] = []) -> OptionButton:
	var opt : OptionButton = OptionButton.new()
	var item_idx : int = 0
	for id : int in config.keys():
		var entry : Dictionary = config[id]
		opt.add_item(entry["label"], id)
		opt.set_item_tooltip(item_idx, entry.get("tip", ""))
		if id in disabled_ids:
			opt.set_item_disabled(item_idx, true)
		item_idx += 1

	opt.selected = opt.get_item_index(selected_id)
	_sync_option_tooltip(opt)

	opt.item_selected.connect(func(idx : int) -> void:
		_sync_option_tooltip(opt)
		on_changed.call(opt.get_item_id(idx))
	)
	return opt


func _sync_option_tooltip(opt : OptionButton) -> void:
	var idx : int = opt.selected
	if idx >= 0 and idx < opt.item_count:
		opt.tooltip_text = opt.get_item_tooltip(idx)


func _get_operator_stat(sys : ShipData.SystemType, stat : GameData.StatType, fallback : float = 10.0) -> float:
	if active_ship == null:
		return fallback
	var station_type : CellData.CellType = ShipData.SYSTEM_TO_CELL_TYPE.get(sys, CellData.CellType.NONE)
	var expected_state : CrewData.CrewState = CrewData.STATION_TO_CREW_STATE.get(station_type, CrewData.CrewState.IDLE)
	for cell : CellData in active_ship.cells:
		if cell.cell_type == station_type and cell.has_living_crew() and cell.crew_member.current_state == expected_state:
			return float(cell.crew_member.stats.get(stat, fallback))
	return fallback


func _is_system_manned(sys : ShipData.SystemType) -> bool:
	if active_ship == null:
		return false
	var station_type : CellData.CellType = ShipData.SYSTEM_TO_CELL_TYPE.get(sys, CellData.CellType.NONE)
	var expected_state : CrewData.CrewState = CrewData.STATION_TO_CREW_STATE.get(station_type, CrewData.CrewState.IDLE)
	for cell : CellData in active_ship.cells:
		if cell.cell_type == station_type and cell.has_living_crew() and cell.crew_member.current_state == expected_state:
			return true
	return false


# ==============================================================================
# 1. GENERATOR CONTROLS & EVALUATION
# ==============================================================================

func _build_generator_controls() -> void:
	var systems : Array[ShipData.SystemType] = [
		ShipData.SystemType.SENSORS,
		ShipData.SystemType.HELM,
		ShipData.SystemType.WEAPONS,
	]

	# Normalize legacy save/default state if all 3 somehow start as Boost or Cut
	var boost_total : int = 0
	var cut_total : int = 0
	for s : ShipData.SystemType in systems:
		if active_ship.power_orders[s] == ShipData.PowerMode.BOOST:
			boost_total += 1
		elif active_ship.power_orders[s] == ShipData.PowerMode.CUT:
			cut_total += 1
	if boost_total >= 3 or cut_total >= 3:
		for s : ShipData.SystemType in systems:
			active_ship.power_orders[s] = ShipData.PowerMode.MAINTAIN

	for sys : ShipData.SystemType in systems:
		var row : HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)

		var name_lbl := Label.new()
		name_lbl.text = ShipData.SystemType.keys()[sys].capitalize()
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_lbl)

		var readout_lbl := _make_sublabel(
			"",
			"Effective system output after reactor distribution, Generator skill, and system condition."
		)
		row.add_child(readout_lbl)
		_gen_readout_labels[sys] = readout_lbl

		var opt : OptionButton = _make_order_dropdown(POWER_CONFIG, active_ship.power_orders[sys], _on_power_changed.bind(sys))
		row.add_child(opt)
		
		_gen_dropdowns[sys] = opt

		dynamic_container.add_child(row)
		#opt.grab_focus()
	_refresh_generator_state()


func _on_power_changed(mode_id : int, sys : ShipData.SystemType) -> void:
	active_ship.power_orders[sys] = mode_id as ShipData.PowerMode
	_refresh_generator_state()


func _refresh_generator_state() -> void:
	var systems : Array[ShipData.SystemType] = [
		ShipData.SystemType.SENSORS,
		ShipData.SystemType.HELM,
		ShipData.SystemType.WEAPONS,
	]

	# Count current Boost and Cut selections so a 3rd Boost or 3rd Cut cannot be chosen
	var boost_count : int = 0
	var cut_count : int = 0
	for s : ShipData.SystemType in systems:
		if active_ship.power_orders[s] == ShipData.PowerMode.BOOST:
			boost_count += 1
		elif active_ship.power_orders[s] == ShipData.PowerMode.CUT:
			cut_count += 1

	for s : ShipData.SystemType in systems:
		var opt : OptionButton = _gen_dropdowns.get(s, null)
		if not is_instance_valid(opt):
			continue
		var cur_mode : ShipData.PowerMode = active_ship.power_orders[s]
		var boost_idx : int = opt.get_item_index(ShipData.PowerMode.BOOST)
		var cut_idx : int = opt.get_item_index(ShipData.PowerMode.CUT)

		var lock_boost : bool = (cur_mode != ShipData.PowerMode.BOOST) and (boost_count >= 2)
		var lock_cut : bool = (cur_mode != ShipData.PowerMode.CUT) and (cut_count >= 2)

		opt.set_item_disabled(boost_idx, lock_boost)
		opt.set_item_tooltip(
			boost_idx,
			"Unavailable: cannot boost all 3 systems simultaneously." if lock_boost else POWER_CONFIG[ShipData.PowerMode.BOOST]["tip"]
		)
		opt.set_item_disabled(cut_idx, lock_cut)
		opt.set_item_tooltip(
			cut_idx,
			"Unavailable: cannot cut power to all 3 systems." if lock_cut else POWER_CONFIG[ShipData.PowerMode.CUT]["tip"]
		)
		opt.grab_focus()
		

	# Update per-system Output % (HP stays on SystemHUD)
	var eff : Dictionary = active_ship.get_effective_system_power(gen_skill)
	for s : ShipData.SystemType in _gen_readout_labels.keys():
		var lbl : Label = _gen_readout_labels[s]
		if not is_instance_valid(lbl) or not eff.has(s):
			continue
		var out_pct : int = int(roundf(float(eff[s]) * 100.0))
		lbl.text = "Out: %d%%" % out_pct
		lbl.add_theme_color_override("font_color", GOOD_COLOR if out_pct > 105 else (WARN_COLOR if out_pct < 85 else SUBTEXT_COLOR))

	# Update top-right Generator operator evaluation
	if is_instance_valid(_eval_label):
		var manned : bool = _is_system_manned(ShipData.SystemType.GENERATOR)
		var gen_hp_ratio : float = clampf(float(active_ship.system_hp[ShipData.SystemType.GENERATOR]) / ShipData.MAX_SYSTEM_HP, 0.0, 1.0)
		var op_bonus_pct : int = roundi(((gen_skill / 100.0) * 45.0) * gen_hp_ratio) if manned else 0
		var repair_per_beat : float = 12.0 + (gen_skill * 0.20)
		if manned:
			_eval_label.text = "Op +%d%% Out  •  +%.0f HP/beat" % [op_bonus_pct, repair_per_beat]
			_eval_label.add_theme_color_override("font_color", GOOD_COLOR)
		else:
			_eval_label.text = "Unmanned (0% Bonus)"
			_eval_label.add_theme_color_override("font_color", WARN_COLOR)
		_eval_label.tooltip_text = "Generator skill %.0f contributes +%d%% reactor overdrive to Boosted/Maintained systems, and active repair crew restore %.1f HP per beat." % [
			gen_skill, op_bonus_pct, repair_per_beat
		]


# ==============================================================================
# 2. SENSOR CONTROLS & EVALUATION
# ==============================================================================

func _build_sensor_controls() -> void:
	var opt := _make_order_dropdown(SENSOR_CONFIG, active_ship.sensor_order, _on_sensor_changed)
	dynamic_container.add_child(opt)
	opt.grab_focus()

	var cfg : Dictionary = SENSOR_CONFIG[active_ship.sensor_order]
	_detail_label = _make_sublabel(cfg["summary"], cfg["tip"])
	dynamic_container.add_child(_detail_label)
	_refresh_sensor_eval()


func _on_sensor_changed(mode_id : int) -> void:
	var mode : ShipData.SensorMode = mode_id as ShipData.SensorMode
	active_ship.sensor_order = mode
	if is_instance_valid(_detail_label):
		var cfg : Dictionary = SENSOR_CONFIG[mode]
		_detail_label.text = cfg["summary"]
		_detail_label.tooltip_text = cfg["tip"]
	_refresh_sensor_eval()


func _refresh_sensor_eval() -> void:
	if not is_instance_valid(_eval_label):
		return
	var eff : Dictionary = active_ship.get_effective_system_power(gen_skill)
	var sens_pwr : float = float(eff.get(ShipData.SystemType.SENSORS, 1.0))
	var sens_stat : float = _get_operator_stat(ShipData.SystemType.SENSORS, GameData.StatType.SENSORS, 10.0)
	var sens_score : float = sens_stat * sens_pwr
	var manned : bool = _is_system_manned(ShipData.SystemType.SENSORS)

	match active_ship.sensor_order:
		ShipData.SensorMode.JAMMING:
			var jam_pct : int = roundi((1.0 - maxf(0.4, 1.0 - (sens_score / 150.0))) * 100.0)
			_eval_label.text = "Jam: -%d%% Enemy Helm" % jam_pct
		ShipData.SensorMode.DEFENSIVE_ECM:
			var ecm_pct : int = roundi(clampf(sens_score * 0.18, 0.0, 30.0))
			_eval_label.text = "ECM: -%d%% Incoming Hit" % ecm_pct
		ShipData.SensorMode.WEAPONS_LOCK:
			var lock_pct : int = roundi(clampf(sens_score * 0.16, 0.0, 25.0))
			_eval_label.text = "Lock: +%d%% Outgoing Hit" % lock_pct

	_eval_label.add_theme_color_override("font_color", GOOD_COLOR if manned else WARN_COLOR)
	_eval_label.tooltip_text = "Effective Sensor rating %.1f (Operator skill %.0f x %.0f%% system output)." % [
		sens_score, sens_stat, sens_pwr * 100.0
	]


# ==============================================================================
# 3. HELM CONTROLS & EVALUATION
# ==============================================================================

func _build_helm_controls() -> void:
	var range_opt := _make_order_dropdown(RANGE_CONFIG, active_ship.helm_range_order, _on_helm_range_changed)
	dynamic_container.add_child(range_opt)
	range_opt.grab_focus()

	var stance_opt := _make_order_dropdown(STANCE_CONFIG, active_ship.helm_stance_order, _on_helm_stance_changed)
	dynamic_container.add_child(stance_opt)

	_refresh_helm_eval()


func _on_helm_range_changed(band_id : int) -> void:
	active_ship.helm_range_order = band_id as ShipData.RangeBand
	_refresh_helm_eval()


func _on_helm_stance_changed(stance_id : int) -> void:
	active_ship.helm_stance_order = stance_id as ShipData.HelmStance
	_refresh_helm_eval()


func _refresh_helm_eval() -> void:
	if not is_instance_valid(_eval_label):
		return
	var eff : Dictionary = active_ship.get_effective_system_power(gen_skill)
	var helm_pwr : float = float(eff.get(ShipData.SystemType.HELM, 1.0))
	var helm_stat : float = _get_operator_stat(ShipData.SystemType.HELM, GameData.StatType.HELMESMANSHIP, 10.0)
	var helm_score : float = helm_stat * helm_pwr

	var stance_mult : float = 1.0
	var g_note : String = "High-G"
	if active_ship.helm_stance_order == ShipData.HelmStance.DEFENSIVE_JINK:
		helm_score *= 0.65
	elif active_ship.helm_stance_order == ShipData.HelmStance.HOLD_STEADY:
		helm_score *= 0.25
		g_note = "0G Safe"
	else:
		stance_mult = 1.25

	var target_band : String = ShipData.RangeBand.keys()[active_ship.helm_range_order]
	_eval_label.text = "Helm %.0f  •  %s  •  -> %s" % [helm_score * stance_mult, g_note, target_band]
	_eval_label.add_theme_color_override(
		"font_color",
		WARN_COLOR if active_ship.helm_stance_order == ShipData.HelmStance.HOLD_STEADY else GOOD_COLOR
	)
	_eval_label.tooltip_text = "%s\n%s\nEffective Maneuver Rating: %.1f (Skill %.0f x %.0f%% output)." % [
		RANGE_CONFIG[active_ship.helm_range_order]["tip"],
		STANCE_CONFIG[active_ship.helm_stance_order]["tip"],
		helm_score * stance_mult,
		helm_stat,
		helm_pwr * 100.0,
	]


# ==============================================================================
# 4. WEAPON CONTROLS & EVALUATION
# ==============================================================================

func _build_weapon_controls(forecast : Array) -> void:
	var is_close_range : bool = (current_range_band == ShipData.RangeBand.CLOSE)

	if active_ship.weapon_order == ShipData.ShipWeaponType.NONE:
		active_ship.weapon_order = ShipData.ShipWeaponType.RAILGUN if current_range_band == ShipData.RangeBand.MID else ShipData.ShipWeaponType.PDC

	var auto_switched_from_torp : bool = false
	if is_close_range and active_ship.weapon_order == ShipData.ShipWeaponType.TORPEDO:
		active_ship.weapon_order = ShipData.ShipWeaponType.PDC
		auto_switched_from_torp = true

	var disabled : Array[int] = []
	if is_close_range:
		disabled.append(ShipData.ShipWeaponType.TORPEDO)
	var weap_opt : OptionButton = _make_order_dropdown(WEAPON_CONFIG, active_ship.weapon_order, _on_weapon_changed, disabled)
	if is_close_range:
		var torp_idx : int = weap_opt.get_item_index(ShipData.ShipWeaponType.TORPEDO)
		weap_opt.set_item_tooltip(torp_idx, "Locked out at Close range — minimum Mid range required to arm warhead.")
	dynamic_container.add_child(weap_opt)
	weap_opt.grab_focus()

	var cfg : Dictionary = WEAPON_CONFIG[active_ship.weapon_order]
	_detail_label = _make_sublabel(
		"Torpedoes locked at Close range — switched to PDC." if auto_switched_from_torp else cfg["summary"],
		cfg["tip"],
		WARN_COLOR if auto_switched_from_torp else SUBTEXT_COLOR
	)
	dynamic_container.add_child(_detail_label)

	if not forecast.is_empty():
		var band_names : Array[String] = []
		for b : ShipData.RangeBand in forecast:
			band_names.append(ShipData.RangeBand.keys()[b])
		dynamic_container.add_child(_make_sublabel(
			"Forecast: " + " -> ".join(band_names),
			"Projected range bands over the next 3 beats based on current Helm & Generator orders."
		))

	_refresh_weapon_eval()


func _on_weapon_changed(weapon_id : int) -> void:
	var chosen : ShipData.ShipWeaponType = weapon_id as ShipData.ShipWeaponType
	active_ship.weapon_order = chosen
	if is_instance_valid(_detail_label):
		var cfg : Dictionary = WEAPON_CONFIG[chosen]
		_detail_label.text = cfg["summary"]
		_detail_label.tooltip_text = cfg["tip"]
		_detail_label.add_theme_color_override("font_color", SUBTEXT_COLOR)
	_refresh_weapon_eval()


func _refresh_weapon_eval() -> void:
	if not is_instance_valid(_eval_label):
		return

	var eff : Dictionary = active_ship.get_effective_system_power(gen_skill)
	var weap_pwr : float = float(eff.get(ShipData.SystemType.WEAPONS, 1.0))
	var gunnery : float = _get_operator_stat(ShipData.SystemType.WEAPONS, GameData.StatType.SHIP_WEAPONS, 10.0)
	var hw_factor : float = clampf((0.65 + (gunnery / 160.0)) * weap_pwr, 0.35, 1.45)
	var signed_adv : float = clampf(nav_advantage / 50.0, -1.0, 1.0)
	var lock_bonus : float = 0.08 if active_ship.sensor_order == ShipData.SensorMode.WEAPONS_LOCK else 0.0

	var enemy_ecm_pen : float = 0.0
	var enemy_jink_pen : float = 0.0
	if is_instance_valid(enemy_ship):
		if enemy_ship.sensor_order == ShipData.SensorMode.DEFENSIVE_ECM:
			enemy_ecm_pen = 0.10
		if enemy_ship.helm_stance_order == ShipData.HelmStance.DEFENSIVE_JINK:
			enemy_jink_pen = 0.12

	match active_ship.weapon_order:
		ShipData.ShipWeaponType.PDC:
			var pdc_intercept : int = roundi(clampf((0.32 + (gunnery / 180.0)) * weap_pwr, 0.25, 0.92) * 100.0)
			if current_range_band == ShipData.RangeBand.FAR:
				_eval_label.text = "vs Torp: ~%d%%" % pdc_intercept
				_eval_label.add_theme_color_override("font_color", SUBTEXT_COLOR)
				_eval_label.tooltip_text = "PDCs cannot engage enemy hulls at Far range, but remain active for terminal torpedo defense (~%d%% intercept)." % pdc_intercept
			else:
				var band_base : float = 0.62 if current_range_band == ShipData.RangeBand.CLOSE else 0.38
				var ship_hit : float = clampf((band_base * hw_factor) + (signed_adv * 0.18) + lock_bonus - enemy_ecm_pen - enemy_jink_pen, 0.08, 0.96)
				var ship_pct : int = roundi(ship_hit * 100.0)
				_eval_label.text = "vs Ship: ~%d%%  •  vs Torp: ~%d%%" % [ship_pct, pdc_intercept]
				_eval_label.add_theme_color_override("font_color", GOOD_COLOR if ship_pct >= 55 else SUBTEXT_COLOR)
				_eval_label.tooltip_text = "Estimated PDC accuracy at %s range (Gunnery %.0f, Weapons %.0f%%, Advantage %+.0f)." % [
					ShipData.RangeBand.keys()[current_range_band], gunnery, weap_pwr * 100.0, nav_advantage
				]

		ShipData.ShipWeaponType.RAILGUN:
			var band_mult : float = 0.82 if current_range_band == ShipData.RangeBand.CLOSE else (1.0 if current_range_band == ShipData.RangeBand.MID else 0.72)
			var rail_hit : float = clampf((0.56 * band_mult * hw_factor) + (signed_adv * 0.30) + (lock_bonus * 0.75) - (enemy_ecm_pen * 0.35) - enemy_jink_pen, 0.08, 0.96)
			var rail_pct : int = roundi(rail_hit * 100.0)
			_eval_label.text = "vs Ship: ~%d%%" % rail_pct
			_eval_label.add_theme_color_override("font_color", GOOD_COLOR if rail_pct >= 60 else (WARN_COLOR if rail_pct < 35 else SUBTEXT_COLOR))
			_eval_label.tooltip_text = "Estimated Railgun accuracy at %s range (Gunnery %.0f, Weapons %.0f%%, Advantage %+.0f)." % [
				ShipData.RangeBand.keys()[current_range_band], gunnery, weap_pwr * 100.0, nav_advantage
			]

		ShipData.ShipWeaponType.TORPEDO:
			if current_range_band == ShipData.RangeBand.CLOSE:
				_eval_label.text = "Locked (Close Range)"
				_eval_label.add_theme_color_override("font_color", WARN_COLOR)
				_eval_label.tooltip_text = "Minimum Mid range required to arm torpedo warheads."
			else:
				var is_far : bool = (current_range_band == ShipData.RangeBand.FAR)
				var flight_turns : int = 3 if is_far else 2
				var base_lock : float = 0.78 if is_far else 0.56
				var torp_hit : float = clampf((base_lock * hw_factor) + (signed_adv * 0.14) + lock_bonus - (enemy_ecm_pen * 1.5) - enemy_jink_pen, 0.08, 0.95)
				var torp_pct : int = roundi(torp_hit * 100.0)
				_eval_label.text = "vs Ship: ~%d%% (%dt)" % [torp_pct, flight_turns]
				_eval_label.add_theme_color_override("font_color", GOOD_COLOR if torp_pct >= 60 else SUBTEXT_COLOR)
				_eval_label.tooltip_text = "Estimated Torpedo lock accuracy (%d-turn flight at %s range; subject to enemy PDC interception)." % [
					flight_turns, ShipData.RangeBand.keys()[current_range_band]
				]
