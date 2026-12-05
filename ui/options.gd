extends MarginContainer
class_name Options


@onready var music_slider: HSlider = $PanelContainer/OptionsContainer/TabContainer/Audio/MusicSlider
@onready var music_mute_check_box: CheckBox = $PanelContainer/OptionsContainer/TabContainer/Audio/MusicMuteCheckBox
@onready var sfxslider: HSlider = $PanelContainer/OptionsContainer/TabContainer/Audio/SFXSlider
@onready var sfxmute_check_box: CheckBox = $PanelContainer/OptionsContainer/TabContainer/Audio/SFXMuteCheckBox
@onready var close_button: Button = $PanelContainer/OptionsContainer/TabContainer/Audio/CloseButton
@onready var sample_audio_stream_player: AudioStreamPlayer = $SampleAudioStreamPlayer


func _ready() -> void:
	var err : Error = Error.OK

	err = close_button.pressed.connect(_on_close_button_pressed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("Options failed to connect close button.")
	
	err = music_slider.value_changed.connect(_on_music_slider_changed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("Options failed to connect music slider.")
	music_slider.set_value_no_signal(Globals.music_volume)
	if is_equal_approx(music_slider.value, music_slider.min_value) or music_slider.value <= music_slider.min_value:
		music_mute_check_box.set_pressed_no_signal(true)
	err = sfxslider.value_changed.connect(_on_sfxslider_changed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("Options failed to connect sfx slider.")
	sfxslider.set_value_no_signal(Globals.sfx_volume)
	if is_equal_approx(sfxslider.value, sfxslider.min_value) or sfxslider.value <= sfxslider.min_value:
		sfxmute_check_box.set_pressed_no_signal(true)
	err = music_mute_check_box.toggled.connect(_on_music_mute_check_box_toggled) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("Options failed to connect music mute.")
	err = sfxmute_check_box.toggled.connect(_on_sfxmute_check_box_toggled) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("Options failed to connect sfx mute.")
	
func _on_music_slider_changed(value : float) -> void:
	if is_equal_approx(value, music_slider.min_value) or value <= music_slider.min_value:
		music_mute_check_box.set_pressed_no_signal(true)
		Globals.set_music_volume(-100.0)
	else:
		Globals.set_music_volume(value)
		music_mute_check_box.set_pressed_no_signal(false)
		sample_audio_stream_player.bus = "Music"
		sample_audio_stream_player.play()


func _on_sfxslider_changed(value : float) -> void:
	if is_equal_approx(value, sfxslider.min_value) or value <= sfxslider.min_value:
		sfxmute_check_box.set_pressed_no_signal(true)
		Globals.set_sfx_volume(-100.0)
	else:
		Globals.set_sfx_volume(value)
		sfxmute_check_box.set_pressed_no_signal(false)
		sample_audio_stream_player.bus = "SFX"
		sample_audio_stream_player.play()

func _on_music_mute_check_box_toggled(toggled : bool) -> void:
	if toggled:
		Globals.stored_music_level = music_slider.value
		music_slider.value = -100.0
	else:
		music_slider.set_value_no_signal(Globals.stored_music_level)
		Globals.set_music_volume(Globals.stored_music_level)
	SignalBus.request_sfx.emit(GameManager.SFXType.HUM)


func _on_sfxmute_check_box_toggled(toggled : bool) -> void:
	if toggled:
		Globals.stored_sfx_level = sfxslider.value
		sfxslider.value = -100.0
	else:
		sfxslider.set_value_no_signal(Globals.stored_sfx_level)
		Globals.set_sfx_volume(Globals.stored_sfx_level)
	SignalBus.request_sfx.emit(GameManager.SFXType.HUM)


func _on_close_button_pressed() -> void:
	SignalBus.request_overlay.emit(UIManager.OverlayType.NONE, {})
	SignalBus.request_sfx.emit(GameManager.SFXType.HUM)