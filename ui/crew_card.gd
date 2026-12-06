extends MarginContainer
class_name CrewCard

const AP_AVAIL_TEXTURE : Texture2D = preload("res://ui/assets/tick_full_2.png")
const AP_SPENT_TEXTURE : Texture2D = preload("res://ui/assets/tick_empty_2.png")
const LEVEL_UP_PICKS_PER_LEVEL : int = 3


# Display
@onready var inventory: PanelContainer = $HBoxContainer/Inventory
@onready var stat_card: PanelContainer = $HBoxContainer/StatCard
@onready var level_up: PanelContainer = $HBoxContainer/LevelUp
@onready var ap_container: HBoxContainer = $HBoxContainer/OverviewContainer/VBoxContainer/PortraitContainer/Portrait/HBoxContainer
@onready var equip_button: MenuButton = $HBoxContainer/OverviewContainer/VBoxContainer/InventoryContainer/EquipButton
@onready var select_button: Button = $HBoxContainer/OverviewContainer/VBoxContainer/PortraitContainer/Portrait/SelectButton
# Persistent
@onready var name_label: Label = $HBoxContainer/OverviewContainer/VBoxContainer/PanelContainer/NameLabel
@onready var equipped_item: InventoryIcon = $HBoxContainer/OverviewContainer/VBoxContainer/InventoryContainer/InventoryIcon
@onready var portrait: TextureRect = $HBoxContainer/OverviewContainer/VBoxContainer/PortraitContainer/Portrait
# Stats
@onready var level: Label = $HBoxContainer/StatCard/VBoxContainer/Level/Value
@onready var xp: Label = $HBoxContainer/StatCard/VBoxContainer/Level/Value2 # current / xp to next lvl
@onready var max_health: Label = $HBoxContainer/StatCard/VBoxContainer/Health/Value
@onready var agility: Label = $HBoxContainer/StatCard/VBoxContainer/Agility/Value
@onready var marksmanship: Label = $HBoxContainer/StatCard/VBoxContainer/Marksmanship/Value
@onready var mechanical: Label = $HBoxContainer/StatCard/VBoxContainer/Mechanical/Value
@onready var generators: Label = $HBoxContainer/StatCard/VBoxContainer/Generators/Value
@onready var sensors: Label = $HBoxContainer/StatCard/VBoxContainer/Sensors/Value
@onready var helmsmanship: Label = $HBoxContainer/StatCard/VBoxContainer/Helmsmanship/Value
@onready var ship_weapons: Label = $HBoxContainer/StatCard/VBoxContainer/ShipWeapons/Value

# Game State
@onready var init_label: Label = $HBoxContainer/OverviewContainer/VBoxContainer/PortraitContainer/Portrait/InitLabel
@onready var health_bar: ProgressBar = $HBoxContainer/OverviewContainer/VBoxContainer/PortraitContainer/HealthBar
@onready var encumberance: ProgressBar = $HBoxContainer/Encumberance
@onready var ap_1: TextureRect = $HBoxContainer/OverviewContainer/VBoxContainer/PortraitContainer/Portrait/HBoxContainer/TextureRect
@onready var ap_2: TextureRect = $HBoxContainer/OverviewContainer/VBoxContainer/PortraitContainer/Portrait/HBoxContainer/TextureRect2
@onready var overlay: TextureRect = $HBoxContainer/OverviewContainer/VBoxContainer/PortraitContainer/Portrait/Overlay

