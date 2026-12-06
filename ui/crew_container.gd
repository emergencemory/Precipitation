extends MarginContainer
class_name CrewContainer

const CREW_CARD_SCENE : PackedScene = preload("res://ui/crew_card.tscn")

@onready var card_row : Control = $CardRow


func initialize(current_profile : Dictionary, match_state : MatchManager.MatchState = MatchManager.MatchState.NONE) -> void:
	var crew : Array = current_profile.get("crew", [])
	if not crew and OS.is_debug_build():
		printerr("Crew container initialized without a crew")
	else:
		for child : Node in card_row.get_children():
			if is_instance_valid(child) and not child.is_queued_for_deletion():
				child.queue_free()
			elif OS.is_debug_build():
				printerr("Invalid child in crew container: " + str(child))

	var living_slot_index : int = 0
	for _crew_data : Variant in crew:
		if not _crew_data is CrewData:
			if OS.is_debug_build():
				printerr("Invalid crew data: " + str(_crew_data))
			continue
		var crew_data : CrewData = _crew_data
		var assigned_slot : int = -1
		if crew_data.current_state != CrewData.CrewState.DEAD:
			assigned_slot = living_slot_index
			living_slot_index += 1

		var crew_card : CrewCard = CREW_CARD_SCENE.instantiate()
		card_row.add_child(crew_card)
		crew_card.initialize(crew_data, match_state, assigned_slot)
		if match_state == MatchManager.MatchState.PREP:
			crew_card.set_inventory(current_profile)