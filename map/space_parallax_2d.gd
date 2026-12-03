extends Parallax2D
class_name SpaceParallax

const TILE_SIZE : Vector2 = Vector2(2048.0, 2048.0)
const SPEED_UPPER_LIMIT : float = 54.0
const SPEED_LOWER_LIMIT : float = 18.0
const BASE_LERP_RATE : float = 5.0 * 0.6
const TRAIL_DECAY_RATE : float = 4.5 * 0.5
const SURGE_DECAY_RATE : float = 420.0 * 0.5
const CRUISE_VELO_BASE : float = 36.0
const STREAK_THRESH : float = 65.0 * 0.4
const STREAK_LENGTH_SCALE : float = 0.14 * 2.0


var stars : Array[Dictionary] = []
var resolving_maneuvers : bool = false
var current_speed_mult : float = 1.0
var _target_speed_mult : float = 1.0
var _turn_twist_rad : float = 0.0
var _impulse_vel : Vector2 = Vector2.ZERO


func _ready() -> void:
	scroll_scale = Vector2(0.5, 0.5)
	repeat_size = TILE_SIZE
	repeat_times = 2
	z_index = -100

	for i : int in range(110):
		stars.append({
			"pos": Vector2(randf() * TILE_SIZE.x, randf() * TILE_SIZE.y),
			"speed": randf_range(SPEED_LOWER_LIMIT, SPEED_UPPER_LIMIT),
			"size": randf_range(1.0, 2.6),
			"alpha": randf_range(0.45, 0.95),
		})
	SignalBus.star_maneuver_updated.connect(_on_star_maneuver_updated)
	SignalBus.star_impulse_requested.connect(apply_impulse)


func set_maneuver_resolution(active : bool) -> void:
	

	resolving_maneuvers = active
	if not active:
		_target_speed_mult = 1.0
		_turn_twist_rad = 0.0


func apply_impulse(push_dir : Vector2, magnitude : float) -> void:
	if push_dir.length_squared() > 0.001:
		_impulse_vel += push_dir.normalized() * magnitude


func _process(delta : float) -> void:
	current_speed_mult = lerpf(current_speed_mult, _target_speed_mult, clampf(delta * BASE_LERP_RATE, 0.0, 1.0))
	if not resolving_maneuvers:
		_turn_twist_rad = lerpf(_turn_twist_rad, 0.0, clampf(delta * TRAIL_DECAY_RATE, 0.0, 1.0))

	# Decay any one-time recoil / impact / thrust surge impulse smoothly back to cruising
	_impulse_vel = _impulse_vel.move_toward(Vector2.ZERO, SURGE_DECAY_RATE * delta)

	# Ship faces RIGHT (+X), so forward cruising drifts stars LEFT (-X) twisted by maneuver turns
	var cruise_dir : Vector2 = Vector2.LEFT.rotated(_turn_twist_rad)

	for star : Dictionary in stars:
		var pos : Vector2 = star["pos"]
		var base_vel : Vector2 = cruise_dir * float(star["speed"]) * current_speed_mult
		pos += (base_vel + _impulse_vel) * delta
		pos.x = fposmod(pos.x, TILE_SIZE.x)
		pos.y = fposmod(pos.y, TILE_SIZE.y)
		star["pos"] = pos

	queue_redraw()


func _draw() -> void:
	var cruise_vel : Vector2 = Vector2.LEFT.rotated(_turn_twist_rad) * (CRUISE_VELO_BASE * current_speed_mult)
	var net_vel : Vector2 = cruise_vel + _impulse_vel
	var net_speed : float = net_vel.length()
	var streak_dir : Vector2 = net_vel.normalized() if net_speed > 0.01 else Vector2.LEFT
	var streak_len : float = maxf(0.0, (net_speed - STREAK_THRESH) * STREAK_LENGTH_SCALE)

	for star : Dictionary in stars:
		var pos : Vector2 = star["pos"]
		var sz : float = star["size"]
		var col : Color = Color(0.85, 0.92, 1.0, float(star["alpha"]))
		if streak_len > 1.5:
			draw_line(pos, pos - streak_dir * streak_len * (sz * 0.7), col, sz)
		else:
			draw_circle(pos, sz, col)


func _on_star_maneuver_updated(active : bool, turn_angle_rad : float, speed_mult : float) -> void:
	resolving_maneuvers = active
	_turn_twist_rad = turn_angle_rad
	_target_speed_mult = speed_mult
