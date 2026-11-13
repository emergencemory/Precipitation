extends Control
class_name BoardingHud

func initialize(current_profile : Dictionary) -> void:
	if OS.is_debug_build():
		print("Boarding hud init with profile: ", current_profile)