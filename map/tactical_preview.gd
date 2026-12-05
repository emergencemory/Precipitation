extends Node2D
class_name TacticalPreview

const COLOR_HIGH_HIT : Color = Color(0.24, 0.82, 0.50, 0.95)
const COLOR_MED_HIT : Color = Color(0.92, 0.66, 0.24, 0.95)
const COLOR_LOW_HIT : Color = Color(0.88, 0.28, 0.20, 0.95)
const COLOR_OW_WARN : Color = Color(0.96, 0.34, 0.18, 0.95)
const COLOR_BADGE_BG : Color = Color(0.07, 0.08, 0.10, 0.88)

var map_ref : TileMapLayer = null

var _shot_preview : Dictionary = {}          # Empty when hidden
var _overwatch_triggers : Array[Dictionary] = []
var _pulse_time : float = 0.0


func _process(delta : float) -> void:
	if _shot_preview.is_empty() and _overwatch_triggers.is_empty():
		return
	_pulse_time += delta
	queue_redraw()


func set_shot_preview(shooter_coord : Vector2i, target_coord : Vector2i, breakdown : Dictionary) -> void:
	if breakdown.is_empty():
		clear_shot_preview()
		return
	_shot_preview = {
		"shooter_coord": shooter_coord,
		"target_coord": target_coord,
		"breakdown": breakdown,
	}
	queue_redraw()


func clear_shot_preview() -> void:
	if not _shot_preview.is_empty():
		_shot_preview.clear()
		queue_redraw()


func set_overwatch_triggers(triggers : Array[Dictionary]) -> void:
	_overwatch_triggers = triggers
	queue_redraw()


func clear_all() -> void:
	_shot_preview.clear()
	_overwatch_triggers.clear()
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(map_ref):
		return
	var font : Font = ThemeDB.fallback_font
	if font == null:
		return

	_draw_overwatch_triggers(font)
	_draw_shot_preview(font)

func _draw_shot_preview(font : Font) -> void:
	if _shot_preview.is_empty():
		return

	var from_pos : Vector2 = map_ref.map_to_local(_shot_preview["shooter_coord"])
	var to_pos : Vector2 = map_ref.map_to_local(_shot_preview["target_coord"])
	var bd : Dictionary = _shot_preview["breakdown"]
	var is_valid : bool = bool(bd.get("valid", bd.get("has_los", false))) and not bool(bd.get("blocked", false))
	var hit_chance : float = float(bd.get("hit_chance", 0.0))
	var hit_pct : int = int(bd.get("hit_pct", roundi(hit_chance * 100.0)))

	var line_col : Color = COLOR_LOW_HIT
	if is_valid:
		line_col = COLOR_HIGH_HIT if hit_chance >= 0.65 else (COLOR_MED_HIT if hit_chance >= 0.35 else COLOR_LOW_HIT)

	# 1. Sightline & target ring
	if is_valid:
		draw_line(from_pos, to_pos, line_col, 1.6)
	else:
		draw_dashed_line(from_pos, to_pos, line_col, 1.4, 5.0)
	draw_arc(to_pos, 11.0, 0.0, TAU, 24, line_col, 1.6)

	# 2. 1st-shot hit % badge above target tile
	var headline : String = "%d%% HIT" % hit_pct if is_valid else str(bd.get("reason", "BLOCKED"))
	var subline : String = ""
	if is_valid:
		var parts : Array[String] = []

		var dropoff_str : String = str(bd.get("dropoff", ""))
		if not dropoff_str.is_empty() and not dropoff_str.begins_with("+0%"):
			parts.append("Dist %s" % dropoff_str)
		else:
			parts.append("Base 100%")

		var skill_str : String = str(bd.get("skill", ""))
		if not skill_str.is_empty() and skill_str != "+0%":
			parts.append("Skill %s" % skill_str)

		var cover_str : String = str(bd.get("cover", ""))
		if not cover_str.is_empty() and cover_str != "+0%":
			parts.append("Cover %s" % cover_str)

		var pen_str : String = str(bd.get("penetration", ""))
		if not pen_str.is_empty():
			parts.append("Pen %s" % pen_str)

		var hunker_str : String = str(bd.get("hunker", ""))
		if not hunker_str.is_empty():
			parts.append("Hunker %s" % hunker_str)

		subline = " · ".join(parts)

	var box_w : float = maxf(68.0, float(maxi(headline.length() * 6, subline.length() * 5)) + 14.0)
	var box_h : float = 24.0 if not subline.is_empty() else 15.0
	var box_pos : Vector2 = to_pos + Vector2(-box_w * 0.5, -16.0 - box_h)

	draw_rect(Rect2(box_pos, Vector2(box_w, box_h)), COLOR_BADGE_BG, true)
	draw_rect(Rect2(box_pos, Vector2(box_w, box_h)), line_col, false, 1.0)
	draw_string(font, box_pos + Vector2(0.0, 10.0), headline, HORIZONTAL_ALIGNMENT_CENTER, box_w, 10, line_col)
	if not subline.is_empty():
		draw_string(font, box_pos + Vector2(0.0, 20.0), subline, HORIZONTAL_ALIGNMENT_CENTER, box_w, 8, Color(0.86, 0.86, 0.90, 0.92))

