extends TileMapLayer
class_name Map

@onready var grid_container: GridContainer = $GridContainer
@onready var floor_layer: TileMapLayer = $Floor
@onready var space_parallax : SpaceParallax = $SpaceParallax

#TODO scroll/zoom
@onready var camera_2d: Camera2D = $Camera2D


var ship_data_ref : ShipData = null

#TODO relevant signals
func _ready() -> void:
	SignalBus.request_zoom.connect(_on_request_zoom)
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

func reposition_camera(pos : Vector2) -> void:
	if is_instance_valid(camera_2d):
		camera_2d.position = Vector2(max(min(2000.0, pos.x), -2000.0), max(min(2000.0, pos.y), -2000.0))

func _on_request_zoom(zoom_out : bool) -> void:
	if not is_instance_valid(camera_2d):
		return
	if zoom_out:
		camera_2d.zoom = Vector2(max(0.1, camera_2d.zoom.x - 0.05), max(0.1, camera_2d.zoom.y - 0.05))
	else:
		camera_2d.zoom = Vector2(min(3.0, camera_2d.zoom.x + 0.05), min(3.0, camera_2d.zoom.y + 0.05))

func _unhandled_input(event : InputEvent) -> void:
	if not visible or not is_instance_valid(camera_2d):
		return
	if event.is_action_pressed("pan_up", true):
		reposition_camera(camera_2d.position + Vector2(0, -10))
	elif event.is_action_pressed("pan_down", true):
		reposition_camera(camera_2d.position + Vector2(0, 10))
	if event.is_action_pressed("pan_left", true):
		reposition_camera(camera_2d.position + Vector2(-10, 0))
	elif event.is_action_pressed("pan_right", true):
		reposition_camera(camera_2d.position + Vector2(10, 0))
