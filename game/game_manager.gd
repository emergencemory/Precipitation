extends Node
class_name GameManager


enum GameState {
	READY,
	IN_GAME,
}

var current_game_state : GameState = GameState.READY

var game_manager : GameManager = null
var input_manager : InputManager = null
var ui_manager : UIManager = null


func _ready() -> void:
	MessageBus.request_resign_game.connect(_on_request_resign_game)
	MessageBus.create_profile_request.connect(_on_create_profile_request)
	MessageBus.pressed_play.connect(_on_pressed_play)
	#initialize game state
	input_manager = InputManager.new()
	add_child(input_manager)
	input_manager.name = "InputManager"

	reset_game_state()



func reset_game_state() -> void:
	if OS.is_debug_build():
		print("Resetting game state.")
	if is_instance_valid(ui_manager):
		ui_manager.queue_free()
		ui_manager = null
	ui_manager = UI_MANAGER_SCENE.instantiate()
	add_child(ui_manager)
	ui_manager.name = "UIManager"
	if is_instance_valid(game_manager):
		game_manager.queue_free()
		game_manager = null
	game_manager = GameManager.new()
	add_child(game_manager)
	game_manager.name = "GameManager"

	ui_manager._initialize(game_manager)
	game_manager._initialize(ui_manager)

func _on_player_defeated(data : Dictionary) -> void:
	if data["user_id"] == game_manager.player_manager.get_local_player_id():
		_on_request_game_state(GameState.NO_PROFILE)
	elif OS.is_debug_build():
		print("Player defeated notification received for user_id: %s" % data["user_id"])

func _on_request_game_state(state: GameState) -> void:
	if current_game_state == state:
		if OS.is_debug_build():
			print("Game state already ", str(state))
		return
	match state:
		GameState.LOGGED_OUT:
			if OS.is_debug_build():
				print("Game state: LOGGED_OUT")
			reset_game_state()
		GameState.NO_PROFILE:
			if OS.is_debug_build():
				print("Game state: NO_PROFILE")
			#if not is_instance_valid(ui_manager) or not is_instance_valid(game_manager):
			reset_game_state()
			ui_manager._on_request_ui_state(UIManager.UIState.PROFILE_CREATE)
		GameState.IN_GAME:
			if OS.is_debug_build():
				print("Game state: IN_GAME")
			if not is_instance_valid(ui_manager) or not is_instance_valid(game_manager):
				reset_game_state()
				ui_manager._on_request_ui_state(UIManager.UIState.HUD)
	current_game_state = state
	MessageBus.game_state_changed.emit(current_game_state)

func _on_create_profile_request( specialty1: GameData.MagicType, specialty2: GameData.MagicType, tutorial_active: bool, username: String) -> void:
	MessageBus.emit_signal("tutorial_create_profile")
	MessageBus.data_to_server.emit(Client.OPCODE.CREATE_PROFILE_REQUEST, {"primary_type": specialty1, "secondary_type": specialty2, "tutorial": tutorial_active, "username": username})
	MessageBus.add_to_log.emit(("Profile creation request sent with specialties: %s, %s, tutorial: %s" % [specialty1, specialty2, str(tutorial_active)]))


func _on_request_resign_game() -> void:
	MessageBus.emit_signal("play_ui_sfx", UIManager.UI_SFX.SCRIBBLE)
	MessageBus.emit_signal("data_to_server", Client.OPCODE.RESIGN_PROFILE_REQUEST, {"user_id" : game_manager.player_manager.get_local_player_id()})
	MessageBus.add_to_log.emit("Resign profile request sent.")

func _on_pressed_play() -> void:
	match current_game_state:
		GameState.LOGGED_OUT:
			MessageBus.request_menu_state.emit(Menu.MenuState.PLAY_SUBMENU)
		GameState.NO_PROFILE:
			ui_manager._on_request_ui_state(UIManager.UIState.PROFILE_CREATE)
		GameState.IN_GAME:
			ui_manager._on_request_ui_state(UIManager.UIState.HUD)

func _on_battle_resolved(data : Dictionary) -> void:
	if OS.is_debug_build():
		print("BATTLE RESOLUTION: " + str(data))
	var combat_report : CombatReport = CombatReport.deserialize(data)
	var local_player_id : String = game_manager.player_manager.get_local_player_id()
	var player_side : GameData.SideType = GameData.SideType.NOONE
	if combat_report.attacker_id == local_player_id:
		player_side = GameData.SideType.ATTACKER
	if combat_report.defender_id == local_player_id:
		player_side = GameData.SideType.DEFENDER
	MessageBus.battle_notification.emit(combat_report, player_side)
