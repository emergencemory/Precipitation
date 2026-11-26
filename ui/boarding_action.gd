extends MarginContainer
class_name BoardingAction

#@onready var accept_button: Button = $PanelContainer/VBoxContainer/AcceptButton
@onready var unbuckle: Button = $PanelContainer/VBoxContainer/ActionContainer/Unbuckle
@onready var move: Button = $PanelContainer/VBoxContainer/ActionContainer/Move
@onready var attack: Button = $PanelContainer/VBoxContainer/ActionContainer/Attack
@onready var overwatch: Button = $PanelContainer/VBoxContainer/ActionContainer/Overwatch
@onready var hunker_down: Button = $PanelContainer/VBoxContainer/ActionContainer/HunkerDown
@onready var reload: Button = $PanelContainer/VBoxContainer/ActionContainer/Reload
@onready var repair: Button = $PanelContainer/VBoxContainer/ActionContainer/Repair
@onready var helm: Button = $PanelContainer/VBoxContainer/ActionContainer/Helm
@onready var buckle: Button = $PanelContainer/VBoxContainer/ActionContainer/Buckle
@onready var skip: Button = $PanelContainer/VBoxContainer/ActionContainer/Skip


func _ready() -> void:
	var err : Error = Error.OK
	#err = accept_button.pressed.connect(_on_accept_button_pressed) as Error
	#if not err == Error.OK and OS.is_debug_build():
	#	printerr("Boarding Action failed to connect accept button signal")
	err = unbuckle.pressed.connect(_on_unbuckle_pressed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("Boarding Action failed to connect unbuckle button signal")
	err = move.pressed.connect(_on_move_pressed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("Boarding Action failed to connect move button signal")
	err = attack.pressed.connect(_on_attack_pressed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("Boarding Action failed to connect attack button signal")
	err = overwatch.pressed.connect(_on_overwatch_pressed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("Boarding Action failed to connect overwatch button signal")
	err = hunker_down.pressed.connect(_on_hunker_down_pressed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("Boarding Action failed to connect hunker down button signal")
	err = reload.pressed.connect(_on_reload_pressed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("Boarding Action failed to connect reload button signal")
	err = repair.pressed.connect(_on_repair_pressed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("Boarding Action failed to connect repair button signal")
	err = helm.pressed.connect(_on_helm_pressed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("Boarding Action failed to connect helm button signal")
	err = buckle.pressed.connect(_on_buckle_pressed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("Boarding Action failed to connect buckle button signal")
	err = skip.pressed.connect(_on_skip_pressed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("Boarding Action failed to connect skip button signal")

func _on_unbuckle_pressed() -> void:
	_on_accept_button_pressed()

func _on_move_pressed() -> void:
	_on_accept_button_pressed()

func _on_attack_pressed() -> void:
	_on_accept_button_pressed()

func _on_overwatch_pressed() -> void:
	_on_accept_button_pressed()

func _on_hunker_down_pressed() -> void:
	_on_accept_button_pressed()

func _on_reload_pressed() -> void:
	_on_accept_button_pressed()

func _on_repair_pressed() -> void:
	_on_accept_button_pressed()

func _on_helm_pressed() -> void:
	_on_accept_button_pressed()

func _on_buckle_pressed() -> void:
	_on_accept_button_pressed()

func _on_skip_pressed() -> void:
	_on_accept_button_pressed()


func _on_accept_button_pressed() -> void:
	#HACK
	SignalBus.match_over.emit()
	SignalBus.request_sfx.emit(GameManager.SFXType.CLICK_TAP_1)


#TODO fill in crew status/action points and equipment and action buttons
func initialize(current_profile : Dictionary) -> void:
	if OS.is_debug_build():
		print("Boarding Action init with ship: ", current_profile.get("ship_name", "Invalid"))