func _draw_overwatch_triggers(font : Font) -> void:
	if _overwatch_triggers.is_empty():
		return

	var pulse : float = 0.5 + 0.5 * sin(_pulse_time * 6.0)
	var warn_col : Color = COLOR_OW_WARN
	warn_col.a = lerpf(0.55, 1.0, pulse)

	# Group triggers by trigger_coord in case multiple watchers cover the same tile
	var grouped : Dictionary = {}
	for trig : Dictionary in _overwatch_triggers:
		var t_coord : Vector2i = trig["trigger_coord"]
		var t_pos : Vector2 = map_ref.map_to_local(t_coord)
		var w_pos : Vector2 = map_ref.map_to_local(trig["watcher_coord"])

		# Dashed threat sightline from each enemy watcher to the exact trigger step
		draw_dashed_line(w_pos, t_pos, warn_col, 1.5, 4.0)
		draw_arc(w_pos, 9.0, 0.0, TAU, 16, warn_col, 1.2)

		if not grouped.has(t_coord):
			grouped[t_coord] = []
		(grouped[t_coord] as Array).append(trig)

	var placed_badges : Array[Rect2] = []
	var font_size : int = 9
	var line_height : float = 11.0
	var pad_x : float = 6.0
	var pad_y : float = 3.0

	for t_coord : Vector2i in grouped.keys():
		var t_pos : Vector2 = map_ref.map_to_local(t_coord)
		var list : Array = grouped[t_coord]

		# Match actual firing priority (_get_sorted_overwatchers_for_cell)
		list.sort_custom(func(a : Dictionary, b : Dictionary) -> bool:
			var wa : CrewData = a.get("watcher", null)
			var wb : CrewData = b.get("watcher", null)
			var id_a : int = wa.overwatch_order_id if is_instance_valid(wa) else 0
			var id_b : int = wb.overwatch_order_id if is_instance_valid(wb) else 0
			return id_a < id_b
		)

		# Warning diamond on the exact tile where Overwatch fires
		var r : float = lerpf(8.5, 11.0, pulse)
		var diamond := PackedVector2Array([
			t_pos + Vector2(0.0, -r),
			t_pos + Vector2(r, 0.0),
			t_pos + Vector2(0.0, r),
			t_pos + Vector2(-r, 0.0),
		])
		draw_colored_polygon(diamond, Color(0.96, 0.34, 0.18, 0.24))
		draw_polyline(diamond + PackedVector2Array([diamond[0]]), warn_col, 1.5)

		# Build 1 line for a single watcher, or a header + vertical stack of percentages for multiple
		var lines : Array[String] = []
		if list.size() == 1:
			lines.append("OVERWATCH! (~%d%%)" % roundi(float(list[0]["hit_chance"]) * 100.0))
		else:
			lines.append("%dx OVERWATCH!" % list.size())
			for trig : Dictionary in list:
				var watcher : CrewData = trig.get("watcher", null)
				var short_name : String = (
					watcher.crew_name.get_slice(" ", 0)
					if is_instance_valid(watcher) and not watcher.crew_name.is_empty() else
					"Enemy"
				)
				lines.append("%s: ~%d%%" % [short_name, roundi(float(trig["hit_chance"]) * 100.0)])

		var max_text_w : float = 0.0
		for line : String in lines:
			max_text_w = maxf(max_text_w, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)

		var badge_w : float = max_text_w + (pad_x * 2.0)
		var badge_h : float = (float(lines.size()) * line_height) + (pad_y * 2.0)
		var badge_rect := Rect2(t_pos + Vector2(-badge_w * 0.5, 13.0), Vector2(badge_w, badge_h))

		# Stack vertically if another trigger tile's badge overlaps this one
		for placed : Rect2 in placed_badges:
			if badge_rect.intersects(placed.grow(2.0)):
				badge_rect.position.y = placed.end.y + 3.0
		placed_badges.append(badge_rect)

		draw_rect(badge_rect, COLOR_BADGE_BG, true)
		draw_rect(badge_rect, warn_col, false, 1.0)
		for i : int in range(lines.size()):
			var text_y : float = badge_rect.position.y + pad_y + (float(i) * line_height) + 8.0
			var row_col : Color = warn_col if i == 0 else Color(0.95, 0.78, 0.68, 0.95)
			draw_string(font, Vector2(badge_rect.position.x, text_y), lines[i], HORIZONTAL_ALIGNMENT_CENTER, badge_rect.size.x, font_size, row_col)