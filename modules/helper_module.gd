extends RefCounted
class_name HelperModule

enum ComparisonType {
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


#const INVALID_POS_INT : Vector2i = Vector2i(-99999, -99999)
#const INVALID_POS_FLOAT : Vector2 = Vector2(-99999.0, -99999.0)

const CHARS : String = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-"



static func compare(actual : Variant, op : ComparisonType, expected : Variant) -> bool:
	#if OS.is_debug_build():
	print("Comparing actual: ", actual, " with expected: ", expected, " using operator: ", op)
	match op:
		ComparisonType.EQUAL:
			if actual == null and expected == null:
				return true
			return actual == expected
		ComparisonType.NOT_EQUAL:
			if actual == null and expected != null:
				return true
			return actual != expected
		ComparisonType.GREATER:
			return actual > expected
		ComparisonType.LESS:
			return actual < expected
		ComparisonType.GREATER_EQUAL:
			return actual >= expected
		ComparisonType.LESS_EQUAL:
			return actual <= expected
		ComparisonType.EXISTS:
			if not actual:
				return false
			return true
		ComparisonType.NOT_EXISTS:
			if not actual:
				return true
			return false
		ComparisonType.IN:
			if not actual or not expected:
				return false
			if expected is Array:
				if actual in expected: # .has()
					return true
			if actual is Array:
				if expected in actual: # .has()
					return true
			return false
		ComparisonType.NOT_IN:
			if not actual or not expected:
				return true
			if expected is Array:
				if actual not in expected: # .has()
					return true
			if actual is Array:
				if expected not in actual: # .has()
					return true
			return false
		_:
			printerr("⛔ERROR: Unknown comparison operator: ", op)
	return false

static func find_nearest_from_array(pos: Vector2, arr: Array) -> Dictionary:#, team := -1) -> Dictionary:
	var best_dist : float = INF
	var best : Dictionary = {}

	for _entry : Variant in arr:
		if not _entry is Dictionary:
			continue
		var entry : Dictionary = _entry
		var entry_pos : Vector2 = entry.get("position", WorldModule.INVALID_POS_V2)
		var d : float = pos.distance_to(entry_pos)
		if d < best_dist:
			best_dist = d
			best = entry

	return best

static func get_random_string(_length : int = 32) -> String:
	var result : String = ""
	for i : int in range(_length):
		result += CHARS[randi() % CHARS.length()]
	return result

static func deterministic_randi(min_value : int = -2147483648, max_value : int = 2147483647, deterministic_var : Variant = 0, salt : int = 0) -> int:
	var result : int = 0
	if deterministic_var == null or min_value > max_value:
		if OS.is_debug_build():
			printerr("deterministic_randi called with max: " + str(max_value) + ", min: " + str(min_value) + ", var: " + str(deterministic_var) + ", returning lowest")
			print_stack()
		return mini(max_value, min_value)
	else:
		var range_size : int = max_value - min_value + 1
		result = hash([Globals.rng_seed, deterministic_var, salt])
		result = min_value + result % range_size
	return result

static func normalize_numbers(value : Variant) -> Variant:
	if typeof(value) == TYPE_STRING:
		# Try integer first
		var value_string : String = value
		if value_string.is_valid_int():
			return int(value_string)
		elif value_string.is_valid_float():
			return float(value_string)
		else:
			return value
	if typeof(value) == TYPE_FLOAT:
		var value_float : float = value
		if step_decimals(value_float) == 0:
			return int(value_float)
		else:
			return value
	elif typeof(value) == TYPE_DICTIONARY:
		var value_keys : Array = normalize_numbers(value.keys())
		var value_values : Array = normalize_numbers(value.values())
		var value_dict : Dictionary = {}
		for i : int in range(value_keys.size()):
			value_dict[value_keys[i]] = value_values[i]
		
		
		#for key : Variant in value_dict.keys():
		#	value[key] = normalize_numbers(value_dict[key])
		return value_dict
	elif typeof(value) == TYPE_ARRAY:
		var value_array : Array = value
		for i : int in range(value_array.size()):
			value[i] = normalize_numbers(value_array[i])
		return value
	else:
		return value

static func normalize_json(data: Dictionary) -> Dictionary:
		var string_response : String = JSON.stringify(data)
		var json_response : String = string_response.replace("<null>", "null")
		var parse_result : Variant = JSON.parse_string(json_response)
		if parse_result is Dictionary:
			parse_result = normalize_numbers(parse_result)
		else:
			if OS.is_debug_build():
				printerr("⛔ERROR: Failed to parse JSON string: ", json_response, " with result: ", parse_result)
			return {}

