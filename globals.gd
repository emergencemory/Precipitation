extends Node
class_name GlobalSettings

func _ready() -> void:
	if OS.is_debug_build():
		print("GlobalSettings: Debug build")