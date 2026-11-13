extends Control
class_name Menu


@onready var resume_button: Button = $NavigationMargin/PanelContainer/VBoxContainer/ResumeButton
@onready var play_button: Button = $NavigationMargin/PanelContainer/VBoxContainer/PlayButton
@onready var load_button: Button = $NavigationMargin/PanelContainer/VBoxContainer/LoadButton
@onready var options_button: Button = $NavigationMargin/PanelContainer/VBoxContainer/OptionsButton
@onready var credits_button: Button = $NavigationMargin/PanelContainer/VBoxContainer/CreditsButton
@onready var quit_button: Button = $NavigationMargin/PanelContainer/VBoxContainer/QuitButton


func _ready() -> void:
	var err : Error = Error.OK

	err = resume_button.pressed.connect(_on_resume_button_pressed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("Menu failed to connect resume button.")
	err = play_button.pressed.connect(_on_play_button_pressed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("Menu failed to connect play button.")
	err = load_button.pressed.connect(_on_load_button_pressed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("Menu failed to connect load button.")
	err = options_button.pressed.connect(_on_options_button_pressed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("Menu failed to connect options button.")
	err = credits_button.pressed.connect(_on_credits_button_pressed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("Menu failed to connect credits button.")
	err = quit_button.pressed.connect(_on_quit_button_pressed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("Menu failed to connect quit button.")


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


	