extends MarginContainer
class_name Prep



@onready var accept_button: Button = $DialogueBox/PanelContainer/VBoxContainer/AcceptButton
@onready var prep_crew: CrewContainer = $MarginContainer/PrepCrew
@onready var prep_stash: PrepStash = $MarginContainer/PrepStash
@onready var prep_station: PrepStation = $PrepStation
func _ready() -> void:
	var err : Error = Error.OK
	err = accept_button.pressed.connect(_on_accept_button_pressed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("Prep failed to connect accept button signal")
	err = SignalBus.toggle_proceed_button_disable.connect(_on_toggle_proceed_button_disable) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("Prep failed to connect toggle proceed button disable signal")

func _on_accept_button_pressed() -> void:
	SignalBus.request_accept_prep.emit()
	SignalBus.request_sfx.emit(GameManager.SFXType.CLICK_TAP_1)


func initialize(context : Dictionary) -> void:
	var current_profile : Dictionary = context.get("profile_data", {})
	#if OS.is_debug_build():
	#	print("Prep init with ship: ", current_profile.get("ship_name", "Invalid"))
	if is_instance_valid(prep_crew):
		prep_crew.initialize(current_profile, MatchManager.MatchState.PREP)
	elif OS.is_debug_build():
		printerr("Prep overlay initialized without a crew container")
	if is_instance_valid(prep_stash):
		prep_stash.initialize(context)
	elif OS.is_debug_build():
		printerr("Prep overlay initialized without a stash container")
	if is_instance_valid(prep_station):
		prep_station.initialize(context)
	elif OS.is_debug_build():
		printerr("Prep overlay initialized without a station container")

func _on_toggle_proceed_button_disable(disable : bool) -> void:
	accept_button.disabled = disable