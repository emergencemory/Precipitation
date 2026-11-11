extends Node2D
class_name InputManager

signal request_game_state(state: GameManager.GameState)

func initialize() -> void:
	request_game_state.emit(GameManager.GameState.READY)