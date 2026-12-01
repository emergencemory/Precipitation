extends MarginContainer
class_name SystemAction



@onready var accept_button: Button = $PanelContainer/VBoxContainer/AcceptButton

func _ready() -> void:
	var err : Error = Error.OK
	err = accept_button.pressed.connect(_on_accept_button_pressed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("System Action failed to connect accept button signal")

func _on_accept_button_pressed() -> void:
	#HACK
	SignalBus.ship_disabled.emit()
	SignalBus.request_sfx.emit(GameManager.SFXType.WURBLE)


#TODO fill in system type and current orders
func initialize(context : Dictionary) -> void:
	var current_profile : Dictionary = context.get("profile_data", {})
	if OS.is_debug_build():
		print("System Action init with ship: ", current_profile.get("ship_name", "Invalid"))