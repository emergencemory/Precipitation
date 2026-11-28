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


func initialize(crew_data : CrewData, match_state : MatchManager.MatchState = MatchManager.MatchState.NONE) -> void:
	if OS.is_debug_build():
		print("Loading crew member: " + crew_data.crew_name)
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
		MatchManager.MatchState.SYSTEM_PHASE, MatchManager.MatchState.BOARDING_PHASE: 
			ap_container.visible = true
			init_label.visible = true
			overlay.visible = true
			level_up.visible = false
	encumberance.value = crew_data.current_encumberance
	color_encumberance()
	update_ap(crew_data.current_action_points)
	update_overlay(crew_data)

	name_label.text = crew_data.crew_name
	portrait.texture = load(GameData.PORTRAIT_ARRAY[crew_data.portrait_index])

func color_encumberance() -> void:
	var fill_stylebox : StyleBoxFlat = encumberance.get_theme_stylebox("fill").duplicate()
	if encumberance.value < 25.0:
		fill_stylebox.bg_color = Color.html("a2d269d8")
	elif encumberance.value > 75.0:
		fill_stylebox.bg_color = Color.html("c2592cd8")
	else:
		fill_stylebox.bg_color = Color.html("a28a00d8")
	encumberance.add_theme_stylebox_override("fill", fill_stylebox)


func collapse() -> void:
	inventory.visible = false
	encumberance.visible = false
	stat_card.visible = false
	level_up.visible = false

func expand() -> void:
	#inventory.visible = true
	#encumberance.visible = true
	stat_card.visible = true

func _clear_inventory() -> void:
	equipped_item.set_item()
	#inventory_item_1.set_item()
	#inventory_item_2.set_item()
	#inventory_item_3.set_item()
	#inventory_item_4.set_item()

func update_ap(ap_remaining : int = 2) -> void:
	if ap_remaining <= 0:
		ap_1.texture = AP_SPENT_TEXTURE
		ap_2.texture = AP_SPENT_TEXTURE
	elif ap_remaining == 1:
		ap_1.texture = AP_SPENT_TEXTURE
		ap_2.texture = AP_AVAIL_TEXTURE
	else:
		ap_1.texture = AP_AVAIL_TEXTURE
		ap_2.texture = AP_AVAIL_TEXTURE

func update_overlay(crew_data : CrewData = null) -> void:
	if not is_instance_valid(crew_data):
		if OS.is_debug_build():
			printerr("CrewData is invalid")
		return
	var crew_state : CrewData.CrewState = crew_data.current_state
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
			match crew_data.current_action:
				CrewData.ActionType.UNSTRAP:
					overlay.texture = UIManager.UNBUCKLE_ICON
				CrewData.ActionType.PASS, CrewData.ActionType.MAN_SYSTEM, CrewData.ActionType.TAKE_DAMAGE:
					match crew_data.current_system:
						PhaseManager.SystemState.NONE:
							overlay.texture = UIManager.UNBUCKLE_ICON
						PhaseManager.SystemState.GENERATOR:
							overlay.texture = UIManager.GENERATOR_ICON
						PhaseManager.SystemState.SENSORS:
							overlay.texture = UIManager.SENSOR_ICON
						PhaseManager.SystemState.HELM:
							overlay.texture = UIManager.PILOT_ICON
						PhaseManager.SystemState.WEAPONS:
							overlay.texture = UIManager.CROSSHAIR_ICON
						PhaseManager.SystemState.BOARDING:
							if crew_data.current_action == CrewData.ActionType.TAKE_DAMAGE:
								overlay.texture = null
							elif CrewData.ActionType.PASS:
								overlay.texture = UIManager.SKIP_ICON
							else:
								if OS.is_debug_build():
									printerr("Manning invalid system")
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
		
