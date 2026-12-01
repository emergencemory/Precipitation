extends Node2D
class_name InputManager



func initialize() -> void:
	SignalBus.request_game_state.emit(GameManager.GameState.READY)

#func _unhandled_input(event : InputEvent) -> void:
#	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
#		var cell : CellData = match_manager.get_world_cell(hovered_coord)
#		if cell != null:
#			cell_clicked.emit(hovered_coord, cell)
#			get_viewport().set_input_as_handled()