extends Control
class_name Radar

var range_band : ShipData.RangeBand = ShipData.RangeBand.MID
var nav_advantage : float = 0.0

func update_contacts(band : ShipData.RangeBand, adv : float) -> void:
	range_band = band
	nav_advantage = adv
	queue_redraw()

func _draw() -> void:
	var center : Vector2 = size * 0.5
	var max_r : float = minf(size.x, size.y) * 0.45

	# Radar background & 3 range rings (Close, Mid, Far)
	draw_circle(center, max_r, Color(0.04, 0.12, 0.10, 0.85))
	for ring_idx : int in [1, 2, 3]:
		draw_arc(center, max_r * (float(ring_idx) / 3.0), 0.0, TAU, 48, Color(0.2, 0.75, 0.55, 0.35), 1.0)
	draw_line(center - Vector2(max_r, 0), center + Vector2(max_r, 0), Color(0.2, 0.75, 0.55, 0.2), 1.0)
	draw_line(center - Vector2(0, max_r), center + Vector2(0, max_r), Color(0.2, 0.75, 0.55, 0.2), 1.0)

	# Player ship fixed in center
	draw_circle(center, 4.5, Color(0.3, 0.75, 1.0, 1.0))

	# Enemy blip: radius = range band, angle = nav_advantage (-90 deg ahead when player leads, behind when enemy leads)
	var band_radius_mult : float = 0.28
	match range_band:
		ShipData.RangeBand.CLOSE:
			band_radius_mult = 0.28
		ShipData.RangeBand.MID:
			band_radius_mult = 0.58
		ShipData.RangeBand.FAR:
			band_radius_mult = 0.88

	var norm_adv : float = clampf(nav_advantage / 100.0, -1.0, 1.0)
	# +1.0 advantage puts enemy dead ahead (-PI/2, in player's firing arc); -1.0 puts enemy behind (+PI/2)
	var blip_angle : float = lerpf(PI * 0.5, -PI * 0.5, (norm_adv + 1.0) * 0.5)
	var blip_pos : Vector2 = center + Vector2.from_angle(blip_angle) * (max_r * band_radius_mult)

	draw_circle(blip_pos, 5.0, Color(1.0, 0.3, 0.3, 1.0))
	draw_arc(blip_pos, 8.0, 0.0, TAU, 20, Color(1.0, 0.3, 0.3, 0.5), 1.0)