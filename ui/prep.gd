extends MarginContainer
class_name Prep

@onready var accept_button: Button = $DialogueBox/PanelContainer/VBoxContainer/AcceptButton


func _ready() -> void:
	var err : Error = Error.OK
	err = accept_button.pressed.connect(_on_accept_button_pressed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("Prep failed to connect accept button signal")

func _on_accept_button_pressed() -> void:
	SignalBus.request_accept_prep.emit()
	SignalBus.request_sfx.emit(GameManager.SFXType.CLICK_TAP_1)

#TODO fill in various crew stats/inventory
func initialize(current_profile : Dictionary) -> void:
	if OS.is_debug_build():
		print("Prep init with ship: ", current_profile.get("ship_name", "Invalid"))

#TODO send out signals affecting profile data
