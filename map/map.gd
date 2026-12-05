extends TileMapLayer
class_name Map

const ZOOM_IN_MAGNITUDE : float = 1.05
const ZOOM_OUT_MAGNITUDE : float = 0.95
const ZOOM_MIN : float = 0.1
const ZOOM_MAX : float = 1.8
const DRAG_THRESHOLD_PX : float = 8.0

# Station overlay tuning
const OVERLAY_Z_INDEX : int = 8
const PULSE_SPEED_NORMAL : float = 2.6
const PULSE_SPEED_CRITICAL : float = 5.2
const ALPHA_UNOCCUPIED_MIN : float = 0.22
const ALPHA_UNOCCUPIED_MAX : float = 0.52
const ALPHA_OCCUPIED : float = 0.10

const COLOR_HEALTHY : Color = Color(0.19, 0.71, 0.45)    # 100% HP: Muted green
const COLOR_DAMAGED : Color = Color(0.88, 0.62, 0.24)    #  50% HP: Weathered amber
const COLOR_CRITICAL : Color = Color(0.86, 0.28, 0.18)   #   1% HP: Rust red
const COLOR_DESTROYED : Color = Color(0.55, 0.14, 0.14)  #   0% HP: Dead crimson

const SYSTEM_ICONS : Dictionary[ShipData.SystemType, Texture2D] = {
	ShipData.SystemType.SENSORS: UIManager.SENSOR_ICON,
	ShipData.SystemType.GENERATOR: UIManager.GENERATOR_ICON,
	ShipData.SystemType.HELM: UIManager.PILOT_ICON,
	ShipData.SystemType.WEAPONS: UIManager.CROSSHAIR_ICON,
}

@export_group("Station Icons")
@export var helm_icon : Texture2D
@export var sensors_icon : Texture2D
@export var weapons_icon : Texture2D
@export var generators_icon : Texture2D

@onready var floor_layer : TileMapLayer = $Floor
@onready var space_parallax : SpaceParallax = $SpaceParallax
@onready var camera_2d : Camera2D = $Camera2D

var ship_data_ref : ShipData = null
var _drag_button_down : bool = false
var _is_dragging : bool = false
var _drag_distance : float = 0.0

# Touch pan & pinch state
var _touch_points : Dictionary[int, Vector2] = {}
var _is_touch_panning : bool = false
var _touch_drag_distance : float = 0.0
var _prev_pinch_distance : float = 0.0

var _station_overlay_root : Node2D = null
var _station_markers : Array[Dictionary] = []
var _fallback_icons : Dictionary = {}
var _pulse_time : float = 0.0
var _overlays_enabled : bool = true
var preview_overlay : TacticalPreview = null


func _ready() -> void:
	SignalBus.request_zoom.connect(_on_request_zoom)
	SignalBus.log_entry_appended.connect(func(_e : String, _r : bool) -> void: _rebuild_station_markers())

	_station_overlay_root = Node2D.new()
	_station_overlay_root.name = "StationOverlayRoot"
	_station_overlay_root.z_index = OVERLAY_Z_INDEX
	add_child(_station_overlay_root)
	preview_overlay = TacticalPreview.new()
	preview_overlay.name = "TacticalPreview"
	preview_overlay.z_index = OVERLAY_Z_INDEX + 2
	preview_overlay.map_ref = self
	add_child(preview_overlay)

	_build_fallback_icons()


func initialize(ship_data : ShipData = null) -> void:
	if ship_data == null:
		if OS.is_debug_build():
			printerr("Map initialize called with no ship data.")
		return
	ship_data_ref = ship_data
	_rebuild_station_markers()
	if OS.is_debug_build():
		print("Map initialized with ship data.")


func set_station_overlays_visible(active : bool) -> void:
	_overlays_enabled = active
	if is_instance_valid(_station_overlay_root):
		_station_overlay_root.visible = active


func _process(delta : float) -> void:
	if not visible or not _overlays_enabled or ship_data_ref == null or _station_markers.is_empty():
		return

	_pulse_time += delta

	for entry : Dictionary in _station_markers:
		var sprite : Sprite2D = entry["sprite"]
		var cell : CellData = entry["cell"]
		var sys_type : ShipData.SystemType = entry["sys_type"]

		if not is_instance_valid(sprite) or cell == null:
			continue

		var hp : float = float(ship_data_ref.system_hp.get(sys_type, 100.0))
		var base_color : Color = _get_condition_color(hp)
		var is_occupied : bool = cell.crew_member != null and CrewData.is_restrained_state(cell.crew_member.current_state)
		var is_critical : bool = hp > 0.0 and hp < 30.0

		var target_alpha : float = ALPHA_OCCUPIED * pow((ShipData.MAX_SYSTEM_HP / maxf(1.0, hp)), 2.0)
		var scale_pulse : float = 1.0

		if not is_occupied:
			var freq : float = PULSE_SPEED_CRITICAL if is_critical else PULSE_SPEED_NORMAL
			var wave : float = 0.5 + 0.5 * sin(_pulse_time * freq)
			target_alpha = lerpf(ALPHA_UNOCCUPIED_MIN, ALPHA_UNOCCUPIED_MAX * pow((ShipData.MAX_SYSTEM_HP / maxf(1.0, hp)), 2.0), wave)
			scale_pulse = lerpf(0.95, 1.24, wave)

		base_color.a = target_alpha
		sprite.modulate = base_color
		sprite.scale = Vector2(1.0, 1.0) * scale_pulse


