extends TextureRect
class_name InventoryIcon


@onready var count_label : Label = $CountLabel # or ammo label (rounds/capacity)
@onready var item_label : Label =  $ItemLabel

var item_type : GameData.ItemType = GameData.ItemType.NO_ITEM

var item_count : int = 0 # or current ammo
var item_ammo_cap : int = 0

func set_item(_item_type : GameData.ItemType = GameData.ItemType.NO_ITEM, _count : int = 0) -> void:
	if not GameData.ITEM_DATA.has(_item_type):
		if OS.is_debug_build():
			printerr("Invalid item type: ", _item_type)
		return
	var item_data : Dictionary = GameData.ITEM_DATA[_item_type]
	item_ammo_cap = item_data[GameData.ItemAttribute.AMMO_CAPACITY]
	item_count = _count
	if item_ammo_cap > 0:
		count_label.text = str(item_count) + "/" + str(item_ammo_cap)
	elif item_count > 0:
		count_label.text = str(item_count)
	else:
		_item_type = GameData.ItemType.NO_ITEM


	item_count = _count
	if _item_type != GameData.ItemType.NO_ITEM:
		item_label.text = GameData.convert_enum_to_string(GameData.EnumType.ItemType, _item_type)
	else:
		item_label.text = ""
		count_label.text = ""
	item_type = _item_type
	texture =  item_data[GameData.ItemAttribute.ICON]
	if OS.is_debug_build():
		print("Inventory slot item: ", item_type, item_count, item_ammo_cap, texture)



