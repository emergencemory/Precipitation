extends Node2D
class_name MatchManager

enum MatchState {
	NONE,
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


#func _initialize(ui_manager_ref : UIManager, input_manager_ref : InputManager) -> void:
#	phase_manager._initialize(turn_manager, ui_manager_ref, input_manager_ref)
#	turn_manager._initialize(phase_manager, ui_manager_ref, input_manager_ref)
