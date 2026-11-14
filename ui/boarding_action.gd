extends MarginContainer
class_name BoardingAction

@onready var accept_button: Button = $PanelContainer/VBoxContainer/AcceptButton

func _ready() -> void:
	var err : Error = Error.OK
	err = accept_button.pressed.connect(on_accept_button_pressed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("Boarding Action failed to connect accept button signal")

func on_accept_button_pressed() -> void:
	#HACK
	SignalBus.match_over.emit()
	SignalBus.request_sfx.emit(GameManager.SFXType.CLICK_TAP_1)


#TODO fill in crew status/action points and equipment and action buttons
func initialize(current_profile : Dictionary) -> void:
	if OS.is_debug_build():
		print("Boarding Action init with ship: ", current_profile.get("ship_name", "Invalid"))