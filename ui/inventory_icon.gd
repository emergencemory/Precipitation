extends TextureRect
class_name InventoryIcon


@onready var count_label : Label = $CountLabel # or ammo label (rounds/capacity)
@onready var item_label : Label =  $ItemLabel

var item_type : GameData.ItemType = GameData.ItemType.NO_ITEM:
	set(value):
		item_type = value
		_set_labels()



var current_ammo : int = 0: # or current ammo
	set(value):
		current_ammo = value
		_set_labels()
var item_ammo_cap : int = 0:
	set(value):
		item_ammo_cap = value
		_set_labels()

func set_item(_item_type : GameData.ItemType = GameData.ItemType.PISTOL) -> void: #, _count : int = 0
	if not GameData.ITEM_DATA.has(_item_type):
		if OS.is_debug_build():
			printerr("Invalid item type: ", _item_type)
		return
	var item_data : Dictionary = GameData.ITEM_DATA[_item_type]
	item_ammo_cap = item_data[GameData.ItemAttribute.AMMO_CAPACITY]
	#item_count = _count
	#if item_ammo_cap > 0:
	#	count_label.text = str(item_count) + "/" + str(item_ammo_cap)
	#elif item_count > 0:
	#	count_label.text = str(item_count)
	#else:
	#	_item_type = GameData.ItemType.NO_ITEM


	#item_count = _count
	#if _item_type != GameData.ItemType.NO_ITEM:
	#	item_label.text = GameData.convert_enum_to_string(GameData.EnumType.ItemType, _item_type)
	#else:
	#	item_label.text = ""
	#	count_label.text = ""
	item_type = _item_type
	texture =  item_data[GameData.ItemAttribute.ICON]
	#if OS.is_debug_build():
	#	print("Inventory slot item: ", GameData.convert_enum_to_string(GameData.EnumType.ItemType, _item_type), " Ammo: ", current_ammo, "/", item_ammo_cap)

func set_ammo(_ammo : int) -> void:
	if _ammo < 0 or  _ammo > item_ammo_cap:
		if OS.is_debug_build():
			printerr("Invalid ammo count: ", _ammo)
		return
	current_ammo = _ammo

func _set_labels() -> void:
		item_label.text = GameData.convert_enum_to_string(GameData.EnumType.ItemType, item_type)
		count_label.text = str(current_ammo) + "/" + str(item_ammo_cap)