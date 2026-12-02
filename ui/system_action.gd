extends MarginContainer
class_name SystemAction

const SUBTEXT_FONT_SIZE : int = 8
const SUBTEXT_COLOR : Color = Color(0.84, 0.83, 0.90, 0.92)
const WARN_COLOR : Color = Color(1.0, 0.68, 0.32, 0.98)

@onready var vbox: VBoxContainer = $PanelContainer/VBoxContainer
@onready var accept_button: Button = $PanelContainer/VBoxContainer/HBoxContainer/AcceptButton
@onready var hbox: HBoxContainer = $PanelContainer/VBoxContainer/HBoxContainer

var debug_lose : Button = null
var debug_win : Button = null

var dynamic_container: VBoxContainer = null
var active_ship: ShipData = null
var active_system: PhaseManager.SystemState = PhaseManager.SystemState.NONE
var current_range_band: ShipData.RangeBand = ShipData.RangeBand.MID
var gen_skill: float = 10.0


func _ready() -> void:
	var err : Error = accept_button.pressed.connect(_on_accept_button_pressed)
	if err != OK and OS.is_debug_build():
		printerr("System Action failed to connect accept button signal")

	dynamic_container = VBoxContainer.new()
	dynamic_container.name = "DynamicControls"
	dynamic_container.add_theme_constant_override("separation", 6)
	vbox.add_child(dynamic_container)
	vbox.move_child(dynamic_container, hbox.get_index())

	if OS.is_debug_build():
		debug_lose = Button.new()
		debug_lose.text = "Debug disable own ship"
		debug_lose.pressed.connect(SignalBus.debug_disable_self.emit)
		hbox.add_child(debug_lose)
		debug_win = Button.new()
		debug_win.text = "Debug disable other ship"
		debug_win.pressed.connect(SignalBus.debug_disable_other.emit)
		hbox.add_child(debug_win)


func _on_accept_button_pressed() -> void:
	SignalBus.request_sfx.emit(GameManager.SFXType.CLICK_TAP_1)
	SignalBus.resolve_phase_requested.emit()


func initialize(context : Dictionary) -> void:
	for child : Node in dynamic_container.get_children():
		child.queue_free()

	active_system = context.get("system", PhaseManager.SystemState.NONE)
	active_ship = context.get("own_ship", null)
	gen_skill = context.get("gen_skill", 10.0)
	current_range_band = context.get("range_band", ShipData.RangeBand.MID)

	if active_ship == null:
		return

	var nav_adv : float = context.get("nav_advantage", 0.0)

	# Primary phase title (normal size) + compact telemetry sub-line
	var header := Label.new()
	header.text = "%s ORDERS" % PhaseManager._system_string(active_system).to_upper()
	dynamic_container.add_child(header)

	var status_sub := _make_sublabel(
		"Range: %s   •   Advantage: %+.0f" % [ShipData.RangeBand.keys()[current_range_band], nav_adv],
		"Current engagement range band and relative positioning advantage (-50 to +50)."
	)
	dynamic_container.add_child(status_sub)

	match active_system:
		PhaseManager.SystemState.GENERATOR:
			_build_generator_controls()
		PhaseManager.SystemState.SENSORS:
			_build_sensor_controls()
		PhaseManager.SystemState.HELM:
			_build_helm_controls()
		PhaseManager.SystemState.WEAPONS:
			var forecast : Array = context.get("predicted_ranges", [])
			_build_weapon_controls(forecast)


func _make_sublabel(text_val : String, tip : String = "", color : Color = SUBTEXT_COLOR) -> Label:
	var lbl := Label.new()
	lbl.text = text_val
	lbl.add_theme_font_size_override("font_size", SUBTEXT_FONT_SIZE)
	lbl.add_theme_color_override("font_color", color)
	if not tip.is_empty():
		lbl.tooltip_text = tip
		lbl.mouse_filter = Control.MOUSE_FILTER_STOP
	return lbl


func _sync_option_tooltip(opt : OptionButton) -> void:
	var idx : int = opt.selected
	if idx >= 0 and idx < opt.item_count:
		opt.tooltip_text = opt.get_item_tooltip(idx)