# Level Up
@onready var points_avail: Label = $HBoxContainer/LevelUp/VBoxContainer/Level2/Value
@onready var level_max_health: Button = $HBoxContainer/LevelUp/VBoxContainer/Health/Button
@onready var add_max_health: Label = $HBoxContainer/LevelUp/VBoxContainer/Health/Value
@onready var level_agility: Button = $HBoxContainer/LevelUp/VBoxContainer/Agility/Button
@onready var add_agility: Label = $HBoxContainer/LevelUp/VBoxContainer/Agility/Value
@onready var level_marksmanship: Button = $HBoxContainer/LevelUp/VBoxContainer/Marksmanship/Button
@onready var add_marksmanship: Label = $HBoxContainer/LevelUp/VBoxContainer/Marksmanship/Value
@onready var add_mechanical: Label = $HBoxContainer/LevelUp/VBoxContainer/Mechanical/Value
@onready var level_mechanical: Button = $HBoxContainer/LevelUp/VBoxContainer/Mechanical/Button
@onready var add_generators: Label = $HBoxContainer/LevelUp/VBoxContainer/Generators/Value
@onready var level_generators: Button = $HBoxContainer/LevelUp/VBoxContainer/Generators/Button
@onready var add_sensors: Label = $HBoxContainer/LevelUp/VBoxContainer/Sensors/Value
@onready var level_sensors: Button = $HBoxContainer/LevelUp/VBoxContainer/Sensors/Button
@onready var add_helmsmanship: Label = $HBoxContainer/LevelUp/VBoxContainer/Helmsmanship/Value
@onready var level_helmsmanship: Button = $HBoxContainer/LevelUp/VBoxContainer/Helmsmanship/Button
@onready var add_ship_weapons: Label = $HBoxContainer/LevelUp/VBoxContainer/ShipWeapons/Value
@onready var level_ship_weapons: Button = $HBoxContainer/LevelUp/VBoxContainer/ShipWeapons/Button
@onready var reroll_button: Button = $HBoxContainer/StatCard/VBoxContainer/Title/RerollButton

var crew_data_ref : CrewData = null
var turn_manager_ref : TurnManager = null
var _current_match_state : MatchManager.MatchState = MatchManager.MatchState.NONE
var _level_up_rolls : Dictionary[GameData.StatType, int] = {}
var _selected_level_stats : Array[GameData.StatType] = []
var _crew_slot_index : int = -1

func _ready() -> void:
	var _err : Error = SignalBus.bind_turn_manager.connect(_on_bind_turn_manager) as Error
	if not _err == Error.OK and OS.is_debug_build():
		printerr("CrewCard failed to connect bind_turn_manager from signal bus.")
	_err = reroll_button.pressed.connect(_on_reroll_pressed) as Error
	reroll_button.tooltip_text = "Reroll base stats for a Level 1 recruit (%d credits)." % int(GameData.REROLL_CREW_COST)
	_bind_level_up_buttons()
	var overview_vbox : VBoxContainer = $HBoxContainer/OverviewContainer/VBoxContainer

	



func _get_level_up_controls() -> Dictionary[GameData.StatType, Dictionary]:
	return {
		GameData.StatType.HEALTH: {
			"button": level_max_health,
			"add_label": add_max_health,
			"stat_label": max_health,
		},
		GameData.StatType.AGILITY: {
			"button": level_agility,
			"add_label": add_agility,
			"stat_label": agility,
		},
		GameData.StatType.MARKSMANSHIP: {
			"button": level_marksmanship,
			"add_label": add_marksmanship,
			"stat_label": marksmanship,
		},
		GameData.StatType.MECHANICAL: {
			"button": level_mechanical,
			"add_label": add_mechanical,
			"stat_label": mechanical,
		},
		GameData.StatType.GENERATORS: {
			"button": level_generators,
			"add_label": add_generators,
			"stat_label": generators,
		},
		GameData.StatType.SENSORS: {
			"button": level_sensors,
			"add_label": add_sensors,
			"stat_label": sensors,
		},
		GameData.StatType.HELMESMANSHIP: {
			"button": level_helmsmanship,
			"add_label": add_helmsmanship,
			"stat_label": helmsmanship,
		},
		GameData.StatType.SHIP_WEAPONS: {
			"button": level_ship_weapons,
			"add_label": add_ship_weapons,
			"stat_label": ship_weapons,
		},
	}


func _bind_level_up_buttons() -> void:
	var controls : Dictionary[GameData.StatType, Dictionary] = _get_level_up_controls()
	for stat_type : GameData.StatType in controls.keys():
		var btn : Button = controls[stat_type]["button"]
		if is_instance_valid(btn):
			btn.toggle_mode = true
			if not btn.pressed.is_connected(_on_level_up_stat_pressed):
				btn.pressed.connect(_on_level_up_stat_pressed.bind(stat_type))


