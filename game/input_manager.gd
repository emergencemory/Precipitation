extends Node2D
class_name InputManager



func initialize() -> void:
	SignalBus.request_game_state.emit(GameManager.GameState.READY)