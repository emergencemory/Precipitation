extends CanvasLayer
class_name UIManager

enum UIState {
	MENU,
	SYSTEM_PHASE_HUD,
	BOARDING_PHASE_HUD,
}

const MAIN_MENU_SCENE : PackedScene = preload("res://ui/menu.tscn")
const SYSTEM_HUD_SCENE : PackedScene = preload("res://ui/system_hud.tscn")
const BOARDING_HUD_SCENE : PackedScene = preload("res://ui/boarding_hud.tscn")

var fallback_ui_state : UIState = UIState.MENU
var current_ui_state : UIState = UIState.MENU

var main_menu_instance : Menu = null
var system_hud_instance : SystemHUD = null
var boarding_hud_instance : BoardingHud = null

var message_log : String = ""

func _ready() -> void:
	SignalBus.add_to_log.connect(_on_add_to_log)

	main_menu_instance = MAIN_MENU_SCENE.instantiate()
	add_child(main_menu_instance)
	main_menu_instance.name = "MainMenu"

	system_hud_instance = SYSTEM_HUD_SCENE.instantiate()
	add_child(system_hud_instance)
	system_hud_instance.name = "SystemHUD"
	system_hud_instance.visible = false

	boarding_hud_instance = BOARDING_HUD_SCENE.instantiate()
	add_child(boarding_hud_instance)
	boarding_hud_instance.name = "BoardingHUD"
	boarding_hud_instance.visible = false

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("back"):
		_on_request_ui_state(fallback_ui_state)
		#TODO
		#match current_ui_state:
		#	UIState.MENU:
		#		if is_instance_valid(main_menu_instance) and main_menu_instance.visible:
		#			match main_menu_instance.current_menu_state:
		#				Menu.MenuState.MAIN:
		#					_on_request_ui_state(fallback_ui_state)
		#				_:
		#					main_menu_instance._on_request_menu_state(Menu.MenuState.MAIN)
		#					if OS.is_debug_build():
		#						print("show main menu")
		#		else:
		#			_on_request_ui_state(UIState.MENU)
		#	UIState.HUD, UIState.PROFILE_CREATE:
		#		_on_request_ui_state(UIState.MENU)

func _on_request_ui_state(state: UIState) -> void:
	if state == current_ui_state:
		if OS.is_debug_build():
			printerr("UI state is already set to " + str(state))
		return
	main_menu_instance.visible = false
	system_hud_instance.visible = false
	boarding_hud_instance.visible = false
	match state:
		UIState.MENU:
			main_menu_instance.visible = true
		UIState.SYSTEM_PHASE_HUD:
			system_hud_instance.visible = true
		UIState.BOARDING_PHASE_HUD:
			boarding_hud_instance.visible = true
	fallback_ui_state = current_ui_state
	current_ui_state = state


func game_state_changed(game_state : GameManager.GameState) -> void:
	match game_state:
		GameManager.GameState.READY:
			pass
		GameManager.GameState.IN_GAME:
			pass

func _on_add_to_log(message: String) -> void:
	message_log +=  message + "\n"
	if OS.is_debug_build():
		print(message)