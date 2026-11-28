extends Control
class_name BoardingHud

@onready var crew_container: CrewContainer = $CrewContainer

#TODO fill in various fields and displays
func initialize(context : Dictionary) -> void:
	var current_profile : Dictionary = context.get("profile_data", {})
	if OS.is_debug_build():
		print("Boarding hud init with ship: ", current_profile.get("ship_name", "Invalid"))
	if is_instance_valid(crew_container):
		crew_container.initialize(current_profile, MatchManager.MatchState.BOARDING_PHASE)
	elif OS.is_debug_build():
		printerr("Boarding hud initialized without a crew container")
#TODO hook up phase manager / turn manager signals
#TODO send out signals affecting game state