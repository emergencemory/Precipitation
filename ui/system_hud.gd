extends Control
class_name SystemHUD


func initialize(current_profile : Dictionary) -> void:
	if OS.is_debug_build():
		print("System hud init with profile: ", current_profile)