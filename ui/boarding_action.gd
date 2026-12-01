extends MarginContainer
class_name BoardingAction

const REFRESH_INTERVAL : float = 0.1

@onready var action_container: HBoxContainer = $PanelContainer/VBoxContainer/ActionContainer
#@onready var accept_button: Button = $PanelContainer/VBoxContainer/AcceptButton
@onready var unbuckle: Button = $PanelContainer/VBoxContainer/ActionContainer/Unbuckle
@onready var objective: Button = $PanelContainer/VBoxContainer/ActionContainer/Objective
@onready var move: Button = $PanelContainer/VBoxContainer/ActionContainer/Move
@onready var attack: Button = $PanelContainer/VBoxContainer/ActionContainer/Attack
@onready var overwatch: Button = $PanelContainer/VBoxContainer/ActionContainer/Overwatch
@onready var hunker_down: Button = $PanelContainer/VBoxContainer/ActionContainer/HunkerDown
@onready var reload: Button = $PanelContainer/VBoxContainer/ActionContainer/Reload
@onready var repair: Button = $PanelContainer/VBoxContainer/ActionContainer/Repair
@onready var helm: Button = $PanelContainer/VBoxContainer/ActionContainer/Helm
@onready var buckle: Button = $PanelContainer/VBoxContainer/ActionContainer/Buckle
@onready var skip: Button = $PanelContainer/VBoxContainer/ActionContainer/Skip

var hover_refresh : float = 0.0

func _ready() -> void:
	var err : Error = Error.OK
	#err = accept_button.pressed.connect(_on_accept_button_pressed) as Error
	#if not err == Error.OK and OS.is_debug_build():
	#	printerr("Boarding Action failed to connect accept button signal")
	err = unbuckle.pressed.connect(_on_unbuckle_pressed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("Boarding Action failed to connect unbuckle button signal")
	err = objective.pressed.connect(_on_objective_pressed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("Boarding Action failed to connect objective button signal")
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
		
func _physics_process(delta : float) -> void:
	hover_refresh += delta
	if hover_refresh > REFRESH_INTERVAL:
		hover_refresh = 0.0
		for child : Variant in action_container.get_children():
			if child is Button:
				var button : Button = child
				var show_ap_label : bool = false
				if button.is_hovered():
					show_ap_label = true
				for sub_child : Variant in button.get_children():
					if sub_child is Label:
						var label : Label = sub_child
						if label.text.begins_with("AP"):
							label.visible = show_ap_label
						

func _on_unbuckle_pressed() -> void:
	_on_accept_button_pressed()

func _on_objective_pressed() -> void:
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


func initialize(context : Dictionary = {}) -> void:
	if not context.get("crew_data", null) is CrewData:
		if OS.is_debug_build():
			printerr("Boarding Action: CrewData expected, received: ", context)
		return
	var crew_data : CrewData = context["crew_data"]
	if not context.get("primed_action") is CrewData.ActionType:
		if OS.is_debug_build():
			printerr("Boarding Action: CrewData.ActionType expected, received: ", context)
		return
	var primed_action : CrewData.ActionType = context["primed_action"]