func _rebuild_station_markers() -> void:
	for entry : Dictionary in _station_markers:
		var old_sprite : Sprite2D = entry.get("sprite", null)
		if is_instance_valid(old_sprite):
			old_sprite.queue_free()
	_station_markers.clear()

	if ship_data_ref == null or not is_instance_valid(_station_overlay_root) or not _overlays_enabled:
		return

	for cell : CellData in _extract_ship_cells(ship_data_ref):
		if cell == null or not ShipData.CELL_TO_SYSTEM_TYPE.has(cell.cell_type):
			continue

		var sys_type : ShipData.SystemType = ShipData.CELL_TO_SYSTEM_TYPE[cell.cell_type]
		var tex : Texture2D = _get_icon_for_system(sys_type)
		if tex == null:
			continue

		var marker : Sprite2D = Sprite2D.new()
		marker.texture = tex
		marker.centered = true
		marker.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		marker.position = map_to_local(cell.world_coords)
		_station_overlay_root.add_child(marker)

		_station_markers.append({
			"sprite": marker,
			"cell": cell,
			"sys_type": sys_type,
		})


func _extract_ship_cells(ship_data : ShipData) -> Array:
	for prop : String in ["cells", "ship_cells", "grid"]:
		var raw : Variant = ship_data.get(prop)
		if raw is Dictionary:
			return (raw as Dictionary).values()
		if raw is Array:
			return raw
	return []


func _get_condition_color(hp : float) -> Color:
	if hp <= 0.0:
		return COLOR_DESTROYED
	var hp_ratio : float = clampf(hp / ShipData.MAX_SYSTEM_HP, 0.0, 1.0)
	if hp_ratio >= 0.5:
		return COLOR_DAMAGED.lerp(COLOR_HEALTHY, (hp_ratio - 0.5) * 2.0)
	return COLOR_CRITICAL.lerp(COLOR_DAMAGED, hp_ratio * 2.0)


func _get_icon_for_system(sys_type : ShipData.SystemType) -> Texture2D:
	if SYSTEM_ICONS.has(sys_type):
		return SYSTEM_ICONS[sys_type]
	return null


func _on_match_state_changed(new_state : MatchManager.MatchState) -> void:
	match new_state:
		MatchManager.MatchState.SYSTEM_PHASE:
			set_station_overlays_visible(true)
		_:
			set_station_overlays_visible(false)


func _build_fallback_icons() -> void:
	_fallback_icons[ShipData.SystemType.HELM] = _rasterize_pattern([
		".......XX.......",
		"......XXXX......",
		".....XX..XX.....",
		"....XX....XX....",
		"...XX..XX..XX...",
		"..XX..XXXX..XX..",
		".XX..XX..XX..XX.",
		"XX..XX....XX..XX",
		"XX..XX....XX..XX",
		".XX..XX..XX..XX.",
		"..XX..XXXX..XX..",
		"...XX..XX..XX...",
		"....XX....XX....",
		".....XX..XX.....",
		"......XXXX......",
		".......XX.......",
	])
	_fallback_icons[ShipData.SystemType.SENSORS] = _rasterize_pattern([
		"......XXXX......",
		"....XX....XX....",
		"...X..XXXX..X...",
		"..X..X....X..X..",
		"....X..XX..X....",
		"......X..X......",
		".......XX.......",
		".......XX.......",
		"......XXXX......",
		".....XX..XX.....",
		"....XX....XX....",
		"...XXXXXXXXXX...",
		"..XX........XX..",
		"................",
		"................",
		"................",
	])
	_fallback_icons[ShipData.SystemType.WEAPONS] = _rasterize_pattern([
		".......XX.......",
		".......XX.......",
		"....XXXXXXXX....",
		"...XX..XX..XX...",
		"..XX........XX..",
		"..XX........XX..",
		"..XX...XX...XX..",
		"XXXXXX.XX.XXXXXX",
		"XXXXXX.XX.XXXXXX",
		"..XX...XX...XX..",
		"..XX........XX..",
		"..XX........XX..",
		"...XX..XX..XX...",
		"....XXXXXXXX....",
		".......XX.......",
		".......XX.......",
	])
	_fallback_icons[ShipData.SystemType.GENERATOR] = _rasterize_pattern([
		"........XXX.....",
		".......XXX......",
		"......XXX.......",
		".....XXX........",
		"....XXX.........",
		"...XXXXXXXXX....",
		"........XXX.....",
		".......XXX......",
		"......XXX.......",
		".....XXX........",
		"....XXX.........",
		"...XXX..........",
		"..XXX...........",
		"................",
		"................",
		"................",
	])


