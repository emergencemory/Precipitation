extends MarginContainer
class_name  Summary



@onready var accept_button: Button = $PanelContainer/VBoxContainer/AcceptButton
@onready var outcome_label: Label = $PanelContainer/VBoxContainer/OutcomeLabel
@onready var crew_list: VBoxContainer = $PanelContainer/VBoxContainer/CrewList
@onready var loot_label: Label = $PanelContainer/VBoxContainer/LootLabel


func _ready() -> void:
	var err : Error = Error.OK
	err = accept_button.pressed.connect(_on_accept_button_pressed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("Summary failed to connect accept button signal")

func initialize(context : Dictionary = {}) -> void:
	for child : Node in crew_list.get_children():
		child.queue_free()

	var outcome : String = context.get("outcome", "DRAW")
	outcome_label.text = outcome
	outcome_label.self_modulate = Color.GREEN if outcome == "VICTORY" else (Color.RED if outcome == "DEFEAT" else Color.YELLOW)

	var survivors : Array = context.get("survivors", [])
	for entry : Dictionary in survivors:
		var row := Label.new()
		var lvl_tag : String = "  [LEVEL UP!]" if entry.get("leveled_up", false) else ""
		row.text = "%s  |  Kills: %d  |  +%d XP%s" % [
			entry.get("name", "Crew"),
			entry.get("kills", 0),
			entry.get("xp_gained", 0),
			lvl_tag,
		]
		if entry.get("leveled_up", false):
			row.self_modulate = Color(1.0, 0.9, 0.35)
		crew_list.add_child(row)

	var fallen : Array = context.get("fallen", [])
	if not fallen.is_empty():
		var kia_lbl := Label.new()
		kia_lbl.text = "KIA: " + ", ".join(PackedStringArray(fallen))
		kia_lbl.self_modulate = Color(0.85, 0.35, 0.35)
		crew_list.add_child(kia_lbl)

	var loot : Array = context.get("loot_gained", [])
	if loot.is_empty():
		loot_label.text = "Loot Salvaged: None"
	else:
		var names : Array[String] = []
		for item : GameData.ItemType in loot:
			names.append(GameData.convert_enum_to_string(GameData.EnumType.ItemType, item))
		loot_label.text = "Loot Salvaged: " + ", ".join(PackedStringArray(names))

func _on_accept_button_pressed() -> void:

	SignalBus.request_game_state.emit(GameManager.GameState.READY) # saves profile and refils crew
	SignalBus.request_sfx.emit(GameManager.SFXType.WURBLE)