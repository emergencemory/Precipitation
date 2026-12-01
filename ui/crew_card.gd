extends MarginContainer
class_name CrewCard

const AP_AVAIL_TEXTURE : Texture2D = preload("res://ui/assets/tick_full_2.png")
const AP_SPENT_TEXTURE : Texture2D = preload("res://ui/assets/tick_empty_2.png")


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

# Inventory
#@onready var inventory_item_1: InventoryIcon = $HBoxContainer/Inventory/VBoxContainer/InventoryContainer1/InventoryIcon
#@onready var inventory_item_2: InventoryIcon = $HBoxContainer/Inventory/VBoxContainer/InventoryContainer2/InventoryIcon
#@onready var inventory_item_3: InventoryIcon = $HBoxContainer/Inventory/VBoxContainer/InventoryContainer3/InventoryIcon
#@onready var inventory_item_4: InventoryIcon = $HBoxContainer/Inventory/VBoxContainer/InventoryContainer4/InventoryIcon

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

var crew_data_ref : CrewData = null#:
	#set(value):
	#	crew_data_ref = value

	#	if select_button.pressed.is_connected(_on_selected):
	#		select_button.pressed.disconnect(_on_selected)
	#	var	err : Error = select_button.pressed.connect(_on_selected.bind(crew_data_ref)) as Error
	#	if not err == Error.OK and OS.is_debug_build():
	#		printerr("CrewCard failed to connect select button.")
	#	if not is_instance_valid(crew_data_ref):
	#	if OS.is_debug_build():
		#	printerr("Crew data assigned to crew card: ", value)
var turn_manager_ref : TurnManager = null

func _ready() -> void:
	var err : Error = SignalBus.bind_turn_manager.connect(_on_bind_turn_manager) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("CrewCard failed to connect bind_turn_manager from signal bus.")
	#err = SignalBus.crew_state_changed.connect(_update_overlay) as Error
	#if not err == Error.OK and OS.is_debug_build():
	#	printerr("CrewCard failed to connect crew_state_changed from signal bus.")