		return parse_result

#static func normalize_enum(value, enum_ref : Dictionary, default_value: int) -> int:
#	if value == null:
#		return default_value
#	var int_value : int
#	match typeof(value):
#		TYPE_INT:
#			int_value = value
#		TYPE_FLOAT:
#			int_value = int(value)
#		TYPE_STRING:
#			if value.is_valid_int():
#				int_value = int(value)
#			elif value.is_valid_float():
#				int_value = int(float(value))
#			else:
#				if OS.is_debug_build():
#					printerr("Invalid enum value: " + str(value))
#				return default_value
#		_:
#			if OS.is_debug_build():
#				printerr("Invalid enum value: " + str(value))
#			return default_value
#	if int_value in enum_ref.values():
#		return int_value
#	return default_value

#static func apply_operation(value : Variant, op : OpType, operand : Variant, value_type : ValueType = ValueType.FLAT, value_type_1 : Variant = null, value_type_2 : Variant = null) -> Variant:
#	match value_type:
#		ValueType.FLAT:
#			pass
#		ValueType.MULT_SP_FLAT, ValueType.MULT_NET_POWER, ValueType.MULT_DAMAGE_DEALT: #operand * value 1
#			if value_type_1 != null:
#				operand *= value_type_1
#		ValueType.MULT_SP_OVER_MAX: 
#			if value_type_1 != null and value_type_2 != null and value_type_2 != 0:
#				#if value_type_1 is int:
#				#	value_type_1 = float(value_type_1)
#				#if value_type_2 is int:
#				#	value_type_2 = float(value_type_2)
#				
#				operand *= (0.05 + (0.95 * (value_type_1 / value_type_2)))
#		ValueType.MULT_HP_UNDER_MAX: 
#			if value_type_1 != null and value_type_2 != null and value_type_2 != 0:
#				operand *= (value_type_2 - value_type_1)
#		ValueType.MULT_STACK_PWR_EFFICIENCY, ValueType.MULT_SP_NUM_IN_STACK: 
#			if value_type_1 != null and value_type_2 != null:
#				operand *= (value_type_2 * value_type_1)
#	
#	match op:
#		OpType.NULL:
#			return value
#		OpType.ADD:
#			return value + operand
#		OpType.MULTIPLY:
#			return value * operand
#	return value
#
#
#static func apply_filter(received_targets : Array[UnitStack], filters : Array[Filter], filter_type : SelectionType, other_stack : UnitStack = null) -> Array[UnitStack]:
#	var potential_targets: Array[UnitStack] = received_targets.duplicate()
#	if potential_targets.size() == 0:
#		#printerr("💡NOTE: Apply Filter - No potential targets provided: ", received_targets, ", returning empty array")
#		return []
#	var valid_targets: Array[UnitStack] = []
#	if filters.size() == 0:
#		#print("💡NOTE: Apply Filter - No filters provided, returning potential targets: ", potential_targets)
#		return potential_targets
#	for filter in filters:			
#		var filtered_units: Array[UnitStack] = []
#		var filter_data : Dictionary = FILTERS.get(filter, {})
#		var attribute : AttributeType = AttributeType.NAME
#		var _attribute : Variant = filter_data.get(AttributeType.ATTRIBUTE, AttributeType.RACE)
#		if _attribute is int and _attribute in AttributeType.values():
#			attribute = _attribute
#		else:
#			printerr("⛔ERROR: Apply Filter - Invalid attribute: ", _attribute, " for filter: ", filter, " with data: ", filter_data)
#			continue
#		
#		var comparison : ComparisonType = ComparisonType.EQUAL
#		var _comparison : Variant = filter_data.get(AttributeType.COMPARISON, ComparisonType.EQUAL)
#		if _comparison is int and _comparison in ComparisonType.values():
#			comparison = _comparison
#		else:
#			printerr("⛔ERROR: Apply Filter - Invalid comparison: ", _comparison, " for filter: ", filter, " with data: ", filter_data)
#			continue
#		var side_to_eval : SideType = SideType.SELF
#		var _side_to_eval : Variant = filter_data.get(AttributeType.SIDE, SideType.SELF)
#		if is_valid_enum(EnumType.SideType, _side_to_eval):
#			side_to_eval = _side_to_eval
#		var value : Variant = filter_data.get(AttributeType.VALUE, null)
#		for unit_stack in potential_targets:
#			var unit_data : Dictionary = {}
#			if side_to_eval == SideType.ENEMY and other_stack != null:
#				unit_data = UNIT_TYPES.get(other_stack.unit_type, {})
#			else:
#				unit_data = UNIT_TYPES.get(unit_stack.unit_type, {})
#			var unit_attribute : Variant = unit_data.get(attribute, null)
#			if compare(unit_attribute, comparison, value):
#				filtered_units.append(unit_stack)
#		if filter_type == SelectionType.ALL:
#			var to_remove : Array[UnitStack] = []
#			for unit in potential_targets:
#				if not filtered_units.has(unit):
#					to_remove.append(unit)
#			for unit in to_remove:
#				potential_targets.erase(unit)	
#		elif filter_type == SelectionType.ANY:
#			for unit in filtered_units:
#				if not valid_targets.has(unit):
#					valid_targets.append(unit)
#		#printerr("💡NOTE: Apply Filter - Filtered units: ", filtered_units, " from potential targets: ", potential_targets, " using filter: ", filter, " with data: ", filter_data)
#	if filter_type == SelectionType.ALL:
#		valid_targets = potential_targets
#	#printerr("💡NOTE: Apply Filter - Valid targets after applying filters: ", valid_targets, " from potential targets: ", potential_targets, " using filters: ", filters, " with filter type: ", filter_type)
#	return valid_targets
#
#static func filter_stack_effect(ability_stack : UnitStack, effect_data : Dictionary, other_stack : UnitStack = null) -> bool:
#	var success : bool = true
#	if effect_data.has(AttributeType.FILTERS):
#		var filters : Array[Filter] = []
#		var _filters : Variant = effect_data.get(AttributeType.FILTERS, [])
#		if _filters is Array:
#			for filter : Variant in _filters:
#				if filter is int and filter in Filter.values():
#					filters.append(filter)
#				else:
#					printerr("⛔ERROR: Filter Stack Effect - Effect data: ", effect_data, " from stack: ", ability_stack, " to stack: ", other_stack, " but filter is not a valid Filter enum: ", filter)
#					return false
#		else:
#			printerr("⛔ERROR: Filter Stack Effect - Effect data: ", effect_data, " from stack: ", ability_stack, " to stack: ", other_stack, " but filters is not an array: ", _filters)
#			success = false
#		var filter_type : SelectionType = SelectionType.ANY
#		var _filter_type : Variant = effect_data.get(AttributeType.FILTER_TYPE, SelectionType.ANY)
#		if _filter_type is int and _filter_type in SelectionType.values():
#			filter_type = _filter_type
#		else:
#			printerr("⛔ERROR: Filter Stack Effect - Effect data: ", effect_data, " from stack: ", ability_stack, " to stack: ", other_stack, " but filter_type is not a valid SelectionType enum: ", _filter_type)
#			return false
#		var side : SideType = SideType.SELF
#		var _side : Variant = effect_data.get(AttributeType.SIDE, SideType.SELF)
#		if _side is int and _side in SideType.values():
#			side = _side
#		else:
#			printerr("⛔ERROR: Filter Stack Effect - Effect data: ", effect_data, " from stack: ", ability_stack, " to stack: ", other_stack, " but side is not a valid SideType enum: ", _side)
#			return false
#		if side == SideType.ENEMY:
#			if other_stack != null:
#				var potential_targets : Array[UnitStack] = [other_stack]
#				var valid_targets : Array[UnitStack] = apply_filter(potential_targets, filters, filter_type, other_stack)
#				if valid_targets.size() == 0:
#					print("⚠️CAUTION: Filter Stack Effect - Effect data: ", effect_data, " from stack: ", ability_stack, " to stack: ", other_stack, " but no valid targets found for side: ", side)
#					return false
#			else:
#				printerr("⛔ERROR: Filter Stack Effect - Effect data: ", effect_data, " from stack: ", ability_stack, " to stack: ", other_stack, " but other_stack is null for side: ", side)
#				return false
#		else:
#			var potential_targets : Array[UnitStack] = [ability_stack]
#			var valid_targets : Array[UnitStack] = apply_filter(potential_targets, filters, filter_type, other_stack)
#			if valid_targets.size() == 0:
#				print("⚠️CAUTION: Filter Stack Effect - Effect data: ", effect_data, " from stack: ", ability_stack, " to stack: ", other_stack, " but no valid targets found for side: ", side)
#				return false
#	print("💡NOTE: Filter Stack Effect - Effect data: ", effect_data, " from stack: ", ability_stack, " to stack: ", other_stack, " success: ", success)
#	return success
#
#static func multiply_cost(cost_dict: Dictionary, multiplier: float) -> Dictionary:
#	var new_cost_dict: Dictionary = {}
#	for resource : Variant in cost_dict.keys():
#		if resource is int and resource in ResourceType.values():
#			new_cost_dict[resource] = cost_dict[resource] * multiplier
#		else:
#			printerr("⛔ERROR: Multiply Cost - Invalid resource type: ", resource, " in cost_dict: ", cost_dict, " with multiplier: ", multiplier)
#	return new_cost_dict
#
#static func add_cost(cost_dict1: Dictionary, cost_dict2: Dictionary) -> Dictionary:
#	var new_cost_dict: Dictionary = {}
#	for resource : Variant in cost_dict1.keys():
#		if resource is int and resource in ResourceType.values():
#			new_cost_dict[resource] = cost_dict1[resource]
#			#if OS.is_debug_build():
#			#	print("💡NOTE: Add Cost - Added resource: ", resource, " with amount: ", cost_dict1[resource], " from cost_dict1: ", cost_dict1)
#		elif OS.is_debug_build():
#			printerr("⛔ERROR: Add Cost - Invalid resource type: ", resource, " in cost_dict1: ", cost_dict1)
#	for resource : Variant in cost_dict2.keys():
#		if resource is int and resource in ResourceType.values():
#			if new_cost_dict.has(resource):
#				new_cost_dict[resource] += cost_dict2[resource]
#			else:
#				new_cost_dict[resource] = cost_dict2[resource]
#			#if OS.is_debug_build():
#			#	print("💡NOTE: Add Cost - Added resource: ", resource, " with amount: ", cost_dict2[resource], " from cost_dict2: ", cost_dict2)
#		elif OS.is_debug_build():
#			printerr("⛔ERROR: Add Cost - Invalid resource type: ", resource, " in cost_dict2: ", cost_dict2)
#
#	return new_cost_dict