# ==============================================================================
# PHASE-SPECIFIC ORDER BUILDERS
# ==============================================================================

func _build_generator_controls() -> void:
	var power_tips : Dictionary[ShipData.PowerMode, String] = {
		ShipData.PowerMode.CUT: "Cut Power (50%): Diverts surplus reactor output to Boosted systems.",
		ShipData.PowerMode.MAINTAIN: "Maintain (100%): Standard baseline power allocation.",
		ShipData.PowerMode.BOOST: "Boost (100%+): Draws from Cut systems and Generator operator skill.",
	}

	var preview_label := _make_sublabel(
		"",
		"Effective system output after reactor distribution, Generator skill, and hull damage."
	)

	var update_preview := func() -> void:
		var eff : Dictionary = active_ship.get_effective_system_power(gen_skill)
		preview_label.text = "Output:  Sensors %d%%  •  Helm %d%%  •  Weapons %d%%" % [
			int(eff[ShipData.SystemType.SENSORS] * 100.0),
			int(eff[ShipData.SystemType.HELM] * 100.0),
			int(eff[ShipData.SystemType.WEAPONS] * 100.0),
		]

	for sys : ShipData.SystemType in [ShipData.SystemType.SENSORS, ShipData.SystemType.HELM, ShipData.SystemType.WEAPONS]:
		var row := HBoxContainer.new()
		var sys_name : String = ShipData.SystemType.keys()[sys].capitalize()
		var hp_pct : int = int(active_ship.system_hp[sys])

		var name_box := VBoxContainer.new()
		name_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_box.add_theme_constant_override("separation", 0)

		var lbl := Label.new()
		lbl.text = sys_name
		name_box.add_child(lbl)

		var hp_sub := _make_sublabel("Integrity: %d%%" % hp_pct)
		name_box.add_child(hp_sub)
		row.add_child(name_box)

		var opt := OptionButton.new()
		opt.add_item("Cut Power", ShipData.PowerMode.CUT)
		opt.set_item_tooltip(0, power_tips[ShipData.PowerMode.CUT])
		opt.add_item("Maintain", ShipData.PowerMode.MAINTAIN)
		opt.set_item_tooltip(1, power_tips[ShipData.PowerMode.MAINTAIN])
		opt.add_item("Boost", ShipData.PowerMode.BOOST)
		opt.set_item_tooltip(2, power_tips[ShipData.PowerMode.BOOST])

		opt.selected = opt.get_item_index(active_ship.power_orders[sys])
		_sync_option_tooltip(opt)
		opt.item_selected.connect(func(idx : int) -> void:
			active_ship.power_orders[sys] = opt.get_item_id(idx) as ShipData.PowerMode
			_sync_option_tooltip(opt)
			update_preview.call()
		)
		row.add_child(opt)
		dynamic_container.add_child(row)

	dynamic_container.add_child(preview_label)
	update_preview.call()


func _build_sensor_controls() -> void:
	var sensor_tips : Dictionary[ShipData.SensorMode, String] = {
		ShipData.SensorMode.DEFENSIVE_ECM: "Defensive ECM: Spoofs enemy guidance & reduces incoming hit chance.",
		ShipData.SensorMode.JAMMING: "Sensor Jamming: Disrupts enemy Helm tracking and torpedo lock.",
		ShipData.SensorMode.WEAPONS_LOCK: "Weapons Lock: Sharpens target solution to boost outgoing accuracy.",
	}

	var opt := OptionButton.new()
	opt.add_item("Defensive ECM", ShipData.SensorMode.DEFENSIVE_ECM)
	opt.set_item_tooltip(0, sensor_tips[ShipData.SensorMode.DEFENSIVE_ECM])
	opt.add_item("Sensor Jamming", ShipData.SensorMode.JAMMING)
	opt.set_item_tooltip(1, sensor_tips[ShipData.SensorMode.JAMMING])
	opt.add_item("Weapons Lock", ShipData.SensorMode.WEAPONS_LOCK)
	opt.set_item_tooltip(2, sensor_tips[ShipData.SensorMode.WEAPONS_LOCK])

	opt.selected = opt.get_item_index(active_ship.sensor_order)
	_sync_option_tooltip(opt)
	dynamic_container.add_child(opt)

	var detail_sub := _make_sublabel(sensor_tips[active_ship.sensor_order])
	dynamic_container.add_child(detail_sub)

	opt.item_selected.connect(func(idx : int) -> void:
		var mode : ShipData.SensorMode = opt.get_item_id(idx) as ShipData.SensorMode
		active_ship.sensor_order = mode
		_sync_option_tooltip(opt)
		detail_sub.text = sensor_tips[mode]
	)


