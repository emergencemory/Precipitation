extends TileMapLayer
class_name Map

const ZOOM_IN_MAGNITUDE : float = 1.1
const ZOOM_OUT_MAGNITUDE : float = 0.9
const DRAG_THRESHOLD_PX : float = 6.0

#@onready var grid_container: GridContainer = $GridContainer
@onready var floor_layer: TileMapLayer = $Floor
@onready var space_parallax : SpaceParallax = $SpaceParallax
@onready var camera_2d: Camera2D = $Camera2D


var ship_data_ref : ShipData = null
var _drag_button_down : bool = false
var _is_dragging : bool = false
var _drag_distance : float = 0.0

func _ready() -> void:
	SignalBus.request_zoom.connect(_on_request_zoom)


func initialize(ship_data : ShipData = null) -> void:
	if ship_data == null:
		if OS.is_debug_build():
			printerr("Map initialize called with no ship data.")
		return
	ship_data_ref = ship_data
	if OS.is_debug_build():
			print("Map initialized with ship data.")

func reposition_camera(pos : Vector2) -> void:
	#if OS.is_debug_build():
	#	print("Repositioning camera to ", pos)
	if is_instance_valid(camera_2d):
		camera_2d.position = Vector2(
			clampf(pos.x, -2000.0, 2000.0),
			clampf(pos.y, -2000.0, 2000.0)
		)

func _unhandled_input(event : InputEvent) -> void:
	if not visible or not is_instance_valid(camera_2d) or not camera_2d.is_current():
		return

	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT]:
		if event.pressed:
			_drag_button_down = true
			_is_dragging = false
			_drag_distance = 0.0
		else:
			var was_dragging : bool = _is_dragging
			_drag_button_down = false
			_is_dragging = false
			_drag_distance = 0.0
			# Consume release only if a drag happened so quick right-clicks still cancel actions in InputManager
			if was_dragging:
				get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseMotion and _drag_button_down:
		_drag_distance += event.relative.length()
		if not _is_dragging and _drag_distance >= DRAG_THRESHOLD_PX:
			_is_dragging = true
		if _is_dragging:
			reposition_camera(camera_2d.position - (event.relative / camera_2d.zoom))
			get_viewport().set_input_as_handled()
		return

	if event.is_action("pan_up") and event.is_pressed():
		reposition_camera(camera_2d.position + Vector2(0.0, -20.0 / camera_2d.zoom.y))
	elif event.is_action("pan_down") and event.is_pressed():
		reposition_camera(camera_2d.position + Vector2(0.0, 20.0 / camera_2d.zoom.y))
	if event.is_action("pan_left") and event.is_pressed():
		reposition_camera(camera_2d.position + Vector2(-20.0 / camera_2d.zoom.x, 0.0))
	elif event.is_action("pan_right") and event.is_pressed():
		reposition_camera(camera_2d.position + Vector2(20.0 / camera_2d.zoom.x, 0.0))


func _on_request_zoom(zoom_out : bool) -> void:
	if not is_instance_valid(camera_2d) or not camera_2d.is_current():
		return
	var amount : float = ZOOM_OUT_MAGNITUDE if zoom_out else ZOOM_IN_MAGNITUDE
	camera_2d.zoom *= amount
	camera_2d.zoom = Vector2(clampf(camera_2d.zoom.x, 0.1, 1.8), clampf(camera_2d.zoom.y, 0.1, 1.8))
	if amount > 1.0:
		reposition_camera(camera_2d.position.lerp(get_local_mouse_position(), 0.1))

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
