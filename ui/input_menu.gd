#extends MarginContainer
#class_name InputSettings
#
#const INPUT_BUTTON_SCENE : PackedScene = preload("res://ui/input_button.tscn")
#const MAX_SLOTS_PER_ACTION : int = 2
#const COLUMN_SEPARATION_PX : int = 24
#const ROW_SEPARATION_PX : int = 6
#
#@onready var touchscreen_button : CheckButton = $SubMenuMargin/SettingsSubMenu/InputSettingsMenu/ToggleContainer/TouchscreenButton
#@onready var controller_button : CheckButton = $SubMenuMargin/SettingsSubMenu/InputSettingsMenu/ToggleContainer/ControllerButton
#@onready var alt_controls_button : CheckButton = $SubMenuMargin/SettingsSubMenu/InputSettingsMenu/ToggleContainer/AltControlsButton
#@onready var input_container : Container = $SubMenuMargin/SettingsSubMenu/InputSettingsMenu/InputContainer
#@onready var reset_button : Button = $SubMenuMargin/SettingsSubMenu/InputSettingsMenu/ResetButton
#@onready var sub_menu_back_button : Button = $SubMenuMargin/SettingsSubMenu/SubMenuBackButton
#
#var is_remapping : bool = false
#var action_to_remap : String = ""
#var remapping_slot : int = 0
#var remapping_button : Button = null
#var _editing_controller : bool = false
#var _slot_buttons : Dictionary = {} # String -> Array[Button]
#
#
#func _ready() -> void:
#	sub_menu_back_button.pressed.connect(_on_sub_menu_close_button_pressed)
#	touchscreen_button.toggled.connect(_on_touchscreen_button_toggled)
#	controller_button.toggled.connect(_on_controller_button_toggled)
#	alt_controls_button.toggled.connect(_on_alt_controls_button_toggled)
#	reset_button.pressed.connect(_on_reset_button_pressed)
#	initialize_inputs()
#
#
#func _on_sub_menu_close_button_pressed() -> void:
#	_persist_to_active_profile()
#	queue_free()
#
#
#func initialize_inputs() -> void:
#	_editing_controller = (GlobalSettings.current_control_mode == GlobalSettings.ControlMode.CONTROLLER)
#	_sync_mode_toggles()
#	GlobalSettings.apply_input_bindings()
#	_create_action_list()
#
#
#func _sync_mode_toggles() -> void:
#	touchscreen_button.set_pressed_no_signal(GlobalSettings.current_control_mode == GlobalSettings.ControlMode.TOUCH)
#	controller_button.set_pressed_no_signal(_editing_controller)
#	alt_controls_button.set_pressed_no_signal(not GlobalSettings.control_mode_locked)
#
#
#func _get_active_binding_dict() -> Dictionary[String, Array]:
#	return GlobalSettings.controller_inputs if _editing_controller else GlobalSettings.mouse_keyboard_inputs
#
#
#func _create_action_list() -> void:
#	for item : Node in input_container.get_children():
#		item.queue_free()
#	_slot_buttons.clear()
#
#	var columns_hbox : HBoxContainer = HBoxContainer.new()
#	columns_hbox.name = "ColumnsHBox"
#	columns_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
#	columns_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
#	columns_hbox.add_theme_constant_override("separation", COLUMN_SEPARATION_PX)
#	input_container.add_child(columns_hbox)
#
#	var left_column : VBoxContainer = VBoxContainer.new()
#	left_column.name = "LeftInputColumn"
#	left_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
#	left_column.add_theme_constant_override("separation", ROW_SEPARATION_PX)
#	columns_hbox.add_child(left_column)
#
#	var right_column : VBoxContainer = VBoxContainer.new()
#	right_column.name = "RightInputColumn"
#	right_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
#	right_column.add_theme_constant_override("separation", ROW_SEPARATION_PX)
#	columns_hbox.add_child(right_column)
#
#	var active_dict : Dictionary[String, Array] = _get_active_binding_dict()
#	var action_keys : Array[String] = GlobalSettings.ACTION_DISPLAY_NAMES.keys()
#	var half_count : int = ceili(float(action_keys.size()) / 2.0)
#
#	for i : int in range(action_keys.size()):
#		var action_name : String = action_keys[i]
#		var target_column : VBoxContainer = left_column if i < half_count else right_column
#
#		var row : HBoxContainer = HBoxContainer.new()
#		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
#		target_column.add_child(row)
#
#		var tokens : Array = active_dict.get(action_name, [])
#		var row_buttons : Array[Button] = []
#
#		for slot_idx : int in range(MAX_SLOTS_PER_ACTION):
#			var btn : Button = INPUT_BUTTON_SCENE.instantiate()
#			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
#			var action_label : Label = btn.find_child("LabelAction")
#			var input_label : Label = btn.find_child("LabelInput")
#
#			action_label.text = GlobalSettings.ACTION_DISPLAY_NAMES[action_name] if slot_idx == 0 else "Alt"
#			var token : String = str(tokens[slot_idx]) if slot_idx < tokens.size() else ""
#			var ev : InputEvent = GlobalSettings.create_input_event_from_string(token)
#			input_label.text = GlobalSettings.format_event_display_string(ev) if ev != null else "—"
#
#			row.add_child(btn)
#			row_buttons.append(btn)
#			btn.pressed.connect(_on_input_button_pressed.bind(btn, action_name, slot_idx))
#
#		_slot_buttons[action_name] = row_buttons
#
#
#func _on_input_button_pressed(button : Button, action_name : String, slot_idx : int) -> void:
#	if is_remapping:
#		return
#	is_remapping = true
#	action_to_remap = action_name
#	remapping_slot = slot_idx
#	remapping_button = button
#	button.find_child("LabelInput").text = "Press input (Del to clear)..."
#
#
#func _input(event : InputEvent) -> void:
#	if not is_remapping:
#		return
#
#	var valid_event : bool = false
#	if _editing_controller:
#		valid_event = (
#			(event is InputEventJoypadButton and event.pressed)
#			or (event is InputEventJoypadMotion and absf(event.axis_value) >= 0.5)
#		)
#	else:
#		valid_event = (
#			(event is InputEventKey and event.pressed and not event.echo)
#			or (event is InputEventMouseButton and event.pressed)
#		)
#
#	if not valid_event:
#		return
#
#	if event is InputEventMouseButton and event.double_click:
#		event.double_click = false
#
#	if event is InputEventKey and event.keycode == KEY_ESCAPE:
#		is_remapping = false
#		action_to_remap = ""
#		remapping_button = null
#		_create_action_list()
#		accept_event()
#		return
#
#	var active_dict : Dictionary[String, Array] = _get_active_binding_dict()
#	var is_clear : bool = (event is InputEventKey and event.keycode == KEY_DELETE and remapping_slot > 0)
#	var new_val : String = "" if is_clear else GlobalSettings.format_dict_value(event)
#
#	if not is_clear and new_val.is_empty():
#		return
#
#	if not new_val.is_empty():
#		for other_action : String in active_dict.keys():
#			var is_move_pan_pair : bool = (
#				(action_to_remap.begins_with("move_") and other_action.begins_with("pan_"))
#				or (action_to_remap.begins_with("pan_") and other_action.begins_with("move_"))
#			)
#			if is_move_pan_pair:
#				continue
#
#			var list : Array = active_dict[other_action]
#			for idx : int in range(list.size() - 1, -1, -1):
#				if str(list[idx]) == new_val:
#					list.remove_at(idx)
#
#	var target_list : Array = active_dict.get(action_to_remap, [])
#	while target_list.size() <= remapping_slot:
#		target_list.append("")
#	target_list[remapping_slot] = new_val
#
#	var compacted : Array = []
#	for t : Variant in target_list:
#		if not str(t).is_empty():
#			compacted.append(str(t))
#	active_dict[action_to_remap] = compacted
#
#	GlobalSettings.apply_input_bindings()
#	_create_action_list()
#	is_remapping = false
#	action_to_remap = ""
#	remapping_button = null
#	_persist_to_active_profile()
#	accept_event()
#
#
#func _on_reset_button_pressed() -> void:
#	if _editing_controller:
#		GlobalSettings.controller_inputs = GlobalSettings.CONTROLLER_DEFAULT_INPUTS.duplicate(true)
#	else:
#		GlobalSettings.mouse_keyboard_inputs = GlobalSettings.MOUSE_KEYBOARD_DEFAULT_INPUTS.duplicate(true)
#	GlobalSettings.apply_input_bindings()
#	_create_action_list()
#	_persist_to_active_profile()
#
#
#func _on_touchscreen_button_toggled(pressed : bool) -> void:
#	if pressed:
#		_editing_controller = false
#		GlobalSettings.current_control_mode = GlobalSettings.ControlMode.TOUCH
#		GlobalSettings.control_mode_locked = true
#	else:
#		GlobalSettings.current_control_mode = GlobalSettings.ControlMode.KEYBOARD_MOUSE
#		GlobalSettings.control_mode_locked = false
#	_sync_mode_toggles()
#	GlobalSettings.apply_input_bindings()
#	_create_action_list()
#	_persist_to_active_profile()
#
#
#func _on_controller_button_toggled(pressed : bool) -> void:
#	_editing_controller = pressed
#	if pressed:
#		GlobalSettings.current_control_mode = GlobalSettings.ControlMode.CONTROLLER
#		GlobalSettings.control_mode_locked = true
#	else:
#		GlobalSettings.current_control_mode = GlobalSettings.ControlMode.KEYBOARD_MOUSE
#		GlobalSettings.control_mode_locked = false
#	_sync_mode_toggles()
#	GlobalSettings.apply_input_bindings()
#	_create_action_list()
#	_persist_to_active_profile()
#
#
#func _on_alt_controls_button_toggled(pressed : bool) -> void:
#	GlobalSettings.control_mode_locked = not pressed
#	if pressed:
#		GlobalSettings.current_control_mode = GlobalSettings.ControlMode.AUTO
#	_sync_mode_toggles()
#	GlobalSettings.apply_input_bindings()
#	_persist_to_active_profile()
#
#
#func _persist_to_active_profile() -> void:
#	if is_instance_valid(GameManager) and GameManager.get("current_profile") is Dictionary and not GameManager.current_profile.is_empty():
#		ProfileModule.save_profile(GameManager.current_profile)