func initialize(crew_data : CrewData, match_state : MatchManager.MatchState = MatchManager.MatchState.NONE, slot_index : int = -1) -> void:
	_current_match_state = match_state
	_crew_slot_index = slot_index
	_unbind_crew_data_signals()

	if not SignalBus.inventory_changed.is_connected(set_inventory):
		SignalBus.inventory_changed.connect(set_inventory)
	if not equip_button.get_popup().id_pressed.is_connected(_request_equip):
		equip_button.get_popup().id_pressed.connect(_request_equip)
	if not SignalBus.select_crew.is_connected(_on_select_crew):
		SignalBus.select_crew.connect(_on_select_crew)
	if not SignalBus.prep_crew_position_changed.is_connected(_on_crew_position_changed):
		SignalBus.prep_crew_position_changed.connect(_on_crew_position_changed)

	if match_state != MatchManager.MatchState.BOARDING_PHASE:
		if not select_button.pressed.is_connected(_on_selected):
			select_button.pressed.connect(_on_selected)
	elif select_button.pressed.is_connected(_on_selected):
		select_button.pressed.disconnect(_on_selected)

	crew_data_ref = crew_data
	crew_data_ref.state_changed.connect(_update_overlay)
	crew_data_ref.ap_changed.connect(_on_ap_changed)
	crew_data_ref.ammo_changed.connect(_on_ammo_changed)
	crew_data_ref.damaged.connect(_on_damaged)
	crew_data_ref.died.connect(_on_died)

	equip_button.visible = false
	select_button.visible = true
	match match_state:
		MatchManager.MatchState.NONE, MatchManager.MatchState.PREP, MatchManager.MatchState.SUMMARY:
			ap_container.visible = false
			init_label.visible = false
			overlay.visible = false
			if match_state == MatchManager.MatchState.PREP:
				equip_button.visible = true
				overlay.visible = true
			_expand()
		MatchManager.MatchState.SYSTEM_PHASE, MatchManager.MatchState.BOARDING_PHASE:
			ap_container.visible = true
			init_label.visible = true
			overlay.visible = true
			if match_state == MatchManager.MatchState.BOARDING_PHASE:
				select_button.visible = false
			_collapse()

	_setup_level_up_panel()
	_refresh_reroll_button(0.0)
	_update_ap(crew_data.current_action_points)
	_update_overlay(crew_data.current_state)
	_update_stats(crew_data)

	name_label.text = crew_data.crew_name
	portrait.texture = load(GameData.PORTRAIT_ARRAY[crew_data.portrait_index])
	_refresh_initiative_badge()

func _unbind_crew_data_signals() -> void:
	if not is_instance_valid(crew_data_ref):
		return
	if crew_data_ref.state_changed.is_connected(_update_overlay):
		crew_data_ref.state_changed.disconnect(_update_overlay)
	if crew_data_ref.ap_changed.is_connected(_on_ap_changed):
		crew_data_ref.ap_changed.disconnect(_on_ap_changed)
	if crew_data_ref.ammo_changed.is_connected(_on_ammo_changed):
		crew_data_ref.ammo_changed.disconnect(_on_ammo_changed)
	if crew_data_ref.damaged.is_connected(_on_damaged):
		crew_data_ref.damaged.disconnect(_on_damaged)
	if crew_data_ref.died.is_connected(_on_died):
		crew_data_ref.died.disconnect(_on_died)


func _setup_level_up_panel() -> void:
	_selected_level_stats.clear()
	_level_up_rolls.clear()

	var allow_level_up : bool = (
		is_instance_valid(crew_data_ref)
		and _current_match_state in [MatchManager.MatchState.PREP, MatchManager.MatchState.NONE]
		and crew_data_ref.can_level_up()
	)

	if not allow_level_up:
		level_up.visible = false
		_update_stats(crew_data_ref)
		return

	level_up.visible = true
	_level_up_rolls = crew_data_ref.get_level_up_stat_rolls()
	points_avail.text = str(LEVEL_UP_PICKS_PER_LEVEL)

	var controls : Dictionary[GameData.StatType, Dictionary] = _get_level_up_controls()
	for stat_type : GameData.StatType in controls.keys():
		var btn : Button = controls[stat_type]["button"]
		var add_lbl : Label = controls[stat_type]["add_label"]
		var roll_bonus : int = _level_up_rolls.get(stat_type, 2)

		if is_instance_valid(add_lbl):
			add_lbl.text = "+%d" % roll_bonus
			add_lbl.modulate = Color.WHITE
		if is_instance_valid(btn):
			btn.disabled = false
			btn.set_pressed_no_signal(false)

	_update_stats(crew_data_ref)


