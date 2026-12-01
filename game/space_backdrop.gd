extends Control
class_name SpaceBackdrop

#TODO
#PhaseManager._on_resolve_phase_requested(), toggle space_backdrop.set_maneuver_resolution(true) at the start of resolution and space_backdrop.set_maneuver_resolution(false) once the beat finishes, and pass nav_advantage

@export var enemy_ship_texture : Texture2D = preload("res://map/green_ship.png")

var stars : Array[Dictionary] = []
var resolving_maneuvers : bool = false
var current_speed_mult : float = 1.0
var swirl_angle : float = 0.0
var nav_advantage : float = 0.0
var swing_time : float = 0.0
var show_enemy_indicator : bool = true

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i : int in range(90):
		stars.append({
			"pos": Vector2(randf() * 1920.0, randf() * 1080.0),
			"speed": randf_range(12.0, 45.0),
			"size": randf_range(1.0, 2.5),
		})

func set_maneuver_resolution(active : bool) -> void:
	resolving_maneuvers = active

func set_nav_advantage(adv : float) -> void:
	nav_advantage = adv

func set_system_phase_active(active : bool) -> void:
	show_enemy_indicator = active
	queue_redraw()

func _process(delta : float) -> void:
	var target_speed : float = 26.0 if resolving_maneuvers else 1.0
	current_speed_mult = lerpf(current_speed_mult, target_speed, delta * 4.5)
	if resolving_maneuvers:
		swirl_angle += delta * 3.2
	else:
		swirl_angle = lerpf(swirl_angle, 0.0, delta * 3.0)

	swing_time += delta * (5.5 if resolving_maneuvers else 1.4)

	var view_size : Vector2 = get_viewport_rect().size
	var drift_dir := Vector2(-1.0, sin(swirl_angle) * 0.45).normalized()

	for star : Dictionary in stars:
		var pos : Vector2 = star["pos"]
		pos += drift_dir * float(star["speed"]) * current_speed_mult * delta
		if pos.x < -40.0:
			pos.x = view_size.x + 20.0
			pos.y = randf() * view_size.y
		elif pos.x > view_size.x + 40.0:
			pos.x = -20.0
		if pos.y < -40.0:
			pos.y = view_size.y + 20.0
		elif pos.y > view_size.y + 40.0:
			pos.y = -20.0
		star["pos"] = pos

	queue_redraw()

func _draw() -> void:
	var view_size : Vector2 = get_viewport_rect().size
	var streak_len : float = maxf(0.0, (current_speed_mult - 2.0) * 2.2)
	var drift_dir := Vector2(-1.0, sin(swirl_angle) * 0.45).normalized()

	for star : Dictionary in stars:
		var pos : Vector2 = star["pos"]
		var sz : float = star["size"]
		if streak_len > 1.0:
			draw_line(pos, pos - drift_dir * streak_len * (sz * 0.7), Color(0.85, 0.92, 1.0, 0.75), sz)
		else:
			draw_circle(pos, sz, Color(0.85, 0.92, 1.0, 0.7))

	# Border-pegged enemy ship silhouette during System Phase
	if show_enemy_indicator:
		# Advantage > 0 swings right (player advantage); < 0 swings left (enemy advantage)
		var norm_adv : float = clampf(nav_advantage / 100.0, -1.0, 1.0)
		var swing_amp : float = 48.0 if resolving_maneuvers else 10.0
		var swing_offset : float = sin(swing_time) * swing_amp
		var x_pos : float = clampf((view_size.x * 0.5) + (norm_adv * view_size.x * 0.34) + swing_offset, 48.0, view_size.x - 48.0)
		var anchor := Vector2(x_pos, 26.0)

		if enemy_ship_texture != null:
			var tex_size : Vector2 = enemy_ship_texture.get_size() * 0.5
			draw_texture_rect(enemy_ship_texture, Rect2(anchor - tex_size * 0.5, tex_size), false, Color(1.0, 0.45, 0.45, 0.95))
		else:
			# Fallback tactical chevron pegged to the top border
			var pts := PackedVector2Array([
				anchor + Vector2(0, 12),
				anchor + Vector2(-16, -8),
				anchor + Vector2(0, -3),
				anchor + Vector2(16, -8),
			])
			draw_colored_polygon(pts, Color(1.0, 0.35, 0.35, 0.95))