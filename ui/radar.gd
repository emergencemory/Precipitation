extends Control
class_name Radar

const BOW_CONE_HALF_ANGLE_RAD : float = deg_to_rad(37.5)

var range_band : ShipData.RangeBand = ShipData.RangeBand.MID
var desired_enemy_range : ShipData.RangeBand = ShipData.RangeBand.MID
var nav_advantage : float = 0.0
var enemy_bearing_rad : float = -PI * 0.5
var radar_norm_pos : Vector2 = Vector2(-0.88, 0.0)

# Transient yellow gunfire blips: { start, end, elapsed, delay, duration, radius, is_railgun }
var _gunfire_blips : Array[Dictionary] = []

# Persistent red flashing torpedoes: { id, from_player, current_r, target_r, bearing_rad, turns_left }
var _torpedo_blips : Array[Dictionary] = []


func _ready() -> void:
	SignalBus.tactical_kinematics_updated.connect(_on_tactical_kinematics_updated)
	SignalBus.radar_volley_fired.connect(_on_radar_volley_fired)
	SignalBus.radar_torpedoes_updated.connect(_on_radar_torpedoes_updated)


func update_contacts(band : ShipData.RangeBand, adv : float, enemy_range_order : ShipData.RangeBand = ShipData.RangeBand.MID) -> void:
	var changed : bool = (band != range_band) or not is_equal_approx(adv, nav_advantage) or (enemy_range_order != desired_enemy_range)
	range_band = band
	nav_advantage = adv
	desired_enemy_range = enemy_range_order
	if changed:
		queue_redraw()


func _process(delta : float) -> void:
	var needs_redraw : bool = not _torpedo_blips.is_empty()

	# Advance transient PDC and Railgun yellow blips
	for i : int in range(_gunfire_blips.size() - 1, -1, -1):
		var blip : Dictionary = _gunfire_blips[i]
		blip["elapsed"] = float(blip["elapsed"]) + delta
		var active_time : float = float(blip["elapsed"]) - float(blip["delay"])
		if active_time >= float(blip["duration"]):
			_gunfire_blips.remove_at(i)
		needs_redraw = true

	# Smoothly glide torpedo blips when they advance 1 range ring per resolution
	for torp : Dictionary in _torpedo_blips:
		var cur_r : float = float(torp["current_r"])
		var tgt_r : float = float(torp["target_r"])
		if not is_equal_approx(cur_r, tgt_r):
			torp["current_r"] = move_toward(cur_r, tgt_r, 0.75 * delta)

	if needs_redraw:
		queue_redraw()


func _draw() -> void:
	var center : Vector2 = size * 0.5 + Vector2(0.0, 8.0)
	var max_r : float = minf(size.x, size.y - 18.0) * 0.44
	var font : Font = ThemeDB.fallback_font

	# 1. Radar background, 3 range rings (Close, Mid, Far), and crosshairs
	draw_circle(center, max_r, Color(0.04, 0.12, 0.10, 0.85))
	for ring_idx : int in [1, 2, 3]:
		draw_arc(center, max_r * (float(ring_idx) / 3.0), 0.0, TAU, 48, Color(0.2, 0.75, 0.55, 0.35), 1.0)
	draw_line(center - Vector2(max_r, 0), center + Vector2(max_r, 0), Color(0.2, 0.75, 0.55, 0.2), 1.0)
	draw_line(center - Vector2(0, max_r), center + Vector2(0, max_r), Color(0.2, 0.75, 0.55, 0.2), 1.0)

	# 2. Forward bow cone lines pointing to upper-left and upper-right edges
	var up_angle : float = -PI * 0.5
	draw_line(center, center + Vector2.from_angle(up_angle - BOW_CONE_HALF_ANGLE_RAD) * max_r, Color(0.35, 0.90, 1.0, 0.45), 1.5)
	draw_line(center, center + Vector2.from_angle(up_angle + BOW_CONE_HALF_ANGLE_RAD) * max_r, Color(0.35, 0.90, 1.0, 0.45), 1.5)