func _on_level_up_stat_pressed(stat_type : GameData.StatType) -> void:
	if not is_instance_valid(crew_data_ref) or not crew_data_ref.can_level_up():
		_setup_level_up_panel()
		return

	if _selected_level_stats.has(stat_type):
		# Allow deselecting pick 1 or 2 before committing the 3rd point
		_selected_level_stats.erase(stat_type)
		SignalBus.request_sfx.emit(GameManager.SFXType.CLICK_TAP_2)
	else:
		if _selected_level_stats.size() >= LEVEL_UP_PICKS_PER_LEVEL:
			return
		_selected_level_stats.append(stat_type)
		SignalBus.request_sfx.emit(GameManager.SFXType.CLICK_TAP_1)

	var remaining : int = LEVEL_UP_PICKS_PER_LEVEL - _selected_level_stats.size()
	points_avail.text = str(remaining)

	# Commit immediately once all 3 picks are chosen
	if remaining <= 0:
		if crew_data_ref.apply_level_up(_selected_level_stats):
			SignalBus.request_sfx.emit(GameManager.SFXType.WURBLE)
			stat_card.modulate = Color(0.6, 1.35, 0.75, 1.0)
			var flash_tween : Tween = create_tween()
			flash_tween.tween_property(stat_card, "modulate", Color.WHITE, 0.35)
		_setup_level_up_panel()
		return

	# Refresh toggle states and preview selected stat gains on StatCard
	var controls : Dictionary[GameData.StatType, Dictionary] = _get_level_up_controls()
	for s_type : GameData.StatType in controls.keys():
		var btn : Button = controls[s_type]["button"]
		var add_lbl : Label = controls[s_type]["add_label"]
		var is_picked : bool = _selected_level_stats.has(s_type)
		var roll_bonus : int = _level_up_rolls.get(s_type, 2)

		if is_instance_valid(btn):
			btn.set_pressed_no_signal(is_picked)
		if is_instance_valid(add_lbl):
			add_lbl.text = "+%d *" % roll_bonus if is_picked else "+%d" % roll_bonus
			add_lbl.modulate = Color(0.45, 1.0, 0.55) if is_picked else Color.WHITE

	_update_stats(crew_data_ref)


func _on_bind_turn_manager(turn_manager : TurnManager) -> void:
	if is_instance_valid(turn_manager_ref) and turn_manager_ref.initiative_order_updated.is_connected(_refresh_initiative_badge):
		turn_manager_ref.initiative_order_updated.disconnect(_refresh_initiative_badge)
	turn_manager_ref = turn_manager
	if is_instance_valid(turn_manager_ref):
		turn_manager_ref.initiative_order_updated.connect(_refresh_initiative_badge)
	_refresh_initiative_badge()


#func _refresh_initiative_badge() -> void:
#	init_label.text = "Test"
#	if crew_data_ref == null:
#		return
#	if not is_instance_valid(turn_manager_ref):
#		if OS.is_debug_build():
#			printerr("Invalid turn_manager_ref")
#		return
#	if crew_data_ref.current_state == CrewData.CrewState.DEAD:
#		init_label.text = "DEAD"
#		init_label.modulate = Color(0.6, 0.2, 0.2)
#		return
#
#	var turn_num : int = turn_manager_ref.get_global_turn_number(crew_data_ref)
#	if turn_num <= 0:
#		init_label.text = "Select"
#		return
#
#	if turn_manager_ref.selected_crew == crew_data_ref:
#		init_label.text = "#%d (NOW)" % turn_num
#		init_label.modulate = Color(0.4, 1.0, 0.5)
#	elif turn_manager_ref.has_unit_acted_this_round(crew_data_ref):
#		init_label.text = "#%d (DONE)" % turn_num
#		init_label.modulate = Color(0.6, 0.6, 0.6)
#	else:
#		init_label.text = "#%d" % turn_num
#		init_label.modulate = Color.WHITE


func _collapse() -> void:
	inventory.visible = false
	encumberance.visible = false
	stat_card.visible = false
	level_up.visible = false


func _expand() -> void:
	stat_card.visible = true


func _clear_inventory() -> void:
	equipped_item.set_item()


func _update_ap(ap_remaining : int = 2) -> void:
	if ap_remaining <= 0:
		ap_1.texture = AP_SPENT_TEXTURE
		ap_2.texture = AP_SPENT_TEXTURE
	elif ap_remaining == 1:
		ap_1.texture = AP_SPENT_TEXTURE
		ap_2.texture = AP_AVAIL_TEXTURE
	else:
		ap_1.texture = AP_AVAIL_TEXTURE
		ap_2.texture = AP_AVAIL_TEXTURE


