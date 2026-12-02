extends Node
class_name GlobalSettings



enum ControlMode {
	AUTO,
	KEYBOARD_MOUSE,
	CONTROLLER,
	TOUCH
}


const DECAL_CULL_THRESHOLD : int = 1000
const PHYSICS_CULL_THRESHOLD : int = 500


var rng_seed : int = 0
var sfx_volume : float = 0.0
var stored_sfx_level : float = 0.0
var music_volume : float = 0.0
var stored_music_level : float = 0.0


var current_control_mode : ControlMode = ControlMode.AUTO:
	set(value):
		if value != current_control_mode:
			current_control_mode = value
			emit_signal("input_mode_changed")

var control_mode_locked : bool = false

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
	
	SignalBus.toggle_control_lock.connect(_on_control_lock_toggled)
	SignalBus.toggle_touchscreen.connect(_on_touchscreen_toggled)
	SignalBus.toggle_controller.connect( _on_controller_toggled)
	SignalBus.toggle_keyboard_mouse.connect(_on_keyboard_mouse_toggled)

	

func _process(delta: float) -> void:
	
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
		if (delta_average > 0.035 or spike_frames > 30):
			if not culling:
				enforce_cull_thresholds()
		
		process_delta_total = 0.0
		process_samples = 0
		spike_frames = 0
		
		

## inputs
func _input(event: InputEvent) -> void:
	if Globals.control_mode_locked:
		return
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		current_control_mode = ControlMode.CONTROLLER
	elif event is InputEventScreenTouch or event is InputEventScreenDrag:
		current_control_mode = ControlMode.TOUCH
	elif event is InputEventKey or event is InputEventMouseButton:
		current_control_mode = ControlMode.KEYBOARD_MOUSE


func get_input_mode() -> void:
	if not control_mode_locked:
		var joypads : Array = Input.get_connected_joypads()
		if joypads.size() > 0:
			current_control_mode = ControlMode.CONTROLLER
		elif DisplayServer.is_touchscreen_available():
			current_control_mode = ControlMode.TOUCH
		else:
			current_control_mode = ControlMode.KEYBOARD_MOUSE

func _on_touchscreen_toggled() -> void:
	current_control_mode = ControlMode.TOUCH
	control_mode_locked = true

func _on_controller_toggled() -> void:
	current_control_mode = ControlMode.CONTROLLER
	control_mode_locked = true

func _on_keyboard_mouse_toggled() -> void:
	current_control_mode = ControlMode.KEYBOARD_MOUSE
	control_mode_locked = true

func _on_control_lock_toggled() -> void:
	control_mode_locked = false

func init_audio_settings() -> void:
	#if OS.is_debug_build():
	#	print("setting music volume to: -100.0")
	#	set_music_volume(-80.0)
	#	set_sfx_volume(2.5)
	#	return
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
			i+= 1
			if i >= to_remove or i >= physics_flavours.size():
				break
			if i % 50 == 0:
				await get_tree().process_frame

	culling = false



func set_sfx_volume(value:float) -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), value)
	sfx_volume = value


func set_music_volume(value:float) -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), value)
	music_volume = value