extends VBoxContainer
class_name InputSettings

const INPUT_BUTTON_SCENE : PackedScene = preload("res://ui/input_button.tscn")
const MAX_SLOTS_PER_ACTION : int = 2

@onready var controller_button : CheckButton = $ControllerButton
@onready var input_container : VBoxContainer = $ScrollContainer/InputContainer
@onready var reset_button : Button = $ResetButton
@onready var close_button: Button = $CloseButton


var is_remapping : bool = false
var action_to_remap : String = ""
var remapping_button : Button = null
var _editing_controller : bool = false
var remapping_slot : int = 0
var _slot_buttons : Dictionary = {} # action_name -> Array[Button]

func _ready() -> void:
	controller_button.toggled.connect(_on_controller_button_toggled)
	reset_button.pressed.connect(_on_reset_button_pressed)
	close_button.pressed.connect(_on_close_button_pressed)
	initialize_inputs()


func _on_close_button_pressed() -> void:
	_persist_to_active_profile()
	SignalBus.request_overlay.emit(UIManager.OverlayType.NONE, {})
	SignalBus.request_sfx.emit(GameManager.SFXType.HUM)


func initialize_inputs() -> void:
	_editing_controller = (GlobalSettings.current_control_mode == GlobalSettings.ControlMode.CONTROLLER)
	_sync_mode_toggles()
	GlobalSettings.apply_input_bindings()
	_create_action_list()


