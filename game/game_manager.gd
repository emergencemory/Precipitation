extends Node
class_name GameManager


enum GameState {
	READY,
	IN_GAME,
}
enum SFXType {
	NONE,
	WURBLE,
	SYMBOL_CRASH_1,
	SYMBOL_CRASH_2,
	CLICK_TAP_1,
	CLICK_TAP_2,
	CLICK_TAP_3,
	HUM,
	INVALID
}

const SFX_STREAM_NAMES : Dictionary[SFXType, AudioStream] = {
	SFXType.NONE : null,
	SFXType.WURBLE : preload("res://audio/sfx/Sci-Fi Digi Wurb.wav"),
	SFXType.SYMBOL_CRASH_1 : preload("res://audio/sfx/Sci-Fi Down Click 1.wav"),
	SFXType.SYMBOL_CRASH_2 :preload("res://audio/sfx/Sci-Fi Down Click 2.wav"),
	SFXType.CLICK_TAP_1 : preload("res://audio/sfx/Sci-Fi Up Click 1.wav"),
	SFXType.CLICK_TAP_2 : preload("res://audio/sfx/Sci-Fi Up Click 2.wav"),
	SFXType.CLICK_TAP_3 : preload("res://audio/sfx/Sci-Fi Up Click 3.wav"),
	SFXType.HUM : preload("res://audio/sfx/short bass riser.wav"),
	SFXType.INVALID: preload("res://audio/sfx/UI_Negative.wav"),
}

@onready var sfx_audio_stream_player : AudioStreamPlayer = $SFXAudioStreamPlayer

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
	var err : Error = Error.OK
	err = SignalBus.request_game_state.connect(_on_request_game_state) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("GameManager failed to connect request game state from signal bus.")
	err = SignalBus.request_sfx.connect(_on_request_sfx) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("GameManager failed to connect request sfx from signal bus.")
	err = SignalBus.request_profile_select.connect(_on_request_profile_select) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("GameManager failed to connect request load from signal bus.")
	err = SignalBus.request_load_profile.connect(_on_request_load_profile) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("GameManager failed to connect request profile select from signal bus.")

	current_profile = ProfileModule.initialize()

	#if OS.is_debug_build():
	#	ProfileModule.delete_profile(current_profile.get("profile_id", ""))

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
			ProfileModule.save_profile(current_profile)
			match_manager.change_match_state(MatchManager.MatchState.NONE, {})
		GameState.IN_GAME:
			if OS.is_debug_build():
				print("Game state: IN_GAME")
			if not is_instance_valid(ui_manager) or not is_instance_valid(match_manager):
				reset_game_state()
			ui_manager._on_request_ui_state(UIManager.UIState.SYSTEM_PHASE_HUD)
			match_manager.change_match_state(MatchManager.MatchState.PREP, {"profile_data" : current_profile})
	current_game_state = state
	ui_manager.game_state_changed(state, {"profile_data" : current_profile})
	
func _on_request_sfx(sfx_type: SFXType = SFXType.NONE) -> void:
	if sfx_type == SFXType.NONE:
		sfx_audio_stream_player.stop()
	else:
		sfx_audio_stream_player.stream = SFX_STREAM_NAMES[sfx_type]
		sfx_audio_stream_player.play()

func _on_request_profile_select() -> void:
	ui_manager._on_request_overlay(UIManager.OverlayType.PROFILE_SELECT, {"current_profile" : current_profile.get("profile_id", "None")})

func _on_request_load_profile(profile_id : String) -> void:
	current_profile = ProfileModule.load_profile(profile_id)
	if not current_profile and OS.is_debug_build():
		printerr("Failed to load profile: ", profile_id)
	reset_game_state()
	_on_request_game_state(GameState.IN_GAME)