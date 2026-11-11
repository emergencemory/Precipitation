extends Node
class_name GameManager


enum GameState {
	READY,
	IN_GAME,
}

var current_game_state : GameState = GameState.READY
var match_manager : MatchManager = null
var input_manager : InputManager = null
var ui_manager : UIManager = null
var current_profile : Dictionary = {}

func _ready() -> void:
	#initialize game data
	GameData.initialize_enum_to_string_array()
	#initialize game state
	input_manager = InputManager.new()
	add_child(input_manager)
	input_manager.name = "InputManager"
	input_manager.request_game_state.connect(_on_request_game_state)
	current_profile = ProfileModule.initialize()
	#if OS.is_debug_build():
	#	ProfileModule.delete_profile(current_profile.get("profile_id", ""))
	SignalBus.request_game_state.connect(_on_request_game_state)
	reset_game_state()


func reset_game_state() -> void:
	if OS.is_debug_build():
		print("Resetting game state.")
	if is_instance_valid(ui_manager):
		ui_manager.queue_free()
		ui_manager = null
	ui_manager = UIManager.new()
	add_child(ui_manager)
	ui_manager.name = "UIManager"
	if is_instance_valid(match_manager):
		match_manager.queue_free()
		match_manager = null
	match_manager = MatchManager.new()
	add_child(match_manager)
	match_manager.name = "MatchManager"
	
	#ui_manager.initialize(input_manager)

func _on_request_game_state(state: GameState) -> void:
	if current_game_state == state:
		if OS.is_debug_build():
			print("Game state already ", str(state))
		return
	match state:
		GameState.READY:
			if OS.is_debug_build():
				print("Game state: READY")
			reset_game_state()
			ui_manager._on_request_ui_state(UIManager.UIState.MENU)
		GameState.IN_GAME:
			if OS.is_debug_build():
				print("Game state: IN_GAME")
			if not is_instance_valid(ui_manager) or not is_instance_valid(match_manager):
				reset_game_state()
			ui_manager._on_request_ui_state(UIManager.UIState.SYSTEM_PHASE_HUD)
	current_game_state = state
	ui_manager.game_state_changed(state)
	