func _sync_mode_toggles() -> void:
	controller_button.set_pressed_no_signal(_editing_controller)


func _get_active_binding_dict() -> Dictionary[String, Array]:
	return GlobalSettings.controller_inputs if _editing_controller else GlobalSettings.mouse_keyboard_inputs

func _create_action_list() -> void:
	for item : Node in input_container.get_children():
		item.queue_free()
	_slot_buttons.clear()

	var active_dict : Dictionary[String, Array] = _get_active_binding_dict()
	for action_name : String in GlobalSettings.ACTION_DISPLAY_NAMES.keys():
		var row : HBoxContainer = HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		input_container.add_child(row)

		var tokens : Array = active_dict.get(action_name, [])
		var row_buttons : Array[Button] = []

		for slot_idx : int in range(MAX_SLOTS_PER_ACTION):
			var btn : Button = INPUT_BUTTON_SCENE.instantiate()
			#if slot_idx < 1:
			btn.size_flags_horizontal = Control.SizeFlags.SIZE_EXPAND_FILL
			#else:
			#	btn.size_flags_horizontal = Control.SizeFlags.SIZE_FILL
			var action_label : Label = btn.find_child("LabelAction")
			var input_label : Label = btn.find_child("LabelInput")

			action_label.text = GlobalSettings.ACTION_DISPLAY_NAMES[action_name] if slot_idx == 0 else "(Alternate)"
			var token : String = str(tokens[slot_idx]) if slot_idx < tokens.size() else ""
			var ev : InputEvent = GlobalSettings.create_input_event_from_string(token)
			input_label.text = GlobalSettings.format_event_display_string(ev) if ev != null else "—"

			row.add_child(btn)
			row_buttons.append(btn)
			btn.pressed.connect(_on_input_button_pressed.bind(btn, action_name, slot_idx))

		_slot_buttons[action_name] = row_buttons


func _on_input_button_pressed(button : Button, action_name : String, slot_idx : int) -> void:
	if is_remapping:
		return
	is_remapping = true
	action_to_remap = action_name
	remapping_slot = slot_idx
	remapping_button = button
	button.find_child("LabelInput").text = "Press input (Del to clear)..."

