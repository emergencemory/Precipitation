extends TileMapLayer
class_name Map

@onready var grid_container: GridContainer = $GridContainer
@onready var floor_layer: TileMapLayer = $Floor

#TODO scroll/zoom
@onready var camera_2d: Camera2D = $Camera2D


var ship_data_ref : ShipData = null

#TODO relevant signals
#func _ready() -> void:
	#if OS.is_debug_build():
	#	print("Map ready called.")
	#var layout_array : Array[String] = []
	#var x : int = 0
	#var y : int = 0
	#var index : int = 0
	#for button : Button in grid_container.get_children():
	#	var entry_string : String = ""
	#	button.text = "B" + str(x + y) +"\n"
	#	if get_cell_atlas_coords(Vector2i(x, y)) != Vector2i(-1, -1):
	#		button.text += "Wall"
	#		button.modulate = Color.RED
	#		entry_string = "W"
	#	elif floor_layer.get_cell_atlas_coords(floor_layer.local_to_map(map_to_local(Vector2i(x, y)))) != Vector2i(-1, -1):
	#		button.text += "Floor"
	#		button.modulate = Color.GREEN
	#		entry_string = "F"
	#	else:
	#		button.text += "Empty"
	#		button.modulate = Color.BLACK
	#		entry_string = "."
	#	layout_array.append(str(index) + entry_string)
	#	index += 1
	#	x += 1
	#	if x >= 23:
	#		x = 0
	#		y += 1
	#print("Struture layout (. = Empty, W = Wall, F = Floor): " + str(layout_array))

func initialize(ship_data : ShipData = null) -> void:
	if ship_data == null:
		if OS.is_debug_build():
			printerr("Map initialize called with no ship data.")
		return
	ship_data_ref = ship_data
	if OS.is_debug_build():
			print("Map initialized with ship data.")
