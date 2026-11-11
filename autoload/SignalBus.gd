extends Node
class_name MessageBus

signal toggle_control_lock
signal toggle_touchscreen
signal toggle_controller
signal toggle_keyboard_mouse
signal add_to_log(msg : String)
signal request_ui_state(state : UIManager.UIState)
signal request_game_state(state : GameManager.GameState)

func _init_signals() -> void:
	toggle_control_lock.emit()
	toggle_touchscreen.emit()
	toggle_controller.emit()
	toggle_keyboard_mouse.emit()
	add_to_log.emit("")
	request_ui_state.emit(UIManager.UIState.MENU)
	request_game_state.emit(GameManager.GameState.READY)