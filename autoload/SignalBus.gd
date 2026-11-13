extends Node
class_name MessageBus

signal toggle_control_lock
signal toggle_touchscreen
signal toggle_controller
signal toggle_keyboard_mouse
signal add_to_log(msg : String)
signal request_ui_state(state : UIManager.UIState)
signal request_game_state(state : GameManager.GameState)
signal request_resume

signal request_profile_select
signal request_load_profile(profile_id : String)
signal request_overlay(overlay_type : UIManager.OverlayType, context : Dictionary)

signal request_sfx(sfx_type : GameManager.SFXType)

func _init_signals() -> void:
	toggle_control_lock.emit()
	toggle_touchscreen.emit()
	toggle_controller.emit()
	toggle_keyboard_mouse.emit()
	add_to_log.emit("")
	request_ui_state.emit(UIManager.UIState.MENU)
	request_game_state.emit(GameManager.GameState.READY)
	request_resume.emit()

	request_load_profile.emit("")
	request_profile_select.emit()
	request_overlay.emit(UIManager.OverlayType.NONE, {})

	request_sfx.emit(GameManager.SFXType.NONE)