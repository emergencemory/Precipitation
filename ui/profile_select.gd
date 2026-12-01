extends MarginContainer
class_name ProfileSelect


const DELETE_ICON : Texture2D = preload("res://ui/assets/trash.png")

@onready var load_button: Button = $PanelContainer/MenuContainer/LoadButton
@onready var load_container: VBoxContainer = $PanelContainer/MenuContainer/LoadContainer
@onready var close_button: Button = $PanelContainer/MenuContainer/CloseButton
@onready var ship_name: LineEdit = $PanelContainer/MenuContainer/ShipName
@onready var create_button: Button = $PanelContainer/MenuContainer/CreateButton

var selected_profile_id : String = ""
var current_profile_id : String = ""

func _ready() -> void:
	var err : Error = Error.OK
	err = load_button.pressed.connect(_on_load_button_pressed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("Load button failed to connect load signal.")

	err = close_button.pressed.connect(_on_close_button_pressed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("Options failed to connect close button.")
	
	err = create_button.pressed.connect(_on_create_button_pressed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("Options failed to connect create button.")

func initialize(context : Dictionary = {}) -> void:
	if not context.get("current_profile", null) is String:
		if OS.is_debug_build():
			printerr("Profile select received invalid init context.")
		return
		
	current_profile_id = context["current_profile"]
	for child : Control in load_container.get_children():
		child.queue_free()
	create_button.visible = true
	ship_name.visible = true
	load_button.visible = false
	if OS.is_debug_build():
		print("Load menu called with current profile_id: ", current_profile_id, " current profiles: ", ProfileModule.availiable_profiles.size())
	for profile : Dictionary in ProfileModule.availiable_profiles:
		var entry_hbox : HBoxContainer = HBoxContainer.new()
		load_container.add_child(entry_hbox)
		
		var profile_button : Button = Button.new()
		entry_hbox.add_child(profile_button)
		profile_button.size_flags_horizontal = SIZE_EXPAND_FILL
		var delete_button : Button = Button.new()
		delete_button.icon = DELETE_ICON
		entry_hbox.add_child(delete_button)
		delete_button.custom_maximum_size = Vector2(31, 31)
		delete_button.custom_minimum_size = Vector2(31, 31)
		delete_button.expand_icon = true
		profile_button.text = "Ship name: " + profile.get("ship_name", "invalid")
		profile_button.toggle_mode = true
		if profile.get("profile_id", "") == current_profile_id:
			profile_button.disabled = true
			delete_button.disabled = true
		else:
			var err : Error = delete_button.pressed.connect(_on_delete_button_pressed.bind(profile.get("profile_id", ""))) as Error
			if not err == Error.OK and OS.is_debug_build():
				printerr("Profile button failed to connect toggled signal.")
			err = profile_button.toggled.connect(_on_profile_button_pressed.bind(profile_button, profile.get("profile_id", ""))) as Error
			if not err == Error.OK and OS.is_debug_build():
				printerr("Profile button failed to connect toggled signal.")
		

func _on_profile_button_pressed(toggled : bool, profile_button : Button, profile_id : String) -> void:
	for child : Control in load_container.get_children():
		if child is HBoxContainer:
			for sub_child : Control in child.get_children():
				#if child == profile_button:
				#	continue
				if sub_child is Button:
					var child_button : Button = sub_child
					child_button.set_pressed_no_signal(false)
					if OS.is_debug_build():
						print("Button deselected: ", child_button)
				else:
					if OS.is_debug_build():
						printerr("Child not a button: ", child)
		else:
			if OS.is_debug_build():
				printerr("Child not an hbox: ", child)
	if toggled:
		selected_profile_id = profile_id
		load_button.visible = true
		create_button.visible = false
		ship_name.visible = false
		profile_button.set_pressed_no_signal(true)
		if OS.is_debug_build():
			print("Button selected: ", profile_button)
	else:
		selected_profile_id = ""
		create_button.visible = true
		ship_name.visible = true
		load_button.visible = false

func _on_load_button_pressed() -> void:
	if selected_profile_id != "":
		SignalBus.request_load_profile.emit(selected_profile_id)
	else:
		if OS.is_debug_build():
			printerr("Load button pressed with no profle selected.")
		return
	load_button.visible = false
	_on_close_button_pressed()

func _on_delete_button_pressed(profile_id : String = "") -> void:
	SignalBus.request_delete_profile.emit(profile_id)
	await get_tree().create_timer(0.1).timeout
	SignalBus.request_profile_select.emit()
	#initialize(current_profile_id)

func _on_create_button_pressed() -> void:
	SignalBus.request_new_profile.emit(ship_name.text)
	_on_close_button_pressed()

func _on_close_button_pressed() -> void:
	SignalBus.request_overlay.emit(UIManager.OverlayType.NONE, {})
	SignalBus.request_sfx.emit(GameManager.SFXType.HUM)