func _rasterize_pattern(rows : Array[String]) -> ImageTexture:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y : int in range(mini(16, rows.size())):
		var row : String = rows[y]
		for x : int in range(mini(16, row.length())):
			if row[x] == "X":
				img.set_pixel(x, y, Color.WHITE)
	return ImageTexture.create_from_image(img)


func reposition_camera(pos : Vector2) -> void:
	if is_instance_valid(camera_2d):
		camera_2d.position = Vector2(
			clampf(pos.x, -2000.0, 2000.0),
			clampf(pos.y, -2000.0, 2000.0)
		)


func _unhandled_input(event : InputEvent) -> void:
	if not visible or not is_instance_valid(camera_2d) or not camera_2d.is_current():
		return

	# Ignore synthetic mouse events generated by Emulate Mouse From Touch
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return

	# 1. Touch pan & 2-finger pinch zoom
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_touch_points[touch.index] = touch.position
			if _touch_points.size() == 1:
				_is_touch_panning = false
				_touch_drag_distance = 0.0
				_prev_pinch_distance = 0.0
			elif _touch_points.size() == 2:
				_is_touch_panning = true
				var pts : Array[Vector2] = _touch_points.values()
				_prev_pinch_distance = pts[0].distance_to(pts[1])
				get_viewport().set_input_as_handled()
		else:
			_touch_points.erase(touch.index)
			if _touch_points.size() < 2:
				_prev_pinch_distance = 0.0
			if _touch_points.is_empty():
				var was_touch_panning : bool = _is_touch_panning
				_is_touch_panning = false
				_touch_drag_distance = 0.0
				if was_touch_panning:
					get_viewport().set_input_as_handled()
		return

	if event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		_touch_points[drag.index] = drag.position

		if _touch_points.size() == 1:
			_touch_drag_distance += drag.relative.length()
			if not _is_touch_panning and _touch_drag_distance >= DRAG_THRESHOLD_PX:
				_is_touch_panning = true
			if _is_touch_panning:
				reposition_camera(camera_2d.position - (drag.relative / (camera_2d.zoom * 0.8)))
				get_viewport().set_input_as_handled()
		elif _touch_points.size() >= 2:
			_is_touch_panning = true
			var pts : Array[Vector2] = _touch_points.values()
			var new_dist : float = pts[0].distance_to(pts[1])
			if _prev_pinch_distance > 10.0 and new_dist > 10.0:
				var factor : float = clampf(new_dist / _prev_pinch_distance, 0.85, 1.15)
				camera_2d.zoom *= factor
				camera_2d.zoom = Vector2(
					clampf(camera_2d.zoom.x, ZOOM_MIN, ZOOM_MAX),
					clampf(camera_2d.zoom.y, ZOOM_MIN, ZOOM_MAX)
				)
			_prev_pinch_distance = new_dist
			reposition_camera(camera_2d.position - (drag.relative * 0.5 / (camera_2d.zoom * 0.8)))
			get_viewport().set_input_as_handled()
		return

	# 2. Mouse middle/right drag panning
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
			if was_dragging:
				get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseMotion and _drag_button_down:
		_drag_distance += event.relative.length()
		if not _is_dragging and _drag_distance >= DRAG_THRESHOLD_PX:
			_is_dragging = true
		if _is_dragging:
			reposition_camera(camera_2d.position - (event.relative / (camera_2d.zoom * 0.8)))
			get_viewport().set_input_as_handled()
		return

	# 3. Directional keyboard / controller camera pan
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
	camera_2d.zoom = Vector2(clampf(camera_2d.zoom.x, ZOOM_MIN, ZOOM_MAX), clampf(camera_2d.zoom.y, ZOOM_MIN, ZOOM_MAX))
	if amount > 1.0 and GlobalSettings.current_control_mode != GlobalSettings.ControlMode.TOUCH:
		reposition_camera(camera_2d.position.lerp(get_local_mouse_position(), 0.1))