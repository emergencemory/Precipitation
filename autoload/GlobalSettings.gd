extends Node
class_name GlobalSettings

const ACTION_DISPLAY_NAMES : Dictionary[String, String] = {
	"select": "Select / Move",
	"cancel": "Cancel / Undo Waypoint",
	"execute": "Execute Primed Action",
	"prime_waypoint": "Queue Waypoint (Hold)",
	"move_up": "Step Waypoint Up",
	"move_down": "Step Waypoint Down",
	"move_left": "Step Waypoint Left",
	"move_right": "Step Waypoint Right",
	"pan_up": "Pan Camera Up",
	"pan_down": "Pan Camera Down",
	"pan_left": "Pan Camera Left",
	"pan_right": "Pan Camera Right",
	"zoom_in" : "Zoom In",
	"zoom_out" : "Zoom Out",
	"prime_move": "Prime Move",
	"prime_shoot": "Prime Shoot",
	"reload": "Reload Weapon",
	"overwatch": "Set Overwatch",
	"hunker": "Hunker Down",
	"unstrap": "Unbuckle",
	"strap_in": "Buckle In",
	"man_station": "Man Station",
	"repair": "Repair System",
	"interact": "Interact / Objective",
	"pass": "End Turn / Pass",
	"back": "Menu / Back",
	"focus_hud" : "Set focus to HUD", 
	"next_crew": "Next Crew Member",
	"prev_crew": "Previous Crew Member",
	"select_crew_1": "Select Crew 1",
	"select_crew_2": "Select Crew 2",
	"select_crew_3": "Select Crew 3",
	"select_crew_4": "Select Crew 4",
	"select_crew_5": "Select Crew 5",
	"select_crew_6": "Select Crew 6",
	"select_crew_7": "Select Crew 7",
	"select_crew_8": "Select Crew 8",
}

const MOUSE_KEYBOARD_DEFAULT_INPUTS : Dictionary[String, Array] = {
	"back": ["Escape", "B"],
	"cancel": ["mouse_2", "X"],
	"dev_key": ["QuoteLeft"],
	"execute": ["L"],
	"hunker": ["Ctrl"],
	"interact": ["E"],
	"man_station": ["F"],
	"move_down": ["S"],
	"move_left": ["A"],
	"move_right": ["D"],
	"move_up": ["W"],
	"overwatch": ["V"],
	"pan_down": ["S", "Down"],
	"pan_left": ["Left", "A"],
	"pan_right": ["Right", "D"],
	"pan_up": ["Up", "W"],
	"zoom_in": ["mouse_4", "Equal"],
	"zoom_out": ["mouse_5", "Minus"],
	"pass": ["Space"],
	"prime_move": ["Q"],
	"prime_shoot": ["Z"],
	"prime_waypoint": ["Shift"],
	"reload": ["R"],
	"repair": ["G"],
	"select": ["mouse_1"],
	"strap_in": ["I"],
	"unstrap": ["U"],
	"focus_hud" : ["Tab"], 
	"next_crew": ["BracketRight"],
	"prev_crew": ["BracketLeft"],
	"select_crew_1": ["1"],
	"select_crew_2": ["2"],
	"select_crew_3": ["3"],
	"select_crew_4": ["4"],
	"select_crew_5": ["5"],
	"select_crew_6": ["6"],
	"select_crew_7": ["7"],
	"select_crew_8": ["8"],
}

const CONTROLLER_DEFAULT_INPUTS : Dictionary[String, Array] = {
	"back": ["JoyButton_6"],           # Start / Menu / Options
	"cancel": ["JoyButton_1"],         # B / Circle
	"dev_key": [],
	"execute": ["JoyButton_2"],        # X / Square
	"focus_hud": ["JoyButton_4"],      # Back / View / Share
	"hunker": [],
	"interact": [],
	"man_station": [],
	"move_down": ["JoyButton_12"],     # D-Pad Down
	"move_left": ["JoyButton_13"],     # D-Pad Left
	"move_right": ["JoyButton_14"],    # D-Pad Right
	"move_up": ["JoyButton_11"],       # D-Pad Up
	"next_crew": ["JoyAxis_2_Pos"],    # Right Stick Right
	"overwatch": ["JoyButton_10"],     # RB / R1
	"pan_down": ["JoyAxis_1_Pos"],     # Left Stick Down
	"pan_left": ["JoyAxis_0_Neg"],     # Left Stick Left
	"pan_right": ["JoyAxis_0_Pos"],    # Left Stick Right
	"pan_up": ["JoyAxis_1_Neg"],       # Left Stick Up
	"pass": ["JoyButton_6"],           # Start / Menu (or leave Start on "back" and reach Pass via focus_hud)
	"prev_crew": ["JoyAxis_2_Neg"],    # Right Stick Left
	"prime_move": ["JoyAxis_4_Pos"],   # LT / L2
	"prime_shoot": ["JoyAxis_5_Pos"],  # RT / R2
	"prime_waypoint": ["JoyButton_9"], # LB / L1
	"reload": ["JoyButton_3"],         # Y / Triangle
	"repair": [],
	"select": ["JoyButton_0"],         # A / Cross
	"select_crew_1": [],
	"select_crew_2": [],
	"select_crew_3": [],
	"select_crew_4": [],
	"select_crew_5": [],
	"select_crew_6": [],
	"select_crew_7": [],
	"select_crew_8": [],
	"strap_in": ["JoyButton_8"],       # R3 (Right Stick Click)
	"unstrap": ["JoyButton_7"],        # L3 (Left Stick Click)
	"zoom_in": ["JoyAxis_3_Neg"],      # Right Stick Up
	"zoom_out": ["JoyAxis_3_Pos"],     # Right Stick Down
}

