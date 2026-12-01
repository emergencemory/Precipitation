extends MarginContainer
class_name  Summary



@onready var accept_button: Button = $PanelContainer/VBoxContainer/AcceptButton

func _ready() -> void:
	var err : Error = Error.OK
	err = accept_button.pressed.connect(_on_accept_button_pressed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("Summary failed to connect accept button signal")

func _on_accept_button_pressed() -> void:
	SignalBus.request_game_state.emit(GameManager.GameState.READY)
	SignalBus.request_sfx.emit(GameManager.SFXType.WURBLE)


#TODO fill in crew status, lvl/(match)xp/kills, ship name, win/loss 
func initialize(context : Dictionary) -> void:
	var current_profile : Dictionary = context.get("profile_data", {})

	if OS.is_debug_build():
		print("Summary init with ship: ", current_profile.get("ship_name", "Invalid"))