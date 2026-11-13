extends Node2D
class_name MatchManager

enum MatchState {
	NONE,
	PREP,
	SYSTEM_PHASE,
	BOARDING_PHASE,
	SUMMARY,
}

var phase_manager : PhaseManager = null
var turn_manager : TurnManager = null

var own_crew : Array[CrewData] = []
var other_crew : Array[CrewData] = []
var own_ship : Ship = null
var other_ship : Ship = null

func _ready() -> void:
	phase_manager = PhaseManager.new()
	add_child(phase_manager)
	phase_manager.name = "PhaseManager"
	turn_manager = TurnManager.new()
	add_child(turn_manager)
	turn_manager.name = "TurnManager"


func change_match_state(state : MatchState, context : Dictionary = {}) -> void :
	match state:
		MatchState.NONE:
			pass
		MatchState.PREP:
			if context.get("profile_data", null) is Dictionary:
				var profile_data : Dictionary = context["profile_data"]
				var _own_crew : Array = profile_data.get("crew", [])
				for _crew : Variant in _own_crew:
					if _crew is CrewData:
						var crew : CrewData = _crew
						own_crew.append(crew)

		MatchState.SYSTEM_PHASE:
			pass
		MatchState.BOARDING_PHASE:
			pass
		MatchState.SUMMARY:
			pass