func _on_crew_position_changed() -> void:
	if not is_instance_valid(crew_data_ref):
		return
	_update_overlay(crew_data_ref.current_state)


func _on_ap_changed(_ap : int) -> void:
	if not is_instance_valid(crew_data_ref):
		return
	_update_overlay(crew_data_ref.current_state)


func _on_ammo_changed(_ammo : int = 0, _max : int = 0) -> void:
	if not is_instance_valid(crew_data_ref):
		return
	_update_overlay(crew_data_ref.current_state)


func _on_damaged(_damage_taken : float) -> void:
	portrait.modulate = Color(15, 15, 15, 15)
	var portrait_tween : Tween = create_tween()
	portrait_tween.tween_property(portrait, "modulate", Color.WHITE, 0.5)

	modulate = Color(2.5, 0.35, 0.35, 1.0)
	var card_tween : Tween = create_tween()
	card_tween.tween_property(self, "modulate", Color.WHITE, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	if not is_instance_valid(crew_data_ref):
		return
	_update_overlay(crew_data_ref.current_state)


func _on_died() -> void:
	overlay.texture = UIManager.SKULL_ICON
	modulate = Color(0.45, 0.45, 0.45, 0.75)
	if not is_instance_valid(crew_data_ref):
		return
	_update_overlay(crew_data_ref.current_state)


func _update_overlay(current_state : CrewData.CrewState) -> void:
	if not is_instance_valid(crew_data_ref):
		return
	var crew_state : CrewData.CrewState = crew_data_ref.current_state
	if crew_state != current_state:
		if OS.is_debug_build():
			printerr("Crew state disagreement, crew_data_ref: ", CrewData._state_string(crew_state), " received: ", CrewData._state_string(current_state))
	match crew_state:
		CrewData.CrewState.IDLE:
			overlay.texture = null

		CrewData.CrewState.RESTRAINED:
			overlay.texture = UIManager.BUCKLED_ICON

		CrewData.CrewState.SENSORS:
			overlay.texture = UIManager.SENSOR_ICON

		CrewData.CrewState.GENERATOR:
			overlay.texture = UIManager.GENERATOR_ICON

		CrewData.CrewState.HELM:
			overlay.texture = UIManager.PILOT_ICON

		CrewData.CrewState.SHIP_WEAPONS:
			overlay.texture = UIManager.CROSSHAIR_ICON

		CrewData.CrewState.REPAIRING:
			overlay.texture = UIManager.GEAR_ICON

		CrewData.CrewState.OVERWATCH:
			overlay.texture = UIManager.OVERWATCH_ICON

		CrewData.CrewState.HUNKERED_DOWN:
			overlay.texture = UIManager.DOWN_ICON

		CrewData.CrewState.ACTING:
			match crew_data_ref.current_action:
				CrewData.ActionType.UNSTRAP:
					overlay.texture = UIManager.UNBUCKLE_ICON
				CrewData.ActionType.PASS:
					overlay.texture = UIManager.SKIP_ICON
				CrewData.ActionType.MAN_SYSTEM:
					match crew_data_ref.current_cell.cell_type:
						CellData.CellType.AUX_SEAT:
							overlay.texture = UIManager.UNBUCKLE_ICON
						CellData.CellType.GENERATOR_STATION:
							overlay.texture = UIManager.GENERATOR_ICON
						CellData.CellType.SENSORS_STATION:
							overlay.texture = UIManager.SENSOR_ICON
						CellData.CellType.HELM_STATION:
							overlay.texture = UIManager.PILOT_ICON
						CellData.CellType.WEAPONS_STATION:
							overlay.texture = UIManager.CROSSHAIR_ICON
						_:
							if OS.is_debug_build():
								printerr("Invalid cell type for man system")

				CrewData.ActionType.TAKE_DAMAGE:
					portrait.modulate = Color(15, 15, 15, 15)
					var new_tween : Tween = create_tween()
					new_tween.tween_property(portrait, "modulate", Color(1, 1, 1, 1), 0.5)
				CrewData.ActionType.REPAIR:
					overlay.texture = UIManager.GEAR_ICON
				CrewData.ActionType.STRAP_IN:
					overlay.texture = UIManager.BUCKLED_ICON
				CrewData.ActionType.MOVE:
					overlay.texture = UIManager.MOVE_ICON
				CrewData.ActionType.SET_OVERWATCH:
					overlay.texture = UIManager.OVERWATCH_ICON
				CrewData.ActionType.SHOOT:
					overlay.texture = UIManager.CROSSHAIR_ICON
				CrewData.ActionType.RELOAD:
					overlay.texture = UIManager.RELOAD_ICON
				CrewData.ActionType.DIE:
					overlay.texture = UIManager.SKULL_ICON
		CrewData.CrewState.DEAD:
			overlay.texture = UIManager.SKULL_ICON
			return
	_update_ap(crew_data_ref.current_action_points)
	health_bar.max_value = crew_data_ref.max_health
	health_bar.value = crew_data_ref.current_health
	if is_instance_valid(equipped_item):
		equipped_item.set_item(crew_data_ref.current_item)
		equipped_item.set_ammo(crew_data_ref.current_ammo)



func _update_stats(crew_data : CrewData = null) -> void:
	if not is_instance_valid(crew_data):
		return
	level.text = str(crew_data.level)
	xp.text = str(crew_data.xp).pad_decimals(1) + " / " + str(crew_data.get_xp_for_next_level()).pad_decimals(1)

	var controls : Dictionary[GameData.StatType, Dictionary] = _get_level_up_controls()
	for stat_type : GameData.StatType in controls.keys():
		var stat_lbl : Label = controls[stat_type]["stat_label"]
		if not is_instance_valid(stat_lbl):
			continue
		var base_val : float = crew_data.max_health if stat_type == GameData.StatType.HEALTH else crew_data.stats[stat_type]
		if _selected_level_stats.has(stat_type):
			var bonus : float = float(_level_up_rolls.get(stat_type, 2))
			stat_lbl.text = "%s (+%d)" % [str(base_val + bonus).pad_decimals(1), int(bonus)]
			stat_lbl.modulate = Color(0.45, 1.0, 0.55)
		else:
			stat_lbl.text = str(base_val).pad_decimals(1)
			stat_lbl.modulate = Color.WHITE
	#_refresh_reroll_button(crew_data.money)


func set_inventory(context : Dictionary) -> void:
	var current_profile : Dictionary = context.get("profile_data", context)
	#if OS.is_debug_build():
	#	print("Prep stash init with ship: ", current_profile.get("ship_name", "Invalid"))
	for _crew_data : Variant in current_profile.get("crew", []):
		if not _crew_data is CrewData:
			if OS.is_debug_build():
				printerr("Unserialized crew in profile: ", _crew_data)
			continue
		var crew_data : CrewData = _crew_data
		if is_instance_valid(crew_data_ref) and crew_data_ref.id == crew_data.id:
			crew_data_ref = _crew_data
			equipped_item.set_item(crew_data.current_item)
			equipped_item.set_ammo(crew_data.current_ammo)
	var profile_inventory : Dictionary = current_profile.get("inventory", {})
	equip_button.get_popup().set_item_text(0, "(" + str(profile_inventory.get(GameData.ItemType.PISTOL, 0)) + " avail)")
	equip_button.get_popup().set_item_disabled(0, equipped_item.item_type == GameData.ItemType.PISTOL or profile_inventory.get(GameData.ItemType.PISTOL, 0) <= 0)
	equip_button.get_popup().set_item_text(1, "(" + str(profile_inventory.get(GameData.ItemType.SMG, 0)) + " avail)")
	equip_button.get_popup().set_item_disabled(1, equipped_item.item_type == GameData.ItemType.SMG or profile_inventory.get(GameData.ItemType.SMG, 0) <= 0)
	equip_button.get_popup().set_item_text(2, "(" + str(profile_inventory.get(GameData.ItemType.SHOTGUN, 0)) + " avail)")
	equip_button.get_popup().set_item_disabled(2, equipped_item.item_type == GameData.ItemType.SHOTGUN or profile_inventory.get(GameData.ItemType.SHOTGUN, 0) <= 0)
	equip_button.get_popup().set_item_text(3, "(" + str(profile_inventory.get(GameData.ItemType.CARBINE, 0)) + " avail)")
	equip_button.get_popup().set_item_disabled(3, equipped_item.item_type == GameData.ItemType.CARBINE or profile_inventory.get(GameData.ItemType.CARBINE, 0) <= 0)
	equip_button.get_popup().set_item_text(4, "(" + str(profile_inventory.get(GameData.ItemType.BATTLE_RIFLE, 0)) + " avail)")
	equip_button.get_popup().set_item_disabled(4, equipped_item.item_type == GameData.ItemType.BATTLE_RIFLE or profile_inventory.get(GameData.ItemType.BATTLE_RIFLE, 0) <= 0)

	var money : float = float(current_profile.get("money", 0.0))
	_refresh_reroll_button(money)
	if is_instance_valid(crew_data_ref):
		_update_stats(crew_data_ref)

func _request_equip(id : int) -> void:
	var item_type : GameData.ItemType = GameData.ItemType.NO_ITEM
	match id:
		0:
			item_type = GameData.ItemType.PISTOL
		1:
			item_type = GameData.ItemType.SMG
		2:
			item_type = GameData.ItemType.SHOTGUN
		3:
			item_type = GameData.ItemType.CARBINE
		4:
			item_type = GameData.ItemType.BATTLE_RIFLE
		_:
			if OS.is_debug_build():
				printerr("Invalid equip item id: ", id)
			return
	SignalBus.request_equip.emit(crew_data_ref, item_type, true)


func _on_selected() -> void:
	if not is_instance_valid(crew_data_ref):
		select_button.set_pressed_no_signal(false)
		return
	SignalBus.select_crew.emit(crew_data_ref)


func _on_select_crew(crew_data : CrewData) -> void:
	if not is_instance_valid(crew_data):
		select_button.set_pressed_no_signal(false)
		return
	if not is_instance_valid(crew_data_ref):
		select_button.set_pressed_no_signal(false)
		return
	if crew_data.id != crew_data_ref.id:
		select_button.set_pressed_no_signal(false)
		if is_instance_valid(turn_manager_ref) and turn_manager_ref.match_manager_ref.current_match_state in [MatchManager.MatchState.SYSTEM_PHASE, MatchManager.MatchState.BOARDING_PHASE]:
			_collapse()
		return
	select_button.set_pressed_no_signal(true)
	_expand()

func _on_reroll_pressed() -> void:
	if not is_instance_valid(crew_data_ref):
		return
	SignalBus.request_reroll_crew.emit(crew_data_ref)
	stat_card.modulate = Color(0.55, 1.25, 1.45, 1.0)
	var flash_tween : Tween = create_tween()
	flash_tween.tween_property(stat_card, "modulate", Color.WHITE, 0.35)


func _refresh_reroll_button(money : float) -> void:
	if not is_instance_valid(reroll_button):
		return
	var show_reroll : bool = (
		_current_match_state == MatchManager.MatchState.PREP
		and is_instance_valid(crew_data_ref)
		and crew_data_ref.xp == 0
		and crew_data_ref.level == 1
	)
	reroll_button.visible = show_reroll
	if show_reroll:
		reroll_button.disabled = money < GameData.REROLL_CREW_COST

func _get_select_hotkey_text() -> String:
	if _crew_slot_index < 0 or _crew_slot_index >= 8:
		return ""
	var action_name : String = "select_crew_%d" % (_crew_slot_index + 1)
	var tokens : Array = GlobalSettings.mouse_keyboard_inputs.get(action_name, [])
	if not tokens.is_empty():
		var ev : InputEvent = GlobalSettings.create_input_event_from_string(str(tokens[0]))
		if ev != null:
			return GlobalSettings.format_event_display_string(ev)
	return str(_crew_slot_index + 1)


func _refresh_initiative_badge() -> void:
	init_label.text = "Test"
	if crew_data_ref == null:
		return
	if crew_data_ref.current_state == CrewData.CrewState.DEAD:
		init_label.text = "DEAD"
		init_label.modulate = Color(0.6, 0.2, 0.2)
		return

	var turn_num : int = 0
	if is_instance_valid(turn_manager_ref):
		turn_num = turn_manager_ref.get_global_turn_number(crew_data_ref)

	if turn_num <= 0:
		var hotkey_str : String = _get_select_hotkey_text()
		init_label.text = "Select (%s)" % hotkey_str if not hotkey_str.is_empty() else "Select"
		init_label.modulate = Color.WHITE
		return

	if turn_manager_ref.selected_crew == crew_data_ref:
		init_label.text = "#%d (NOW)" % turn_num
		init_label.modulate = Color(0.4, 1.0, 0.5)
	elif turn_manager_ref.has_unit_acted_this_round(crew_data_ref):
		init_label.text = "#%d (DONE)" % turn_num
		init_label.modulate = Color(0.6, 0.6, 0.6)
	else:
		init_label.text = "#%d" % turn_num
		init_label.modulate = Color.WHITE