static var mouse_keyboard_inputs : Dictionary[String, Array] = MOUSE_KEYBOARD_DEFAULT_INPUTS.duplicate(true)
static var controller_inputs : Dictionary[String, Array] = CONTROLLER_DEFAULT_INPUTS.duplicate(true)

enum ControlMode {
	AUTO,
	KEYBOARD_MOUSE,
	CONTROLLER,
	TOUCH,
}

const DECAL_CULL_THRESHOLD : int = 1000
const PHYSICS_CULL_THRESHOLD : int = 500

var rng_seed : int = 0
var sfx_volume : float = 0.0
var stored_sfx_level : float = 0.0
var music_volume : float = 0.0
var stored_music_level : float = 0.0

static var current_control_mode : ControlMode = ControlMode.AUTO
static var control_mode_locked : bool = false

var culling : bool = false
var slowdown : bool = false
var process_delta_total : float = 0.0
var process_samples : int = 0
var delta_average : float = 0.0
var spike_frames : int = 0

signal input_mode_changed


func _ready() -> void:
	init_audio_settings()
	get_input_mode()
	apply_input_bindings()

	get_tree().node_added.connect(_on_node_added)
	input_mode_changed.connect(_refresh_all_button_modes)
	_refresh_all_button_modes()

	if SignalBus.has_signal("toggle_control_lock"):
		SignalBus.toggle_control_lock.connect(_on_control_lock_toggled)
	if SignalBus.has_signal("toggle_touchscreen"):
		SignalBus.toggle_touchscreen.connect(_on_touchscreen_toggled)
	if SignalBus.has_signal("toggle_controller"):
		SignalBus.toggle_controller.connect(_on_controller_toggled)
	if SignalBus.has_signal("toggle_keyboard_mouse"):
		SignalBus.toggle_keyboard_mouse.connect(_on_keyboard_mouse_toggled)




func _on_node_added(node : Node) -> void:
	if node is BaseButton:
		_configure_button(node as BaseButton)


func _refresh_all_button_modes() -> void:
	_apply_button_defaults_recursive(get_tree().root)


func _apply_button_defaults_recursive(node : Node) -> void:
	if node is BaseButton:
		_configure_button(node as BaseButton)
	for child : Node in node.get_children():
		_apply_button_defaults_recursive(child)


func _configure_button(btn : BaseButton) -> void:
	if btn.has_meta("keep_release_mode"):
		return
	btn.action_mode = (
		BaseButton.ACTION_MODE_BUTTON_PRESS
		if should_use_touch_button_press() else
		BaseButton.ACTION_MODE_BUTTON_RELEASE
	)


func _process(delta : float) -> void:
	if delta > 0.1:
		slowdown = true
		if OS.is_debug_build():
			print_rich("[color=yellow]Slowdown detected[/color]")
	else:
		slowdown = false
	if delta > 0.045:
		spike_frames += 1
	process_delta_total += delta
	process_samples += 1
	delta_average = process_delta_total / process_samples
	if process_samples >= 300:
		if delta_average > 0.035 or spike_frames > 30:
			if not culling:
				enforce_cull_thresholds()
		process_delta_total = 0.0
		process_samples = 0
		spike_frames = 0


# ==============================================================================
# CONTROL MODE DETECTION & LOCKING
# ==============================================================================

func set_control_mode(mode : ControlMode, lock_mode : bool = false) -> void:
	control_mode_locked = lock_mode
	if current_control_mode != mode:
		current_control_mode = mode
		apply_input_bindings()
		input_mode_changed.emit()