func _input(event : InputEvent) -> void:
	if not is_remapping:
		return

	var valid_event : bool = false
	if _editing_controller:
		valid_event = (
			(event is InputEventJoypadButton and event.pressed)
			or (event is InputEventJoypadMotion and absf(event.axis_value) >= 0.5)
		)
	else:
		valid_event = (
			(event is InputEventKey and event.pressed and not event.echo)
			or (event is InputEventMouseButton and event.pressed)
		)

	if not valid_event:
		return

	if event is InputEventMouseButton and event.double_click:
		event.double_click = false

	# Cancel remapping if Escape is pressed on keyboard
	if event is InputEventKey and event.keycode == KEY_ESCAPE:
		is_remapping = false
		action_to_remap = ""
		remapping_button = null
		_create_action_list()
		accept_event()
		return



	var active_dict : Dictionary[String, Array] = _get_active_binding_dict()

	# Pressing Delete clears an optional secondary slot
	var is_clear : bool = (event is InputEventKey and event.keycode == KEY_DELETE and remapping_slot > 0)
	var new_val : String = "" if is_clear else GlobalSettings.format_dict_value(event)

	
	if not new_val.is_empty():
		# Remove duplicate binding from any other action or slot on this device
		for other_action : String in active_dict.keys():
			var is_move_pan_pair : bool = (
				(action_to_remap.begins_with("move_") and other_action.begins_with("pan_"))
				or (action_to_remap.begins_with("pan_") and other_action.begins_with("move_"))
			)
			if is_move_pan_pair:
				continue
			var list : Array = active_dict[other_action]
			for i : int in range(list.size() - 1, -1, -1):
				if str(list[i]) == new_val:
					list.remove_at(i)

	var target_list : Array = active_dict.get(action_to_remap, [])
	while target_list.size() <= remapping_slot:
		target_list.append("")
	target_list[remapping_slot] = new_val

	# Strip empty trailing/middle gaps so ["", "X"] compacts cleanly to ["X"]
	var compacted : Array = []
	for t : Variant in target_list:
		if not str(t).is_empty():
			compacted.append(str(t))
	active_dict[action_to_remap] = compacted

	GlobalSettings.apply_input_bindings()
	_create_action_list()
	is_remapping = false
	action_to_remap = ""
	remapping_button = null
	_persist_to_active_profile()
	accept_event()
	SignalBus.request_focus_menu.emit()


func _on_reset_button_pressed() -> void:
	if _editing_controller:
		GlobalSettings.controller_inputs = GlobalSettings.CONTROLLER_DEFAULT_INPUTS.duplicate(true)
	else:
		GlobalSettings.mouse_keyboard_inputs = GlobalSettings.MOUSE_KEYBOARD_DEFAULT_INPUTS.duplicate(true)
	GlobalSettings.apply_input_bindings()
	_create_action_list()
	_persist_to_active_profile()


func _on_touchscreen_button_toggled(pressed : bool) -> void:
	if pressed:
		_editing_controller = false
		GlobalSettings.current_control_mode = GlobalSettings.ControlMode.TOUCH
		GlobalSettings.control_mode_locked = true
	else:
		GlobalSettings.current_control_mode = GlobalSettings.ControlMode.KEYBOARD_MOUSE
		GlobalSettings.control_mode_locked = false
	_sync_mode_toggles()
	GlobalSettings.apply_input_bindings()
	_create_action_list()
	_persist_to_active_profile()


func _on_controller_button_toggled(pressed : bool) -> void:
	_editing_controller = pressed
	if pressed:
		GlobalSettings.current_control_mode = GlobalSettings.ControlMode.CONTROLLER
		GlobalSettings.control_mode_locked = true
	else:
		GlobalSettings.current_control_mode = GlobalSettings.ControlMode.KEYBOARD_MOUSE
		GlobalSettings.control_mode_locked = false
	_sync_mode_toggles()
	GlobalSettings.apply_input_bindings()
	_create_action_list()
	_persist_to_active_profile()


func _on_alt_controls_button_toggled(pressed : bool) -> void:
	# Auto-Detect toggle: unlocks automatic hot-swapping between Mouse/Keyboard, Controller, and Touch
	GlobalSettings.control_mode_locked = not pressed
	if pressed:
		GlobalSettings.current_control_mode = GlobalSettings.ControlMode.AUTO
	_sync_mode_toggles()
	GlobalSettings.apply_input_bindings()
	_persist_to_active_profile()


func _persist_to_active_profile() -> void:
	SignalBus.request_save_profile.emit()
