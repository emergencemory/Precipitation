extends MarginContainer
class_name PrepStash

#const SHOP_ITEMS : Array[GameData.ItemType] = [
#	GameData.ItemType.PISTOL,
#	GameData.ItemType.SMG,
#	GameData.ItemType.SHOTGUN,
#	GameData.ItemType.CARBINE,
#	GameData.ItemType.BATTLE_RIFLE,
#]
@onready var title: Label = $VBoxContainer/PanelContainer/Title
@onready var vbox: VBoxContainer = $VBoxContainer
@onready var pistol_count: Label = $VBoxContainer/Inventory/InventoryGrid/InventoryContainer8/ItemLabel
@onready var smg_count: Label = $VBoxContainer/Inventory/InventoryGrid/InventoryContainer14/ItemLabel
@onready var shotgun_count: Label = $VBoxContainer/Inventory/InventoryGrid/InventoryContainer20/ItemLabel
@onready var carbine_count: Label = $VBoxContainer/Inventory/InventoryGrid/InventoryContainer26/ItemLabel
@onready var battle_rifle_count: Label = $VBoxContainer/Inventory/InventoryGrid/InventoryContainer32/ItemLabel
@onready var purchase_pistol: Button = $VBoxContainer/Inventory/InventoryGrid/InventoryContainer54/PurchaseButton
@onready var purchase_smg: Button = $VBoxContainer/Inventory/InventoryGrid/InventoryContainer56/PurchaseButton
@onready var purchase_shotgun: Button = $VBoxContainer/Inventory/InventoryGrid/InventoryContainer57/PurchaseButton
@onready var purchase_carbine: Button = $VBoxContainer/Inventory/InventoryGrid/InventoryContainer58/PurchaseButton
@onready var purchase_battle_rifle: Button = $VBoxContainer/Inventory/InventoryGrid/InventoryContainer36/PurchaseButton


var _credits_label: Label = null
var _buy_buttons: Dictionary[GameData.ItemType, Button] = {}


func _ready() -> void:
	var err : Error = SignalBus.inventory_changed.connect(initialize) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("PrepStash failed to connect inventory changed from signal bus.")

	_build_shop_controls()


func _build_shop_controls() -> void:
	if not is_instance_valid(vbox):
		return

	_credits_label = Label.new()
	_credits_label.text = "Credits: 0 Cr"
	_credits_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_credits_label.set_anchors_preset(PRESET_FULL_RECT)
	_credits_label.add_theme_color_override("font_color", Color(0.45, 1.0, 0.62))
	_credits_label.add_theme_font_size_override("font_size", 10)
	title.add_child(_credits_label)
	title.move_child(_credits_label, 0)

	#var shop_row : HBoxContainer = HBoxContainer.new()
	#shop_row.name = "ShopRow"
	#shop_row.add_theme_constant_override("separation", 6)
	#vbox.add_child(shop_row)

	_buy_buttons = {
		GameData.ItemType.PISTOL: purchase_pistol,
		GameData.ItemType.SMG: purchase_smg,
		GameData.ItemType.SHOTGUN: purchase_shotgun,
		GameData.ItemType.CARBINE: purchase_carbine,
		GameData.ItemType.BATTLE_RIFLE: purchase_battle_rifle,
	}
	for item_type : GameData.ItemType in _buy_buttons:
		var item_data : Dictionary = GameData.ITEM_DATA.get(item_type, {})
		var cost : int = roundi(float(item_data.get(GameData.ItemAttribute.COST, 0.0)))
		if cost <= 0:
			continue

		var item_name : String = GameData.convert_enum_to_string(GameData.EnumType.ItemType, item_type)
		var btn : Button = _buy_buttons[item_type]
		if not is_instance_valid(btn):
			continue
		btn.text = "Buy for:\n%d" % [cost]
		btn.tooltip_text = "Purchase 1 %s for %d credits." % [item_name, cost]
		#btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		#btn.add_theme_font_size_override("font_size", 12)
		btn.pressed.connect(func() -> void:
			SignalBus.request_buy_item.emit(item_type)
		)
		#shop_row.add_child(btn)
		#_buy_buttons[item_type] = btn


func initialize(context : Dictionary) -> void:
	var current_profile : Dictionary = context.get("profile_data", context)
	#if OS.is_debug_build():
	#	print("Prep stash init with ship: ", current_profile.get("ship_name", "Invalid"))

	var inventory : Dictionary = current_profile.get("inventory", {})
	pistol_count.text = str(inventory.get(GameData.ItemType.PISTOL, 0))
	smg_count.text = str(inventory.get(GameData.ItemType.SMG, 0))
	shotgun_count.text = str(inventory.get(GameData.ItemType.SHOTGUN, 0))
	carbine_count.text = str(inventory.get(GameData.ItemType.CARBINE, 0))
	battle_rifle_count.text = str(inventory.get(GameData.ItemType.BATTLE_RIFLE, 0))

	var money : float = float(current_profile.get("money", 0.0))
	if is_instance_valid(_credits_label):
		_credits_label.text = "Credits: %d Cr" % roundi(money)

	for item_type : GameData.ItemType in _buy_buttons.keys():
		var btn : Button = _buy_buttons[item_type]
		var cost : float = float(GameData.ITEM_DATA.get(item_type, {}).get(GameData.ItemAttribute.COST, 0.0))
		btn.disabled = money < cost
