extends Control
class_name BoardingHud


#TODO fill in various fields and displays
func initialize(context : Dictionary) -> void:
	var current_profile : Dictionary = context.get("profile_data", {})
	if OS.is_debug_build():
		print("Boarding hud init with ship: ", current_profile.get("ship_name", "Invalid"))

#TODO hook up phase manager / turn manager signals
#TODO send out signals affecting game state