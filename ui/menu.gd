extends Control
class_name Menu


@onready var resume_button: Button = $NavigationMargin/PanelContainer/VBoxContainer/ResumeButton
@onready var play_button: Button = $NavigationMargin/PanelContainer/VBoxContainer/PlayButton
@onready var load_button: Button = $NavigationMargin/PanelContainer/VBoxContainer/LoadButton
@onready var options_button: Button = $NavigationMargin/PanelContainer/VBoxContainer/OptionsButton
@onready var credits_button: Button = $NavigationMargin/PanelContainer/VBoxContainer/CreditsButton
@onready var quit_button: Button = $NavigationMargin/PanelContainer/VBoxContainer/QuitButton
@onready var fullscreen_button: Button = $FullscreenButton

func _ready() -> void:
	#var err : Error = Error.OK
#
	#err = resume_button.pressed.connect(_on_resume_button_pressed) as Error
	#if not err == Error.OK and OS.is_debug_build():
	#	printerr("Menu failed to connect resume button.")
	#err = play_button.pressed.connect(_on_play_button_pressed) as Error
	#if not err == Error.OK and OS.is_debug_build():
	#	printerr("Menu failed to connect play button.")
	#err = load_button.pressed.connect(_on_load_button_pressed) as Error
	#if not err == Error.OK and OS.is_debug_build():
	#	printerr("Menu failed to connect load button.")
	#err = options_button.pressed.connect(_on_options_button_pressed) as Error
	#if not err == Error.OK and OS.is_debug_build():
	#	printerr("Menu failed to connect options button.")
	#err = credits_button.pressed.connect(_on_credits_button_pressed) as Error
	#if not err == Error.OK and OS.is_debug_build():
	#	printerr("Menu failed to connect credits button.")
	#err = quit_button.pressed.connect(_on_quit_button_pressed) as Error
	#if not err == Error.OK and OS.is_debug_build():
	#	printerr("Menu failed to connect quit button.")
	#err = fullscreen_button.pressed.connect(_on_fullscreen_button_pressed) as Error
	#if not err == Error.OK and OS.is_debug_build():
	#	printerr("Menu failed to connect fullscreen button.")

	var menu_buttons : Array[Button] = [
		resume_button,
		play_button,
		load_button,
		options_button,
		credits_button,
		quit_button,
		fullscreen_button,
	]
	if DisplayServer.is_touchscreen_available():
		for btn : Button in menu_buttons:
			if is_instance_valid(btn):
				btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
				#btn.focus_mode = Control.FOCUS_NONE

	resume_button.pressed.connect(_on_resume_button_pressed)
	play_button.pressed.connect(_on_play_button_pressed)
	load_button.pressed.connect(_on_load_button_pressed)
	options_button.pressed.connect(_on_options_button_pressed)
	credits_button.pressed.connect(_on_credits_button_pressed)
	quit_button.pressed.connect(_on_quit_button_pressed)
	fullscreen_button.pressed.connect(_on_fullscreen_button_pressed)

func game_state_changed(game_state : GameManager.GameState) -> void:
	resume_button.visible = false
	play_button.visible = false
	load_button.visible = false
	#options_button.visible = false
	#credits_button.visible = false
	quit_button.visible = false
	match game_state:
		GameManager.GameState.READY:
			play_button.visible = true
			load_button.visible = true
		GameManager.GameState.IN_GAME:
			resume_button.visible = true
			quit_button.visible = true

func _on_resume_button_pressed() -> void:
	SignalBus.request_resume.emit()
	SignalBus.request_sfx.emit(GameManager.SFXType.HUM)

func _on_play_button_pressed() -> void:
	SignalBus.request_game_state.emit(GameManager.GameState.IN_GAME)
	SignalBus.request_sfx.emit(GameManager.SFXType.HUM)

func  _on_load_button_pressed() -> void:
	SignalBus.request_profile_select.emit()
	SignalBus.request_sfx.emit(GameManager.SFXType.HUM)

func  _on_options_button_pressed() -> void:
	SignalBus.request_overlay.emit(UIManager.OverlayType.OPTIONS, {})
	SignalBus.request_sfx.emit(GameManager.SFXType.HUM)

func  _on_credits_button_pressed() -> void:
	SignalBus.request_overlay.emit(UIManager.OverlayType.CREDITS, {})
	SignalBus.request_sfx.emit(GameManager.SFXType.HUM)

func  _on_quit_button_pressed() -> void:
	SignalBus.request_game_state.emit(GameManager.GameState.READY)
	SignalBus.request_sfx.emit(GameManager.SFXType.HUM)


func _on_fullscreen_button_pressed() -> void:
	set_physics_process(false)
	if DisplayServer.window_get_mode(0) == DisplayServer.WindowMode.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		fullscreen_button.text = "Fullscreen"
		
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		fullscreen_button.text = "Minimize"
		
	await get_tree().create_timer(0.5).timeout
	set_physics_process(true)

var fullscreen_timer : float = 0.0

func _physics_process(delta: float) -> void:
	fullscreen_timer += delta
	if  fullscreen_timer > 0.5:
		fullscreen_timer = 0.0
		if DisplayServer.window_get_mode(0) == DisplayServer.WindowMode.WINDOW_MODE_FULLSCREEN:
			fullscreen_button.text = "Minimize"
		else:
			fullscreen_button.text = "Fullscreen"


func get_initial_focus() -> Control:
	if is_instance_valid(resume_button) and resume_button.visible:
		return resume_button
	if is_instance_valid(play_button) and play_button.visible:
		return play_button
	return options_button