extends Parallax2D
class_name SpaceParallax

const TILE_SIZE := Vector2(2048.0, 2048.0)

var stars : Array[Dictionary] = []
var resolving_maneuvers : bool = false
var current_speed_mult : float = 1.0
var swirl_angle : float = 0.0

func _ready() -> void:
	scroll_scale = Vector2(0.5, 0.5)
	repeat_size = TILE_SIZE
	repeat_times = 6
	z_index = -100

	for i : int in range(110):
		stars.append({
			"pos": Vector2(randf() * TILE_SIZE.x, randf() * TILE_SIZE.y),
			"speed": randf_range(14.0, 48.0),
			"size": randf_range(1.0, 2.6),
			"alpha": randf_range(0.45, 0.95),
		})

func set_maneuver_resolution(active : bool) -> void:
	resolving_maneuvers = active

func _process(delta : float) -> void:
	var target_speed : float = 28.0 if resolving_maneuvers else 1.0
	current_speed_mult = lerpf(current_speed_mult, target_speed, delta * 4.5)

	if resolving_maneuvers:
		swirl_angle += delta * 3.4
	else:
		swirl_angle = lerpf(swirl_angle, 0.0, delta * 3.0)

	var drift_dir := Vector2(-1.0, sin(swirl_angle) * 0.45).normalized()

	for star : Dictionary in stars:
		var pos : Vector2 = star["pos"]
		pos += drift_dir * float(star["speed"]) * current_speed_mult * delta
		# Wrap cleanly within TILE_SIZE so Parallax2D.repeat_size tiles seamlessly
		pos.x = fposmod(pos.x, TILE_SIZE.x)
		pos.y = fposmod(pos.y, TILE_SIZE.y)
		star["pos"] = pos

	queue_redraw()

func _draw() -> void:
	var streak_len : float = maxf(0.0, (current_speed_mult - 2.0) * 2.4)
	var drift_dir := Vector2(-1.0, sin(swirl_angle) * 0.45).normalized()

	for star : Dictionary in stars:
		var pos : Vector2 = star["pos"]
		var sz : float = star["size"]
		var col := Color(0.85, 0.92, 1.0, float(star["alpha"]))
		if streak_len > 1.0:
			draw_line(pos, pos - drift_dir * streak_len * (sz * 0.7), col, sz)
		else:
			draw_circle(pos, sz, col)
