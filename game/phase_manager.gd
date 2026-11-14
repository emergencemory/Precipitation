extends Node
class_name PhaseManager

enum SystemState {
	NONE,
	GENERATOR,
	SENSORS,
	HELM,
	WEAPONS,
	BOARDING,
}

const SYSTEM_STATE_TO_STRING_DICT : Dictionary = {
	SystemState.NONE : "None",
	SystemState.GENERATOR: "Generator",
	SystemState.SENSORS: "Sensors",
	SystemState.HELM: "Helm",
	SystemState.WEAPONS: "Weapons",
	SystemState.BOARDING: "Boarding",
}
static func _system_string(state : SystemState) -> String:
	return SYSTEM_STATE_TO_STRING_DICT[state]

enum CrewState {
	NONE,
	SELECTED,
	INITIATIVE_ORDER,
}

const CREW_STATE_TO_STRING_DICT : Dictionary = {
	CrewState.NONE : "None",
	CrewState.SELECTED: "Selected",
	CrewState.INITIATIVE_ORDER: "System Phase",
}
static func _crew_string(state : CrewState) -> String:
	return CREW_STATE_TO_STRING_DICT[state]

var current_system_state : SystemState = SystemState.NONE:
	set(value):
		if value == current_system_state:
			if OS.is_debug_build():
				print("System state did not change: ", _system_string(current_system_state))
			return
		else:
			if OS.is_debug_build():
				print("System state changed from " + _system_string(current_system_state) + " to " + _system_string(value))
			current_system_state = value
			
		
var current_crew_state : CrewState = CrewState.NONE:
	set(value):
		if value == current_crew_state:
			if OS.is_debug_build():
				print("Crew state did not change: ", _crew_string(current_crew_state))
			return
		else:
			if OS.is_debug_build():
				print("Crew state changed from " + _crew_string(current_crew_state) + " to " + _crew_string(value))
			current_crew_state = value



# called from matchmanager
func _on_request_system_state(state : SystemState) -> void:
	current_system_state = state
	match state:
		SystemState.NONE:
			current_crew_state =  CrewState.NONE
		SystemState.GENERATOR, SystemState.SENSORS, SystemState.HELM, SystemState.WEAPONS:
			current_crew_state = CrewState.SELECTED
			SignalBus.request_overlay.emit(UIManager.OverlayType.SYSTEM_ACTION, {"system" : state})
		SystemState.BOARDING:
			current_crew_state = CrewState.INITIATIVE_ORDER
			SignalBus.request_overlay.emit(UIManager.OverlayType.BOARDING_ACTION, {"system" : state})

	