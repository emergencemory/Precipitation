extends MarginContainer
class_name CrewContainer

@onready var card_row: HBoxContainer = $CardRow

func initialize(current_profile : Dictionary) -> void:
	var crew : Array = current_profile.get("crew", [])
	if not crew and OS.is_debug_build():
		printerr("Crew container initialized without a crew")
	for _crew_data : Variant in crew:
		if not _crew_data is CrewData:
			if OS.is_debug_build():
				printerr("Invalid crew data: " + str(_crew_data))
			continue
		var crew_data : CrewData = _crew_data
		if OS.is_debug_build():
			print("Loading crew member: " + crew_data.crew_name)