#nst MOUSE_KEYBOARD_DEFAULT_INPUTS : Dictionary = {
#	"Use Offhand Ability": "mouse_1",
#	"Ready Offhand Ability" : "mouse_2",
#	"Menu": "mouse_3",
#	"Zoom In": "mouse_4",
#	"Zoom Out": "mouse_5",
#	"Fast Travel": "ctrl",
#	"Quest Log": "q",
#	"Inventory": "i",
#	"Party Menu" : "p",
#	"Skill Tree" : "t",
#	"Pause Overmap": "space",
#	"Speed Up Overmap" : "shift",
#	"Sheath or Draw Weapon" : "x"
#
#
#atic var mouse_keyboard_inputs : Dictionary = {
#	##"move": "mouse_motion",
#	"Use Offhand Ability": "mouse_1",
#	"Ready Offhand Ability" : "mouse_2",
#	"Menu": "mouse_3",
#	"Zoom In": "mouse_4",
#	"Zoom Out": "mouse_5",
#	"Fast Travel": "ctrl",
#	"Quest Log": "q",
#	"Inventory": "i",
#	"Party Menu" : "p",
#	"Skill Tree" : "t",
#	"Pause Overmap": "space",
#	"Speed Up Overmap" : "shift",
#	"Sheath or Draw Weapon" : "x"
#
#
#nst ALT_DEFAULT_INPUTS : Dictionary = {
#	"Move Up": "W",
#	"Move Left": "A",
#	"Move Down": "t",
#	"Move Right": "D",
#	"Use Offhand Ability": "mouse_1",
#	"Ready Offhand Ability" : "mouse_2",
#	"Menu": "mouse_3",
#	"Zoom In": "mouse_4",
#	"Zoom Out": "mouse_5",
#	"Fast Travel": "ctrl",
#	"Quest Log": "q",
#	"Inventory": "i",
#	"Party Menu" : "p",
#	"Skill Tree" : "t",
#	"Pause Overmap": "space",
#	"Speed Up Overmap" : "shift",
#	"Sheath or Draw Weapon" : "x"
#
#
#atic var alt_inputs : Dictionary = {
#	"Move Up": "W",
#	"Move Left": "A",
#	"Move Down": "t",
#	"Move Right": "D",
#	"Use Offhand Ability": "mouse_1",
#	"Ready Offhand Ability" : "mouse_2",
#	"Menu": "mouse_3",
#	"Zoom In": "mouse_4",
#	"Zoom Out": "mouse_5",
#	"Fast Travel": "ctrl",
#	"Quest Log": "q",
#	"Inventory": "i",
#	"Party Menu" : "p",
#	"Skill Tree" : "t",
#	"Pause Overmap": "space",
#	"Speed Up Overmap" : "shift",
#	"Sheath or Draw Weapon" : "x"
#
#
#nst CONTROLLER_DEFAULT_INPUTS : Dictionary = {
#	"Move Up" : "JoyAxis_1 -",
#	"Move Left" : "JoyAxis_0 -",
#	"Move Down" : "JoyAxis_1 +",
#	"Move Right" : "JoyAxis_0 +",
#	"Use Offhand Ability" : "JoyAxis_5",
#	"Ready Offhand Ability" : "JoyButton_1",
#	"Menu" : "JoyButton_6",
#	"Zoom In": "JoyButton_3",
#	"Zoom Out": "JoyButton_2",
#	"Fast Travel": "JoyButton_10",
#	"Quest Log": "JoyButton_11",
#	"Inventory": "JoyButton_12",
#	"Party Menu" : "JoyButton_14",
#	"Skill Tree" : "JoyButton_13",
#	"Pause Overmap": "JoyButton_4",
#	"Speed Up Overmap" : "JoyButton_0",
#	"Sheath or Draw Weapon" : "JoyButton_9"
#
#
#atic var controller_inputs : Dictionary = {
#	"Move Up" : "JoyAxis_1 -",
#	"Move Left" : "JoyAxis_0 -",
#	"Move Down" : "JoyAxis_1 +",
#	"Move Right" : "JoyAxis_0 +",
#	"Use Offhand Ability" : "JoyAxis_5",
#	"Ready Offhand Ability" : "JoyButton_1",
#	"Menu" : "JoyButton_6",
#	"Zoom In": "JoyButton_3",
#	"Zoom Out": "JoyButton_2",
#	"Fast Travel": "JoyButton_10",
#	"Quest Log": "JoyButton_11",
#	"Inventory": "JoyButton_12",
#	"Party Menu" : "JoyButton_14",
#	"Skill Tree" : "JoyButton_13",
#	"Pause Overmap": "JoyButton_4",
#	"Speed Up Overmap" : "JoyButton_0",
#	"Sheath or Draw Weapon" : "JoyButton_9"
#
#