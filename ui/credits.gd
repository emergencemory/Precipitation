extends MarginContainer
class_name Credits



@onready var close_button: Button = $PanelContainer/VBoxContainer/CloseButton

func _ready() -> void:
	var err : Error = Error.OK

	err = close_button.pressed.connect(_on_close_button_pressed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("Credits failed to connect close button.")

func _on_close_button_pressed() -> void:
	SignalBus.request_overlay.emit(UIManager.OverlayType.NONE, {})
	SignalBus.request_sfx.emit(GameManager.SFXType.HUM)