func _input(event : InputEvent) -> void:
	if control_mode_locked:
		return
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) >= 0.5):
		if current_control_mode != ControlMode.CONTROLLER:
			current_control_mode = ControlMode.CONTROLLER
			input_mode_changed.emit()
	elif event is InputEventScreenTouch or event is InputEventScreenDrag:
		if current_control_mode != ControlMode.TOUCH:
			current_control_mode = ControlMode.TOUCH
			input_mode_changed.emit()
	elif event is InputEventKey or (event is InputEventMouseButton and event.pressed and event.device >= 0):
		if current_control_mode != ControlMode.KEYBOARD_MOUSE:
			current_control_mode = ControlMode.KEYBOARD_MOUSE
			input_mode_changed.emit()


static func should_use_touch_button_press() -> bool:
	if current_control_mode == ControlMode.TOUCH:
		return true
	if current_control_mode == ControlMode.AUTO and DisplayServer.is_touchscreen_available():
		return true
	return false

func get_input_mode() -> void:
	if not control_mode_locked:
		if Input.get_connected_joypads().size() > 0:
			current_control_mode = ControlMode.CONTROLLER
		elif DisplayServer.is_touchscreen_available():
			current_control_mode = ControlMode.TOUCH
		else:
			current_control_mode = ControlMode.KEYBOARD_MOUSE


func _on_touchscreen_toggled() -> void:
	set_control_mode(ControlMode.TOUCH, true)


func _on_controller_toggled() -> void:
	set_control_mode(ControlMode.CONTROLLER, true)


func _on_keyboard_mouse_toggled() -> void:
	set_control_mode(ControlMode.KEYBOARD_MOUSE, true)


func _on_control_lock_toggled() -> void:
	control_mode_locked = false
	get_input_mode()
	apply_input_bindings()
	input_mode_changed.emit()


# ==============================================================================
# INPUT MAP APPLICATION & SERIALIZATION HELPERS
# ==============================================================================

static func apply_input_bindings() -> void:
	var bind_kbm : bool = (not control_mode_locked) or (current_control_mode in [ControlMode.AUTO, ControlMode.KEYBOARD_MOUSE, ControlMode.TOUCH])
	var bind_pad : bool = (not control_mode_locked) or (current_control_mode in [ControlMode.AUTO, ControlMode.CONTROLLER])

	for action_name : String in MOUSE_KEYBOARD_DEFAULT_INPUTS.keys():
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		InputMap.action_erase_events(action_name)

		if bind_kbm:
			for token : Variant in mouse_keyboard_inputs.get(action_name, []):
				var ev : InputEvent = create_input_event_from_string(str(token))
				if ev != null:
					InputMap.action_add_event(action_name, ev)

		if bind_pad:
			for token : Variant in controller_inputs.get(action_name, []):
				var ev : InputEvent = create_input_event_from_string(str(token))
				if ev != null:
					InputMap.action_add_event(action_name, ev)


static func reset_all_input_bindings() -> void:
	mouse_keyboard_inputs = MOUSE_KEYBOARD_DEFAULT_INPUTS.duplicate(true)
	controller_inputs = CONTROLLER_DEFAULT_INPUTS.duplicate(true)
	apply_input_bindings()

static func create_input_event_from_string(event_name : String) -> InputEvent:
	if event_name.is_empty():
		return null
	if event_name == "MouseWheelUp":
		event_name = "mouse_4"
	elif event_name == "MouseWheelDown":
		event_name = "mouse_5"
	elif event_name == "+":
		event_name = "Equal"
	elif event_name == "-":
		event_name = "Minus"

	if event_name.begins_with("mouse_"):
		var mb : InputEventMouseButton = InputEventMouseButton.new()
		mb.button_index = int(event_name.split("_")[1]) as MouseButton
		return mb
	if event_name.begins_with("JoyAxis_"):
		var normalized : String = event_name.replace(" -", "_Neg").replace(" +", "_Pos")
		var parts : PackedStringArray = normalized.split("_")
		var jm : InputEventJoypadMotion = InputEventJoypadMotion.new()
		jm.axis = int(parts[1]) as JoyAxis
		jm.axis_value = -1.0 if (parts.size() > 2 and parts[2] == "Neg") else 1.0
		return jm
	if event_name.begins_with("JoyButton_"):
		var jb : InputEventJoypadButton = InputEventJoypadButton.new()
		jb.button_index = int(event_name.split("_")[1]) as JoyButton
		return jb

	var key_ev : InputEventKey = InputEventKey.new()
	var code : Key = OS.find_keycode_from_string(event_name)
	key_ev.keycode = code
	key_ev.physical_keycode = code
	return key_ev if code != KEY_NONE else null


static func format_dict_value(event : InputEvent) -> String:
	if event is InputEventKey:
		var code : Key = event.keycode if event.keycode != KEY_NONE else event.physical_keycode
		return OS.get_keycode_string(code)
	if event is InputEventMouseButton:
		return "mouse_%d" % event.button_index
	if event is InputEventJoypadButton:
		return "JoyButton_%d" % event.button_index
	if event is InputEventJoypadMotion:
		return "JoyAxis_%d_%s" % [event.axis, "Neg" if event.axis_value < 0.0 else "Pos"]
	return ""


