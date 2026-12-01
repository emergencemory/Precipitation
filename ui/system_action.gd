extends MarginContainer
class_name SystemAction

@onready var vbox: VBoxContainer = $PanelContainer/VBoxContainer
@onready var accept_button: Button = $PanelContainer/VBoxContainer/HBoxContainer/AcceptButton
@onready var hbox: HBoxContainer = $PanelContainer/VBoxContainer/HBoxContainer

var debug_lose : Button = null
var debug_win : Button = null

var dynamic_container: VBoxContainer = null
var active_ship: ShipData = null
var active_system: PhaseManager.SystemState = PhaseManager.SystemState.NONE
var gen_skill: float = 10.0

func _ready() -> void:
	var err : Error = accept_button.pressed.connect(_on_accept_button_pressed)
	if err != OK and OS.is_debug_build():
		printerr("System Action failed to connect accept button signal")

	dynamic_container = VBoxContainer.new()
	dynamic_container.name = "DynamicControls"
	vbox.add_child(dynamic_container)
	vbox.move_child(dynamic_container, accept_button.get_index())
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

	if active_ship == null:
		return

	var range_band : ShipData.RangeBand = context.get("range_band", ShipData.RangeBand.MID)
	var nav_adv : float = context.get("nav_advantage", 0.0)

	# Header summary visible across all 4 system phases
	var header := Label.new()
	header.text = "%s ORDERS  |  Range: %s  |  Advantage: %+.0f" % [
		PhaseManager._system_string(active_system).to_upper(),
		ShipData.RangeBand.keys()[range_band],
		nav_adv,
	]
	dynamic_container.add_child(header)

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

# ==============================================================================
# PHASE-SPECIFIC ORDER BUILDERS
# ==============================================================================

func _build_generator_controls() -> void:
	var preview_label := Label.new()
	dynamic_container.add_child(preview_label)

	var update_preview := func() -> void:
		var eff : Dictionary = active_ship.get_effective_system_power(gen_skill)
		preview_label.text = "Effective Output -> Sensors: %d%% | Helm: %d%% | Weapons: %d%%" % [
			int(eff[ShipData.SystemType.SENSORS] * 100.0),
			int(eff[ShipData.SystemType.HELM] * 100.0),
			int(eff[ShipData.SystemType.WEAPONS] * 100.0),
		]

	for sys : ShipData.SystemType in [ShipData.SystemType.SENSORS, ShipData.SystemType.HELM, ShipData.SystemType.WEAPONS]:
		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.text = "%s (%d%% HP): " % [ShipData.SystemType.keys()[sys].capitalize(), int(active_ship.system_hp[sys])]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)

		var opt := OptionButton.new()
		opt.add_item("Cut Power", ShipData.PowerMode.CUT)
		opt.add_item("Maintain", ShipData.PowerMode.MAINTAIN)
		opt.add_item("Boost", ShipData.PowerMode.BOOST)
		opt.selected = active_ship.power_orders[sys]
		opt.item_selected.connect(func(idx : int) -> void:
			active_ship.power_orders[sys] = opt.get_item_id(idx) as ShipData.PowerMode
			update_preview.call()
		)
		row.add_child(opt)
		dynamic_container.add_child(row)

	update_preview.call()

func _build_sensor_controls() -> void:
	var opt := OptionButton.new()
	opt.add_item("Defensive ECM (Reduce Incoming Hits & Damage)", ShipData.SensorMode.DEFENSIVE_ECM)
	opt.add_item("Sensor Jamming (Debuff Enemy Maneuvering)", ShipData.SensorMode.JAMMING)
	opt.add_item("Weapons Lock (Boost Outgoing Accuracy)", ShipData.SensorMode.WEAPONS_LOCK)
	opt.selected = active_ship.sensor_order
	opt.item_selected.connect(func(idx : int) -> void:
		active_ship.sensor_order = opt.get_item_id(idx) as ShipData.SensorMode
	)
	dynamic_container.add_child(opt)

func _build_helm_controls() -> void:
	var range_opt := OptionButton.new()
	range_opt.add_item("Target Range: Close (PDC / Fast Advantage Swing)", ShipData.RangeBand.CLOSE)
	range_opt.add_item("Target Range: Mid (Railgun / Moderate Swing)", ShipData.RangeBand.MID)
	range_opt.add_item("Target Range: Far (Torpedo / Low Swing)", ShipData.RangeBand.FAR)
	range_opt.selected = active_ship.helm_range_order
	range_opt.item_selected.connect(func(idx : int) -> void:
		active_ship.helm_range_order = range_opt.get_item_id(idx) as ShipData.RangeBand
	)
	dynamic_container.add_child(range_opt)

	var stance_opt := OptionButton.new()
	stance_opt.add_item("Stance: Offensive (+Advantage Gain)", ShipData.HelmStance.OFFENSIVE)
	stance_opt.add_item("Stance: Defensive Jinks (+Evasion)", ShipData.HelmStance.DEFENSIVE_JINK)
	stance_opt.add_item("Stance: Hold Steady (0 G-Force for Crew Movement)", ShipData.HelmStance.HOLD_STEADY)
	stance_opt.selected = active_ship.helm_stance_order
	stance_opt.item_selected.connect(func(idx : int) -> void:
		active_ship.helm_stance_order = stance_opt.get_item_id(idx) as ShipData.HelmStance
	)
	dynamic_container.add_child(stance_opt)

func _build_weapon_controls(forecast : Array) -> void:
	if not forecast.is_empty():
		var band_names : Array[String] = []
		for b : ShipData.RangeBand in forecast:
			band_names.append(ShipData.RangeBand.keys()[b])
		var forecast_lbl := Label.new()
		forecast_lbl.text = "3-Beat Range Forecast: " + " -> ".join(band_names)
		dynamic_container.add_child(forecast_lbl)

	var weap_opt := OptionButton.new()
	weap_opt.add_item("PDC (Best at Close Range)", ShipData.ShipWeaponType.PDC)
	weap_opt.add_item("Railgun (Best at Mid Range)", ShipData.ShipWeaponType.RAILGUN)
	weap_opt.add_item("Torpedo (Best at Far Range)", ShipData.ShipWeaponType.TORPEDO)
	weap_opt.selected = active_ship.weapon_order
	weap_opt.item_selected.connect(func(idx : int) -> void:
		active_ship.weapon_order = weap_opt.get_item_id(idx) as ShipData.ShipWeaponType
	)
	dynamic_container.add_child(weap_opt)
