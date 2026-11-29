extends Node2D
class_name MatchManager

enum MatchState {
	NONE,
	PREP,
	SYSTEM_PHASE,
	BOARDING_PHASE,
	SUMMARY,
}

const MATCH_STATE_TO_STRING_DICT : Dictionary = {
	MatchState.NONE : "None",
	MatchState.PREP: "Prep",
	MatchState.SYSTEM_PHASE: "System Phase",
	MatchState.BOARDING_PHASE: "Boarding Phase",
	MatchState.SUMMARY: "Summary",
}
static func _state_string(state : MatchState) -> String:
	return MATCH_STATE_TO_STRING_DICT[state]

var phase_manager : PhaseManager = null
var turn_manager : TurnManager = null

var own_crew : Array[CrewData] = []
var other_crew : Array[CrewData] = []
var own_ship : ShipData = null
var other_ship : ShipData = null

var current_match_state : MatchState = MatchState.NONE

func _ready() -> void:
	var err : Error = Error.OK
	err = SignalBus.request_match_state.connect(_on_request_match_state) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("MatchManager failed to connect request match state from signal bus.")
	err = SignalBus.request_system_state.connect(_on_request_system_state) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("MatchManager failed to connect request system state from signal bus.")
	reset_match_state()

func reset_match_state() -> void:
	if OS.is_debug_build():
		print("Resetting match state.")
	own_crew.clear()
	other_crew.clear()
	#if is_instance_valid(own_ship): #refcounted
	#	own_ship.queue_free()
	own_ship = null
	#if is_instance_valid(other_ship):
	#	other_ship.queue_free()
	other_ship = null
	if is_instance_valid(phase_manager):
		phase_manager.queue_free()
	phase_manager = null
	phase_manager = PhaseManager.new()
	add_child(phase_manager)
	phase_manager.name = "PhaseManager"
	if is_instance_valid(turn_manager):
		turn_manager.queue_free()
	turn_manager = null
	turn_manager = TurnManager.new()
	add_child(turn_manager)
	turn_manager.name = "TurnManager"


func _on_request_match_state(state : MatchState, context : Dictionary = {}) -> void :
	if current_match_state == state:
		if OS.is_debug_build():
			printerr("Match state already set to " + _state_string(state) + ".")
		return
	if OS.is_debug_build():
		print("Match state changed from " + _state_string(current_match_state) + " to " + _state_string(state) + ".")
	match state:
		MatchState.NONE:
			reset_match_state()
		MatchState.PREP:
			own_crew.clear()
			if context.get("profile_data", null) is Dictionary:
				var profile_data : Dictionary = context["profile_data"]
				var _own_crew : Array = profile_data.get("crew", [])
				for _crew : Variant in _own_crew:
					if _crew is CrewData:
						var crew : CrewData = _crew
						own_crew.append(crew)
			own_ship = ShipData.from_blueprint(GameData.BLUE_SHIP_STRUCTURE, GameData.BLUE_SHIP_CELLS)
			other_crew.clear()
			other_crew = ProfileModule.fill_missing_crew(other_crew)
			other_ship = ShipData.from_blueprint(GameData.GREEN_SHIP_STRUCTURE, GameData.GREEN_SHIP_CELLS)

		MatchState.SYSTEM_PHASE:
			phase_manager._on_request_system_state(PhaseManager.SystemState.GENERATOR) # start phase / turn manager / generate opponent crew / ship
		MatchState.BOARDING_PHASE:
			phase_manager._on_request_system_state(PhaseManager.SystemState.BOARDING) # sort turns by initiative / render other ship/crew
		MatchState.SUMMARY:
			phase_manager._on_request_system_state(PhaseManager.SystemState.NONE) # stop phase / turn manager
			

	current_match_state = state

func _on_request_system_state(state : PhaseManager.SystemState) -> void:
	phase_manager._on_request_system_state(state)