static func format_event_display_string(event : InputEvent) -> String:
	if event == null:
		return "Unbound"
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT: return "Left Click"
			MOUSE_BUTTON_RIGHT: return "Right Click"
			MOUSE_BUTTON_MIDDLE: return "Middle Click"
			MOUSE_BUTTON_WHEEL_UP: return "Wheel Up"
			MOUSE_BUTTON_WHEEL_DOWN: return "Wheel Down"
			_: return "Mouse %d" % event.button_index
	if event is InputEventJoypadButton:
		return "Pad Button %d" % event.button_index
	if event is InputEventJoypadMotion:
		return "Axis %d (%s)" % [event.axis, "-" if event.axis_value < 0.0 else "+"]
	var input_string : String = event.as_text().trim_suffix(" (Physical)")
	var string_parts : PackedStringArray = input_string.split("(")
	if string_parts.size() > 1:
		input_string = string_parts[1].split(")")[0]
	return input_string

static func debug_print_input_map(include_builtin_ui : bool = false) -> void:
	var kbm_dump : Dictionary = {}
	var pad_dump : Dictionary = {}

	var actions : Array[StringName] = InputMap.get_actions()
	actions.sort()

	print("=== INPUT MAP DUMP ===")
	for action : StringName in actions:
		var action_str : String = String(action)
		if not include_builtin_ui and action_str.begins_with("ui_"):
			continue

		var events : Array[InputEvent] = InputMap.action_get_events(action)
		var kbm_list : Array[String] = []
		var pad_list : Array[String] = []
		var readable : Array[String] = []

		for ev : InputEvent in events:
			readable.append(format_event_display_string(ev))
			var token : String = format_dict_value(ev)
			if token.is_empty():
				continue
			if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
				pad_list.append(token)
			else:
				kbm_list.append(token)

		kbm_dump[action_str] = kbm_list
		pad_dump[action_str] = pad_list
		print("  %-18s -> %s" % [action_str, " | ".join(readable) if not readable.is_empty() else "(none)"])

	print("\n--- Ready for GlobalSettings ---")
	print("const MOUSE_KEYBOARD_DEFAULT_INPUTS : Dictionary[String, Array] = ", JSON.stringify(kbm_dump, "\t"))
	print("const CONTROLLER_DEFAULT_INPUTS : Dictionary[String, Array] = ", JSON.stringify(pad_dump, "\t"))
	print("======================")

# ==============================================================================
# AUDIO & CULLING
# ==============================================================================

func init_audio_settings() -> void:
	if OS.is_debug_build():
		set_music_volume(-100.0)
	else:
		set_music_volume(0.0)

	set_sfx_volume(2.5)


func enforce_cull_thresholds() -> void:
	culling = true
	var decals : Array = get_tree().get_nodes_in_group("decals")
	if decals.size() > DECAL_CULL_THRESHOLD:
		var to_remove : int = decals.size() - DECAL_CULL_THRESHOLD
		var i : int = 0
		for decal in decals:
			if not is_instance_valid(decal) or decal.is_queued_for_deletion() or not decal.is_inside_tree() or decal.has_meta("cull_started"):
				continue
			var decal_tween : Tween = decal.create_tween()
			decal_tween.tween_property(decal, "modulate:a", 0.0, 5.0)
			decal_tween.tween_callback(decal.queue_free)
			decal.set_meta("cull_started", true)
			i += 1
			if i >= to_remove or i >= decals.size():
				break
			if i % 50 == 0:
				await get_tree().process_frame

	var physics_flavours : Array = get_tree().get_nodes_in_group("flavor_physics")
	if physics_flavours.size() > PHYSICS_CULL_THRESHOLD:
		var to_remove : int = physics_flavours.size() - PHYSICS_CULL_THRESHOLD
		var i : int = 0
		for flavour in physics_flavours:
			if not is_instance_valid(flavour) or flavour.is_queued_for_deletion() or not flavour.is_inside_tree() or flavour.has_meta("cull_started"):
				continue
			var flavour_tween : Tween = flavour.create_tween()
			flavour_tween.tween_property(flavour, "modulate:a", 0.0, 5.0)
			flavour_tween.tween_callback(flavour.queue_free)
			flavour.set_meta("cull_started", true)
			i += 1
			if i >= to_remove or i >= physics_flavours.size():
				break
			if i % 50 == 0:
				await get_tree().process_frame
	culling = false


func set_sfx_volume(value : float) -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), value)
	sfx_volume = value


func set_music_volume(value : float) -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), value)
	music_volume = value