func initialize(crew_data : CrewData, match_state : MatchManager.MatchState = MatchManager.MatchState.NONE) -> void:
	if OS.is_debug_build():
		print("Loading crew member: " + crew_data.crew_name)
	var err : Error = Error.OK
	err = SignalBus.inventory_changed.connect(set_inventory) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("CrewCard failed to connect inventory changed from signal bus.")
	err = equip_button.get_popup().id_pressed.connect(_request_equip) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("CrewCard failed to connect equip popup.")
	err = SignalBus.select_crew.connect(_on_select_crew) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("CrewCard failed to connect select from SignalBus.")
	if match_state != MatchManager.MatchState.BOARDING_PHASE:
		err = select_button.pressed.connect(_on_selected) as Error
		if not err == Error.OK and OS.is_debug_build():
			printerr("CrewCard failed to connect select button.")
	crew_data_ref = crew_data
	err = SignalBus.prep_crew_position_changed.connect(_on_crew_position_changed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("CrewCard failed to connect prep crew position changed from signal bus.")
	err = crew_data_ref.state_changed.connect(_update_overlay) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("CrewCard failed to connect state changed from crew data.")
	err = crew_data.ap_changed.connect(_on_ap_changed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("CrewCard failed to connect ap changed from crew data.")
	err = crew_data.ammo_changed.connect(_on_ammo_changed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("CrewCard failed to connect ammo changed from crew data.")
	err = crew_data.damaged.connect(_on_damaged) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("CrewCard failed to connect damaged from crew data.")
	err = crew_data.died.connect(_on_died) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("CrewCard failed to connect died from crew data.")
	
	#_clear_inventory()
	#for item_type : GameData.ItemType in crew_data.inventory:
	#	if item_type == crew_data.current_item:
	equipped_item.set_item(crew_data.current_item)
	equipped_item.set_ammo(crew_data.current_ammo)
	#	else:
	#		if inventory_item_1.item_type == GameData.ItemType.NO_ITEM:
	#			inventory_item_1.set_item(item_type, crew_data.inventory[item_type])
	#		elif inventory_item_2.item_type == GameData.ItemType.NO_ITEM:
	#			inventory_item_2.set_item(item_type, crew_data.inventory[item_type])
	#		elif inventory_item_3.item_type == GameData.ItemType.NO_ITEM:
	#			inventory_item_3.set_item(item_type, crew_data.inventory[item_type])
	#		elif inventory_item_4.item_type == GameData.ItemType.NO_ITEM:
	#			inventory_item_4.set_item(item_type, crew_data.inventory[item_type])
	#		else:
	#			if OS.is_debug_build():
	#				printerr("Too many items in inventory")
	#			break
	equip_button.visible = false
	match match_state:
		MatchManager.MatchState.NONE, MatchManager.MatchState.PREP, MatchManager.MatchState.SUMMARY: 
			ap_container.visible = false
			init_label.visible = false
			overlay.visible = false
			if crew_data.xp >= GameData.xp_to_level_up(crew_data.level):
				level_up.visible = true
			else:
				level_up.visible = false
			if match_state == MatchManager.MatchState.PREP:
				equip_button.visible = true
				overlay.visible = true
			_expand()
		MatchManager.MatchState.SYSTEM_PHASE, MatchManager.MatchState.BOARDING_PHASE: 
			ap_container.visible = true
			init_label.visible = true
			overlay.visible = true
			level_up.visible = false
			if match_state == MatchManager.MatchState.BOARDING_PHASE:
				select_button.visible = false
			_collapse()
	#encumberance.value = crew_data.current_encumberance
	#_color_encumberance()
	_update_ap(crew_data.current_action_points)
	_update_overlay(crew_data.current_state)
	_update_stats(crew_data)

	name_label.text = crew_data.crew_name
	portrait.texture = load(GameData.PORTRAIT_ARRAY[crew_data.portrait_index])

#func _color_encumberance() -> void:
#	var fill_stylebox : StyleBoxFlat = encumberance.get_theme_stylebox("fill").duplicate()
#	if encumberance.value < 25.0:
#		fill_stylebox.bg_color = Color.html("a2d269d8")
#	elif encumberance.value > 75.0:
#		fill_stylebox.bg_color = Color.html("c2592cd8")
#	else:
#		fill_stylebox.bg_color = Color.html("a28a00d8")
#	encumberance.add_theme_stylebox_override("fill", fill_stylebox)

func _on_bind_turn_manager(turn_manager : TurnManager) -> void:
	#if OS.is_debug_build():
	#	print("Crew card bind turn manager called: ", get_parent().get_parent().get_parent().name)
	if is_instance_valid(turn_manager_ref) and turn_manager_ref.initiative_order_updated.is_connected(_refresh_initiative_badge):
		turn_manager_ref.initiative_order_updated.disconnect(_refresh_initiative_badge)
	turn_manager_ref = turn_manager
	if is_instance_valid(turn_manager_ref):
		turn_manager_ref.initiative_order_updated.connect(_refresh_initiative_badge)
	_refresh_initiative_badge()

func _refresh_initiative_badge() -> void:
	#if OS.is_debug_build():
	#	print("Crew card refresh init called: ", get_parent().get_parent().get_parent().name)
	init_label.text = "Test"
	if crew_data_ref == null: 
		#if OS.is_debug_build():
		#	printerr("Invalid crew card crew_data_ref: ", crew_data_ref)
		
		return
	if not is_instance_valid(turn_manager_ref):
		if OS.is_debug_build():
			printerr("Invalid turn_manager_ref")
		return
	if crew_data_ref.current_state == CrewData.CrewState.DEAD:
		init_label.text = "DEAD"
		init_label.modulate = Color(0.6, 0.2, 0.2)
		return

	var turn_num : int = turn_manager_ref.get_global_turn_number(crew_data_ref)
	if turn_num <= 0:
		init_label.text = "Select"
		#if OS.is_debug_build():
		#	printerr("Crew card turn num 0")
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

func _collapse() -> void:
	inventory.visible = false
	encumberance.visible = false
	stat_card.visible = false
	level_up.visible = false

func _expand() -> void:
	#inventory.visible = true
	#encumberance.visible = true
	stat_card.visible = true

func _clear_inventory() -> void:
	equipped_item.set_item()
	#inventory_item_1.set_item()
	#inventory_item_2.set_item()
	#inventory_item_3.set_item()
	#inventory_item_4.set_item()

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
		#if OS.is_debug_build():
		#	printerr("CrewData is invalid")
		return
	_update_overlay(crew_data_ref.current_state)

func _on_ap_changed(_ap : int) -> void:
	if not is_instance_valid(crew_data_ref):
		return
	_update_overlay(crew_data_ref.current_state)

func _on_ammo_changed(_ammo : int) -> void:
	if not is_instance_valid(crew_data_ref):
		return
	_update_overlay(crew_data_ref.current_state)

func _on_damaged(_damage_taken : float) -> void:
	portrait.modulate = Color(15, 15, 15, 15)
	var new_tween : Tween = create_tween()
	var _property_tweener : PropertyTweener = new_tween.tween_property(portrait, "modulate", Color(1, 1, 1, 1), 0.5)
	if not is_instance_valid(crew_data_ref):
		return
	_update_overlay(crew_data_ref.current_state)

func _on_died() -> void:
	overlay.texture = UIManager.SKULL_ICON
	if not is_instance_valid(crew_data_ref):
		return
	_update_overlay(crew_data_ref.current_state)

func _update_overlay(current_state : CrewData.CrewState) -> void:
	#if not is_instance_valid(crew_data):
	#	if OS.is_debug_build():
	#		printerr("CrewData is invalid")
	#	return
	if not is_instance_valid(crew_data_ref):
		#if OS.is_debug_build():
		#	printerr("CrewData is invalid")
		return
	#if not crew_data.id == crew_data_ref.id:
	#	return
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
					var _property_tweener : PropertyTweener = new_tween.tween_property(portrait, "modulate", Color(1, 1, 1, 1), 0.5)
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
	health_bar.value = crew_data_ref.current_health
	health_bar.max_value = crew_data_ref.max_health



func _update_stats(crew_data : CrewData = null) -> void:
	if not is_instance_valid(crew_data):
		#if OS.is_debug_build():
		#	printerr("CrewData is invalid")
		return
	level.text = str(crew_data.level)
	xp.text = str(crew_data.xp).pad_decimals(1) + " / " + str(GameData.xp_to_level_up(crew_data.level)).pad_decimals(1)
	max_health.text = str(crew_data.max_health).pad_decimals(1) #
	agility.text = str(crew_data.stats[GameData.StatType.AGILITY]).pad_decimals(1)
	marksmanship.text = str(crew_data.stats[GameData.StatType.MARKSMANSHIP]).pad_decimals(1)
	mechanical.text = str(crew_data.stats[GameData.StatType.MECHANICAL]).pad_decimals(1)
	generators.text = str(crew_data.stats[GameData.StatType.GENERATORS]).pad_decimals(1)
	sensors.text = str(crew_data.stats[GameData.StatType.SENSORS]).pad_decimals(1)
	helmsmanship.text = str(crew_data.stats[GameData.StatType.HELMESMANSHIP]).pad_decimals(1)
	ship_weapons.text = str(crew_data.stats[GameData.StatType.SHIP_WEAPONS]).pad_decimals(1)

func set_inventory(current_profile : Dictionary) -> void:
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

#TODO disable in boarding phase when not this member's turn
func _on_selected() -> void:
	if not is_instance_valid(crew_data_ref):
		#if OS.is_debug_build():
		#	printerr("Crewcard on selected: Referenced CrewData is invalid")
		select_button.set_pressed_no_signal(false)
		return
	SignalBus.select_crew.emit(crew_data_ref)
	#if OS.is_debug_build():
	#	print("Emitting select crew from CrewCard through Signalbus")

func _on_select_crew(crew_data : CrewData) -> void:
	if not is_instance_valid(crew_data):
		select_button.set_pressed_no_signal(false)
		#if OS.is_debug_build():
		#	printerr("Crewcard on select crew: Selected CrewData is invalid")
		return
	if not is_instance_valid(crew_data_ref):
		select_button.set_pressed_no_signal(false)
		#if OS.is_debug_build():
		#	printerr("Crewcard on select crew: Referenced CrewData is invalid: ", self.get_parent().get_parent().get_parent().name)
		return
	if crew_data.id != crew_data_ref.id:
		select_button.set_pressed_no_signal(false)
		if is_instance_valid(turn_manager_ref) and turn_manager_ref.match_manager_ref.current_match_state in [MatchManager.MatchState.SYSTEM_PHASE, MatchManager.MatchState.BOARDING_PHASE]:
			_collapse()
		return
	select_button.set_pressed_no_signal(true)
	_expand()
	
	#if OS.is_debug_build():
	#	print("Crewcard on select crew: Crew member selected: " + crew_data_ref.crew_name)
