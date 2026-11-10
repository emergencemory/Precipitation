extends Node
class_name MessageBus

signal toggle_control_lock
signal toggle_touchscreen
signal toggle_controller
signal toggle_keyboard_mouse

func _init_signals() -> void:
	toggle_control_lock.emit()
	toggle_touchscreen.emit()
	toggle_controller.emit()
	toggle_keyboard_mouse.emit()