# 3. Range Band & Nav Advantage readout at top of radar screen
	var adv_int : int = roundi(nav_advantage)
	var adv_sign : String = "+" if adv_int > 0 else ""
	var band_str : String = ShipData.RangeBand.keys()[range_band]
	var adv_color : Color = Color(0.4, 1.0, 0.65) if adv_int > 5 else (Color(1.0, 0.42, 0.42) if adv_int < -5 else Color(0.85, 0.92, 0.95))
	if font != null:
		draw_string(
			font,
			Vector2(0.0, 13.0),
			"%s  •  ADV %s%d" % [band_str, adv_sign, adv_int],
			HORIZONTAL_ALIGNMENT_CENTER,
			size.x,
			11,
			adv_color
		)
	# 4. Player ship fixed in center
	draw_circle(center, 4.5, Color(0.3, 0.75, 1.0, 1.0))

	# 5. Enemy blip & desired-range directional vector
	var blip_pos : Vector2 = center + (radar_norm_pos * max_r)
	draw_circle(blip_pos, 5.0, Color(1.0, 0.3, 0.3, 1.0))

	var radial_out : Vector2 = (blip_pos - center).normalized()
	if radial_out.length_squared() < 0.01:
		radial_out = Vector2.UP

	var intent_dir : Vector2 = Vector2(-radial_out.y, radial_out.x)
	if desired_enemy_range < range_band:
		intent_dir = -radial_out
	elif desired_enemy_range > range_band:
		intent_dir = radial_out

	var tip : Vector2 = blip_pos + intent_dir * 13.0
	draw_line(blip_pos + intent_dir * 6.0, tip, Color(1.0, 0.55, 0.35, 0.95), 1.8)
	draw_line(tip, tip - intent_dir.rotated(0.55) * 5.5, Color(1.0, 0.55, 0.35, 0.95), 1.8)
	draw_line(tip, tip - intent_dir.rotated(-0.55) * 5.5, Color(1.0, 0.55, 0.35, 0.95), 1.8)

	# 6. Transient yellow PDC & Railgun projectile blips
	for blip : Dictionary in _gunfire_blips:
		var active_time : float = float(blip["elapsed"]) - float(blip["delay"])
		if active_time < 0.0:
			continue
		var t : float = clampf(active_time / maxf(0.01, float(blip["duration"])), 0.0, 1.0)
		var norm_p : Vector2 = (blip["start"] as Vector2).lerp(blip["end"] as Vector2, t)
		if norm_p.length() > 1.04:
			continue
		var screen_p : Vector2 = center + (norm_p * max_r)
		var alpha : float = 1.0 #- maxf(0.0, (t - 0.78) / 0.22)
		var col := Color(1.0, 0.92, 0.28, alpha)
		draw_circle(screen_p, float(blip["radius"]), col)

# 7. Persistent flashing Torpedo blips (Green = Player, Red = Enemy)
	var flash_pulse : float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.016)

	for torp : Dictionary in _torpedo_blips:
		var is_friendly : bool = bool(torp.get("from_player", false))
		var torp_col : Color = (
			Color(0.28, 1.0, 0.52, lerpf(0.40, 1.0, flash_pulse))
			if is_friendly else
			Color(1.0, 0.20, 0.20, lerpf(0.35, 1.0, flash_pulse))
		)
		var ring_col : Color = (
			Color(0.35, 1.0, 0.62, lerpf(0.18, 0.78, flash_pulse))
			if is_friendly else
			Color(1.0, 0.35, 0.25, lerpf(0.15, 0.75, flash_pulse))
		)

		var r_norm : float = clampf(float(torp["current_r"]), 0.0, 1.0)
		var bearing : float = float(torp["bearing_rad"])
		var torp_pos : Vector2 = center + Vector2.from_angle(bearing - PI * 0.5) * (r_norm * max_r)
		draw_circle(torp_pos, 3.6, torp_col)
		draw_arc(torp_pos, 6.2 + flash_pulse * 2.0, 0.0, TAU, 16, ring_col, 1.2)
		if font != null:
			var turns_left : int = int(torp.get("turns_left", 1))
			draw_string(font, torp_pos + Vector2(6.0, -4.0), str(turns_left), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, torp_col)