func _build_helm_controls() -> void:
	var range_tips : Dictionary[ShipData.RangeBand, String] = {
		ShipData.RangeBand.CLOSE: "Close Range: Optimal for PDCs; rapid positioning advantage swings; Torpedoes locked out.",
		ShipData.RangeBand.MID: "Mid Range: Optimal for Railguns; balanced advantage swings; 2-turn Torpedo flight.",
		ShipData.RangeBand.FAR: "Far Range: Optimal for 3-turn Torpedoes; slow advantage swings.",
	}
	var stance_tips : Dictionary[ShipData.HelmStance, String] = {
		ShipData.HelmStance.OFFENSIVE: "Offensive Burn: High G-force; aggressive flanking cuts for +Advantage gain.",
		ShipData.HelmStance.DEFENSIVE_JINK: "Defensive Jinks: High G-force; erratic evasive swings to dodge incoming fire.",
		ShipData.HelmStance.HOLD_STEADY: "Hold Steady: 0 G-force so unbuckled crew can move and repair safely.",
	}

	var range_opt := OptionButton.new()
	range_opt.add_item("Target Range: Close", ShipData.RangeBand.CLOSE)
	range_opt.set_item_tooltip(0, range_tips[ShipData.RangeBand.CLOSE])
	range_opt.add_item("Target Range: Mid", ShipData.RangeBand.MID)
	range_opt.set_item_tooltip(1, range_tips[ShipData.RangeBand.MID])
	range_opt.add_item("Target Range: Far", ShipData.RangeBand.FAR)
	range_opt.set_item_tooltip(2, range_tips[ShipData.RangeBand.FAR])
	range_opt.selected = range_opt.get_item_index(active_ship.helm_range_order)
	_sync_option_tooltip(range_opt)
	dynamic_container.add_child(range_opt)

	var stance_opt := OptionButton.new()
	stance_opt.add_item("Stance: Offensive", ShipData.HelmStance.OFFENSIVE)
	stance_opt.set_item_tooltip(0, stance_tips[ShipData.HelmStance.OFFENSIVE])
	stance_opt.add_item("Stance: Defensive Jinks", ShipData.HelmStance.DEFENSIVE_JINK)
	stance_opt.set_item_tooltip(1, stance_tips[ShipData.HelmStance.DEFENSIVE_JINK])
	stance_opt.add_item("Stance: Hold Steady", ShipData.HelmStance.HOLD_STEADY)
	stance_opt.set_item_tooltip(2, stance_tips[ShipData.HelmStance.HOLD_STEADY])
	stance_opt.selected = stance_opt.get_item_index(active_ship.helm_stance_order)
	_sync_option_tooltip(stance_opt)
	dynamic_container.add_child(stance_opt)

	var detail_sub := _make_sublabel("")
	var refresh_helm_sub := func() -> void:
		var g_note : String = "0G Safe Deck" if active_ship.helm_stance_order == ShipData.HelmStance.HOLD_STEADY else "High-G Maneuver (Strap In)"
		detail_sub.text = "%s  •  Pulling toward %s" % [g_note, ShipData.RangeBand.keys()[active_ship.helm_range_order]]
		detail_sub.tooltip_text = "%s\n%s" % [range_tips[active_ship.helm_range_order], stance_tips[active_ship.helm_stance_order]]

	dynamic_container.add_child(detail_sub)
	refresh_helm_sub.call()

	range_opt.item_selected.connect(func(idx : int) -> void:
		active_ship.helm_range_order = range_opt.get_item_id(idx) as ShipData.RangeBand
		_sync_option_tooltip(range_opt)
		refresh_helm_sub.call()
	)
	stance_opt.item_selected.connect(func(idx : int) -> void:
		active_ship.helm_stance_order = stance_opt.get_item_id(idx) as ShipData.HelmStance
		_sync_option_tooltip(stance_opt)
		refresh_helm_sub.call()
	)


