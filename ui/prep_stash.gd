extends MarginContainer
class_name PrepStash

@onready var pistol_count: Label = $VBoxContainer/Inventory/InventoryGrid/InventoryContainer8/InventoryEmpty/ItemLabel
@onready var smg_count: Label = $VBoxContainer/Inventory/InventoryGrid/InventoryContainer14/InventoryEmpty/ItemLabel
@onready var shotgun_count: Label = $VBoxContainer/Inventory/InventoryGrid/InventoryContainer20/InventoryEmpty/ItemLabel
@onready var carbine_count: Label = $VBoxContainer/Inventory/InventoryGrid/InventoryContainer26/InventoryEmpty/ItemLabel
@onready var battle_rifle_count: Label = $VBoxContainer/Inventory/InventoryGrid/InventoryContainer32/InventoryEmpty/ItemLabel


func _ready() -> void:
	var err : Error = Error.OK
	err = SignalBus.inventory_changed.connect(initialize) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("PrepStash failed to connect inventory changed from signal bus.")


func initialize(context : Dictionary) -> void:
	var current_profile : Dictionary = context.get("profile_data", {})
	if OS.is_debug_build():
		print("Prep stash init with ship: ", current_profile.get("ship_name", "Invalid"))
	var inventory : Dictionary = current_profile.get("inventory", {})
	pistol_count.text = str(inventory.get(GameData.ItemType.PISTOL, 0))
	smg_count.text = str(inventory.get(GameData.ItemType.SMG, 0))
	shotgun_count.text = str(inventory.get(GameData.ItemType.SHOTGUN, 0))
	carbine_count.text = str(inventory.get(GameData.ItemType.CARBINE, 0))
	battle_rifle_count.text = str(inventory.get(GameData.ItemType.BATTLE_RIFLE, 0))
