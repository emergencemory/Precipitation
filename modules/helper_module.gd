extends RefCounted
class_name HelperModule

enum Op {
	EQUAL,
	NOT_EQUAL,
	GREATER,
	LESS,
	GREATER_EQUAL,
	LESS_EQUAL,
	EXISTS,
	NOT_EXISTS,
	IN,
	NOT_IN,
}


const INVALID_POS_INT : Vector2i = Vector2i(-99999, -99999)
const INVALID_POS_FLOAT : Vector2 = Vector2(-99999.0, -99999.0)

const CHARS : String = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-"


static func compare(actual, op : Op, expected) -> bool:
	#if OS.is_debug_build():
	#	print("Comparing actual: ", actual, " with expected: ", expected, " using operator: ", op)
	match op:
		Op.EQUAL:
			return actual == expected
		Op.NOT_EQUAL:
			return actual != expected
		Op.GREATER:
			return actual > expected
		Op.LESS:
			return actual < expected
		Op.GREATER_EQUAL:
			return actual >= expected
		Op.LESS_EQUAL:
			return actual <= expected
		Op.EXISTS:
			if not actual:
				return false
			return true
		Op.NOT_EXISTS:
			if not actual:
				return true
			return false
		Op.IN:
			if expected is Array:
				if actual in expected: # .has()
					return true
			if actual is Array:
				if expected in actual: # .has()
					return true
			return false
		Op.NOT_IN:
			if expected is Array:
				if actual not in expected: # .has()
					return true
			if actual is Array:
				if expected not in actual: # .has()
					return true
			return false
	return false

static func find_nearest_from_array(pos: Vector2, arr: Array) -> Dictionary:#, team := -1) -> Dictionary:
	var best_dist := INF
	var best := {}

	for entry in arr:
		#if team != -1 and entry.get("team", -1) == team:
		#	continue

		var d = pos.distance_to(entry["position"])
		if d < best_dist:
			best_dist = d
			best = entry

	return best

static func get_random_string(_length : int = 32) -> String:
	var result : String = ""
	for i in range(_length):
		result += CHARS[randi() % CHARS.length()]
	return result



static func normalize_enum(value, enum_ref : Dictionary, default_value: int) -> int:
	if value == null:
		return default_value
	var int_value : int
	match typeof(value):
		TYPE_INT:
			int_value = value
		TYPE_FLOAT:
			int_value = int(value)
		TYPE_STRING:
			if value.is_valid_int():
				int_value = int(value)
			elif value.is_valid_float():
				int_value = int(float(value))
			else:
				if OS.is_debug_build():
					printerr("Invalid enum value: " + str(value))
				return default_value
		_:
			if OS.is_debug_build():
				printerr("Invalid enum value: " + str(value))
			return default_value
	if int_value in enum_ref.values():
		return int_value
	return default_value