func _build_weapon_controls(forecast : Array) -> void:
	var weapon_tips : Dictionary[ShipData.ShipWeaponType, String] = {
		ShipData.ShipWeaponType.PDC: "PDC: High crew penetration, low system damage, medium advantage/ECM scaling. Prioritizes incoming Torpedoes. Can't hit enemy ship at long range.",
		ShipData.ShipWeaponType.RAILGUN: "Railgun: High system & crew damage. Low base accuracy, heavily boosted by Advantage, resists ECM/Jamming.",
		ShipData.ShipWeaponType.TORPEDO: "Torpedo: Heavy system damage + shrapnel. Invalid at Close; 2 turns at Mid (degraded lock); 3 turns at Far (high accuracy). Vulnerable to ECM & PDCs.",
	}

	var is_close_range : bool = (current_range_band == ShipData.RangeBand.CLOSE)

	# Upgrade initial NONE state to a sensible default once Weapons orders open
	if active_ship.weapon_order == ShipData.ShipWeaponType.NONE:
		active_ship.weapon_order = ShipData.ShipWeaponType.RAILGUN if current_range_band == ShipData.RangeBand.MID else ShipData.ShipWeaponType.PDC

	var auto_switched_from_torp : bool = false
	if is_close_range and active_ship.weapon_order == ShipData.ShipWeaponType.TORPEDO:
		active_ship.weapon_order = ShipData.ShipWeaponType.PDC
		auto_switched_from_torp = true

	var weap_opt := OptionButton.new()
	weap_opt.add_item("PDC", ShipData.ShipWeaponType.PDC)
	weap_opt.set_item_tooltip(0, weapon_tips[ShipData.ShipWeaponType.PDC])
	weap_opt.add_item("Railgun", ShipData.ShipWeaponType.RAILGUN)
	weap_opt.set_item_tooltip(1, weapon_tips[ShipData.ShipWeaponType.RAILGUN])
	weap_opt.add_item("Torpedo", ShipData.ShipWeaponType.TORPEDO)
	if is_close_range:
		weap_opt.set_item_disabled(2, true)
		weap_opt.set_item_tooltip(2, "Locked out at Close range — minimum Mid range required to arm warhead.")
	else:
		weap_opt.set_item_tooltip(2, weapon_tips[ShipData.ShipWeaponType.TORPEDO])

	weap_opt.selected = weap_opt.get_item_index(active_ship.weapon_order)
	_sync_option_tooltip(weap_opt)
	dynamic_container.add_child(weap_opt)

	var detail_sub := _make_sublabel(weapon_tips[active_ship.weapon_order])
	dynamic_container.add_child(detail_sub)

	if auto_switched_from_torp:
		var warn_sub := _make_sublabel(
			"Torpedoes locked out at Close range — switched to PDC.",
			"Open distance to Mid or Far range before launching Torpedoes.",
			WARN_COLOR
		)
		dynamic_container.add_child(warn_sub)

	if not forecast.is_empty():
		var band_names : Array[String] = []
		for b : ShipData.RangeBand in forecast:
			band_names.append(ShipData.RangeBand.keys()[b])
		var forecast_lbl := _make_sublabel(
			"Range Forecast: " + " → ".join(band_names),
			"Projected range bands over the next 3 beats based on current Helm & Generator orders."
		)
		dynamic_container.add_child(forecast_lbl)

	weap_opt.item_selected.connect(func(idx : int) -> void:
		var chosen : ShipData.ShipWeaponType = weap_opt.get_item_id(idx) as ShipData.ShipWeaponType
		active_ship.weapon_order = chosen
		_sync_option_tooltip(weap_opt)
		detail_sub.text = weapon_tips[chosen]
	)
