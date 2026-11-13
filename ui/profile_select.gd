extends MarginContainer
class_name ProfileSelect

@onready var load_button: Button = $PanelContainer/MenuContainer/LoadButton
@onready var load_container: VBoxContainer = $PanelContainer/MenuContainer/LoadContainer
@onready var close_button: Button = $PanelContainer/MenuContainer/CloseButton

var selected_profile_id : String = ""

func _ready() -> void:
	var err : Error = Error.OK
	err = load_button.pressed.connect(_on_load_button_pressed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("Load button failed to connect load signal.")

	err = close_button.pressed.connect(_on_close_button_pressed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("Options failed to connect close button.")

func initialize(current_profile_id : String = "") -> void:
	if OS.is_debug_build():
		print("Load menu called with current profile_id: ", current_profile_id, " current profiles: ", ProfileModule.availiable_profiles.size())
	for profile : Dictionary in ProfileModule.availiable_profiles:
		var profile_button : Button = Button.new()
		load_container.add_child(profile_button)
		profile_button.text = "Ship name: " + profile.get("ship_name", "invalid")
		profile_button.toggle_mode = true
		if profile.get("profile_id", "") == current_profile_id:
			profile_button.disabled = true
		else:
			var err : Error = profile_button.toggled.connect(_on_profile_button_pressed.bind(profile_button, profile.get("profile_id", ""))) as Error
			if not err == Error.OK and OS.is_debug_build():
				printerr("Profile button failed to connect toggled signal.")
		

func _on_profile_button_pressed(toggled : bool, profile_button : Button, profile_id : String) -> void:
	for child : Node in load_container.get_children():
		if child == profile_button:
			continue
		elif child is Button:
			var child_button : Button = child
			child_button.set_pressed_no_signal(false)
	if toggled:
		selected_profile_id = profile_id
		load_button.visible = true
	else:
		selected_profile_id = ""
		load_button.visible = false

func _on_load_button_pressed() -> void:
	if selected_profile_id != "":
		SignalBus.request_load_profile.emit(selected_profile_id)
	load_button.visible = false
	_on_close_button_pressed()

func _on_close_button_pressed() -> void:
	SignalBus.request_overlay.emit(UIManager.OverlayType.NONE, {})
	SignalBus.request_sfx.emit(GameManager.SFXType.HUM)