func _project_ray_to_radar_edge(origin : Vector2, pass_through : Vector2) -> Vector2:
	var dir : Vector2 = pass_through - origin
	if dir.length_squared() < 0.0001:
		dir = Vector2.UP
	else:
		dir = dir.normalized()

	# Ray-circle intersection for |origin + dir * s|^2 = 1.0
	var b : float = origin.dot(dir)
	var c : float = origin.length_squared() - 1.0
	var disc : float = maxf(0.0, (b * b) - c)
	var s : float = -b + sqrt(disc)
	return origin + dir * s


func _on_radar_volley_fired(weapon_type : ShipData.ShipWeaponType, from_player : bool, target_norm_pos : Vector2, did_hit : bool) -> void:
	var origin : Vector2 = Vector2.ZERO if from_player else radar_norm_pos
	var dest : Vector2 = target_norm_pos if from_player else Vector2.ZERO
	var shot_vec : Vector2 = dest - origin
	if shot_vec.length_squared() < 0.0001:
		shot_vec = Vector2.UP
	var shot_dir : Vector2 = shot_vec.normalized()
	var perp : Vector2 = Vector2(-shot_dir.y, shot_dir.x)

	match weapon_type:
		ShipData.ShipWeaponType.PDC:
			# 8 small yellow blips; stray rounds & misses streak past the target all the way to the radar edge
			for i : int in range(8):
				var passes_by : bool = (not did_hit) or (i % 2 == 1)
				var lateral_spread : float = randf_range(-0.07, 0.07) if (did_hit and not passes_by) else randf_range(-0.14, 0.14)
				var start_point : Vector2 = origin + perp * randf_range(-0.02, 0.02)
				var aim_point : Vector2 = dest + (perp * lateral_spread)
				var end_point : Vector2 = _project_ray_to_radar_edge(start_point, aim_point) if passes_by else aim_point
				var travel_dist : float = maxf(0.15, start_point.distance_to(end_point))
				var speed : float = randf_range(2.2, 2.8)

				_gunfire_blips.append({
					"start": start_point,
					"end": end_point,
					"elapsed": 0.0,
					"delay": float(i) * 0.035,
					"duration": travel_dist / speed,
					"radius": 2.0,
					"is_railgun": false,
				})

		ShipData.ShipWeaponType.RAILGUN:
			# Single fast yellow blip that stops on hit or streaks past the target to the radar edge on miss
			var end_point : Vector2 = dest
			if not did_hit:
				var miss_side : float = -1.0 if randf() < 0.5 else 1.0
				var miss_aim : Vector2 = dest + (perp * miss_side * 0.09)
				end_point = _project_ray_to_radar_edge(origin, miss_aim)
			var travel_dist : float = maxf(0.15, origin.distance_to(end_point))

			_gunfire_blips.append({
				"start": origin,
				"end": end_point,
				"elapsed": 0.0,
				"delay": 0.0,
				"duration": travel_dist / 3.8,
				"radius": 2.6,
				"is_railgun": true,
			})

	queue_redraw()


func _on_radar_torpedoes_updated(torpedoes : Array[Dictionary]) -> void:
	# Preserve smooth radial interpolation for existing torpedoes by ID
	var prev_r_by_id : Dictionary = {}
	for existing : Dictionary in _torpedo_blips:
		prev_r_by_id[existing["id"]] = existing["current_r"]

	_torpedo_blips.clear()
	for t : Dictionary in torpedoes:
		var tid : Variant = t["id"]
		var target_r : float = float(t["current_r"])
		var start_r : float = float(prev_r_by_id.get(tid, t.get("spawn_r", target_r)))
		_torpedo_blips.append({
			"id": tid,
			"from_player": bool(t["from_player"]),
			"current_r": start_r,
			"target_r": target_r,
			"bearing_rad": float(t["bearing_rad"]),
			"turns_left": int(t["turns_left"]),
		})
	queue_redraw()


func _on_tactical_kinematics_updated(new_bearing_rad : float, new_advantage : float, new_radar_pos : Vector2) -> void:
	enemy_bearing_rad = new_bearing_rad
	nav_advantage = new_advantage
	radar_norm_pos = new_radar_pos
	queue_redraw()