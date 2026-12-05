extends RefCounted
class_name ProfileModule


const PROFILE_SAVE_CUTOFF : float = 1773360000.0
const PROFILE_CREATE_CUTOFF : float = 1773360000.0

const PROFILE_DIR : String = "user://precip_profiles"
const WEB_PROFILE_PREFIX : String = "precip_profile_"
const WEB_PROFILE_INDEX : String = "precip_profile_index"
const JS_GLOBAL : bool = true

static var availiable_profiles : Array[Dictionary] = []

static func initialize() -> Dictionary:
	availiable_profiles = get_profiles()
	availiable_profiles = _cull_outdated_profiles(availiable_profiles)
	if availiable_profiles.size() > 0:
		return _deserialize_profile(availiable_profiles[0])
	else:
		return generate_new_profile()

static func get_device_id() -> String:
	var device_id = ""
	if OS.get_name() == "Web":
		
		device_id = JavaScriptBridge.eval("localStorage.getItem('nakama_device_id');", JS_GLOBAL)
		if device_id == null or device_id == "":
			device_id = HelperModule.get_random_string(32)
			# Save it to localStorage
			JavaScriptBridge.eval("localStorage.setItem('nakama_device_id', '%s');" % device_id, JS_GLOBAL)
	else:
		# Use Godot's user:// path to store/retrieve the device ID locally
		var save_path = "user://nakama_device_id.txt"
		var file = FileAccess.open(save_path, FileAccess.READ)
		if file:
			device_id = file.get_as_text().strip_edges()
			file.close()
		if device_id == "":
			device_id = HelperModule.get_random_string(32)
			file = FileAccess.open(save_path, FileAccess.WRITE)
			if file:
				file.store_string(device_id)
				file.close()
	
	if OS.is_debug_build():
		if device_id == "":
			printerr("Error: Failed to get device ID.")
		else:
			print("Retrieved device id: " + device_id)

	return device_id


static func delete_profile(profile_id : String) -> void:
	if OS.get_name() == "Web":
		_delete_profile_web(profile_id)
	else:
		_delete_profile_native(profile_id)

static func _cull_outdated_profiles(profiles : Array[Dictionary]) -> Array:
	var valid_profiles : Array[Dictionary] = []
	var invalid_profiles : Array[Dictionary] = []
	for profile in profiles:
		if typeof(profile) != TYPE_DICTIONARY:
			continue
		var saved_at : float = profile.get("saved_at", 0.0)
		var created_at : float = profile.get("created_at", 0.0)
		if saved_at < PROFILE_SAVE_CUTOFF:
			invalid_profiles.append(profile)
		elif created_at < PROFILE_CREATE_CUTOFF:
			invalid_profiles.append(profile)
		else:
			valid_profiles.append(profile)
	for profile in invalid_profiles:
		var profile_id : String = profile.get("profile_id", "")
		if profile_id == "":
			if OS.is_debug_build():
				printerr("Outdated profile has no ID: " + str(profile))
		else:
			delete_profile(profile_id)
	return valid_profiles


static func get_profiles() -> Array[Dictionary]:
	if OS.get_name() == "Web":
		return _get_profiles_web()
	else:
		return _get_profiles_native()

static func save_profile(current_profile : Dictionary) -> void:
	if not current_profile or not current_profile.has("profile_id"):
		if OS.is_debug_build():
			printerr("Error: Invalid current profile data, cannot save profile: " + str(current_profile))
		return

	current_profile["saved_at"] = Time.get_unix_time_from_system()
	_scrub_stats_duplicates(current_profile)
	var current_crew : Array = current_profile.get("crew", [])
	var new_crew : Array[CrewData]
	for _crew_member : Variant in current_crew:
		if _crew_member is CrewData:
			new_crew.append(_crew_member)
		elif OS.is_debug_build():
			printerr("Invalid crew data format: " + str(_crew_member))
	current_profile["crew"] = fill_missing_crew(new_crew)
	
	var serialized_profile : Dictionary = _serialize_profile(current_profile)
	if OS.get_name() == "Web":
		_save_profile_web(serialized_profile)
	else:
		_save_profile_native(serialized_profile)
	var i : int = 0
	var found : bool = false
	for profile : Dictionary in availiable_profiles:
		if profile.get("profile_id", "") == current_profile.get("profile_id", ""):
			availiable_profiles[i] = current_profile
			found = true
			break
		i += 1
	if not found:
		availiable_profiles = get_profiles()
	

## Web OS
static func _web_get_profile_index() -> Array:
	var raw = JavaScriptBridge.eval(
		"localStorage.getItem('%s')" % WEB_PROFILE_INDEX,
		false
	)
	if raw == null or raw == "":
		return []
	var parsed = JSON.parse_string(raw)
	if typeof(parsed) == TYPE_ARRAY:
		return parsed
	return []


static func _web_save_profile_index(index: Array) -> void:
	JavaScriptBridge.eval("localStorage.setItem('%s', JSON.stringify(%s))" % [WEB_PROFILE_INDEX, JSON.stringify(index)], JS_GLOBAL)

static func _get_profiles_web() -> Array[Dictionary]:
	var profiles : Array[Dictionary] = []
	var index : Array = _web_get_profile_index()

	for profile_id in index:
		var raw = JavaScriptBridge.eval("localStorage.getItem('%s%s')" % [WEB_PROFILE_PREFIX, profile_id], JS_GLOBAL)
		if raw and raw != null and raw != "":
			var parsed = JSON.parse_string(raw)
			if typeof(parsed) == TYPE_STRING:
				parsed = JSON.parse_string(parsed)

			if typeof(parsed) == TYPE_DICTIONARY:
				profiles.append(HelperModule.normalize_json(parsed))

	return profiles

static func _save_profile_web(profile: Dictionary) -> void:
	var profile_id : String = profile["profile_id"]
	var json : String = JSON.stringify(profile)

	JavaScriptBridge.eval("localStorage.setItem('%s%s', '%s')" % [WEB_PROFILE_PREFIX, profile_id, json.replace("'", "\\'")], JS_GLOBAL)

	var index : Array = _web_get_profile_index()
	if not index.has(profile_id):
		index.append(profile_id)
		_web_save_profile_index(index)

static func _delete_profile_web(profile_id : String) -> void:
	JavaScriptBridge.eval("localStorage.removeItem('%s%s')" % [WEB_PROFILE_PREFIX, profile_id], JS_GLOBAL)

	var index : Array = _web_get_profile_index()
	if index.has(profile_id):
		index.erase(profile_id)
		_web_save_profile_index(index)
		availiable_profiles = _get_profiles_web()


## Native OS
static func _get_profiles_native() -> Array[Dictionary]:
	var profiles : Array[Dictionary] = []
	var dir : DirAccess = DirAccess.open(PROFILE_DIR)
	if not dir:
		return profiles

	dir.list_dir_begin()
	var file_name : String = dir.get_next()
	while file_name != "":
		if file_name.ends_with(".json"):
			var parsed_profile : Dictionary = parse_profile(file_name)
			if parsed_profile.size() > 0:
				profiles.append(HelperModule.normalize_json(parsed_profile))
		file_name = dir.get_next()
	dir.list_dir_end()
	return profiles

static func parse_profile(profile_filename : String) -> Dictionary:
	var path : String = "%s/%s" % [PROFILE_DIR, profile_filename]
	var file : FileAccess = FileAccess.open(path, FileAccess.READ)
	if not file:
		return {}

	var text : String = file.get_as_text()
	file.close()

	var parsed : Variant = JSON.parse_string(text)
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed
	else:
		return {}

static func _save_profile_native(profile: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(PROFILE_DIR)
	var path : String = "%s/%s.json" % [PROFILE_DIR, profile["profile_id"]]
	var file : FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(profile, "\t"))
		file.close()


static func load_profile(profile_id : String) -> Dictionary:
	for profile in availiable_profiles:
		if profile.has("profile_id") and profile["profile_id"] == profile_id:
			return _deserialize_profile(profile)
	return {}



static func _delete_profile_native(_profile_id : String) -> void:
	var path : String = "%s/%s.json" % [PROFILE_DIR, _profile_id]
	var file : FileAccess = FileAccess.open(path, FileAccess.READ)
	if file:
		file.close()
		var err : Error = OS.move_to_trash(ProjectSettings.globalize_path(path)) as Error
		if err != OK:
			if OS.is_debug_build():
				printerr("Error: " + str(err) + " Failed to delete profile file: " + path)
		availiable_profiles = _get_profiles_native()

## Generation/Formatting functions


static func generate_new_profile(ship_name : String = "") -> Dictionary:
	var new_profile : Dictionary = GameData.PROFILE_TEMPLATE.duplicate(true)
	if ship_name == "":
		ship_name = GameData.generate_ship_name()
	new_profile["ship_name"] = ship_name
	new_profile["profile_id"] = ship_name + "_" + HelperModule.get_random_string(16)
	new_profile["created_at"] = Time.get_unix_time_from_system()

	GlobalSettings.reset_all_input_bindings()
	new_profile["mouse_keyboard_inputs"] = GlobalSettings.mouse_keyboard_inputs.duplicate(true)
	new_profile["controller_inputs"] = GlobalSettings.controller_inputs.duplicate(true)
	new_profile["control_mode"] = int(GlobalSettings.current_control_mode)
	new_profile["control_mode_locked"] = GlobalSettings.control_mode_locked

	save_profile(new_profile)
	return new_profile



static func _serialize_profile(profile : Dictionary) -> Dictionary:
	var serialized_profile : Dictionary = profile.duplicate(true)
	var deserialized_crew : Array[CrewData] = profile.get("crew", [])
	var serialized_crew : Array = []
	for deserialized_crew_data : CrewData in deserialized_crew:
		var serialized_crew_data : Dictionary = deserialized_crew_data.serialize()
		serialized_crew.append(serialized_crew_data)
	serialized_profile["crew"] = serialized_crew

	serialized_profile["mouse_keyboard_inputs"] = GlobalSettings.mouse_keyboard_inputs.duplicate(true)
	serialized_profile["controller_inputs"] = GlobalSettings.controller_inputs.duplicate(true)
	serialized_profile["control_mode"] = int(GlobalSettings.current_control_mode)
	serialized_profile["control_mode_locked"] = GlobalSettings.control_mode_locked

	return serialized_profile





static func _deserialize_profile(profile : Dictionary) -> Dictionary:
	var deserialized_profile : Dictionary = profile.duplicate(true)
	var serialized_crew : Array = profile.get("crew", [])
	var deserialized_crew : Array[CrewData] = []
	var i : int = 0
	for _serialized_crew_data : Variant in serialized_crew:
		if i < GameData.MAX_CREW:
			if _serialized_crew_data is Dictionary:
				var serialized_crew_data : Dictionary = _serialized_crew_data
				var deserialized_crew_data : CrewData = CrewData.deserialize(serialized_crew_data)
				deserialized_crew.append(deserialized_crew_data)
			elif _serialized_crew_data is CrewData:
				var deserialized_crew_data : CrewData = _serialized_crew_data
				deserialized_crew.append(deserialized_crew_data)
			else:
				if OS.is_debug_build():
					printerr("Invalid crew member in profile, " + str(_serialized_crew_data))
			i += 1
		else:
			if OS.is_debug_build():
				printerr("Too many crew members in profile, " + str(profile))
			break

	deserialized_profile["crew"] = deserialized_crew
	var serialized_inventory : Dictionary = profile.get("inventory", {})

	var deserialized_inventory : Dictionary = {}
	if not serialized_inventory:
		deserialized_inventory = GameData.PROFILE_TEMPLATE["inventory"]
	else:
		for _item_type : Variant in serialized_inventory:
			if not GameData.is_valid_enum(GameData.EnumType.ItemType, _item_type):
				if OS.is_debug_build():
					printerr("Invalid item in profile inventory, " + str(_item_type))
				continue
			var item_type : GameData.ItemType = _item_type
			var item_count : int = serialized_inventory[_item_type]
			deserialized_inventory[item_type] = item_count
	deserialized_profile["inventory"] = deserialized_inventory

	# Restore keybindings & control mode (defaults cleanly if profile predates input saving)
	GlobalSettings.mouse_keyboard_inputs = _restore_binding_map(
		profile.get("mouse_keyboard_inputs", null),
		GlobalSettings.MOUSE_KEYBOARD_DEFAULT_INPUTS
	)
	GlobalSettings.controller_inputs = _restore_binding_map(
		profile.get("controller_inputs", null),
		GlobalSettings.CONTROLLER_DEFAULT_INPUTS
	)

	GlobalSettings.control_mode_locked = bool(profile.get("control_mode_locked", false))
	var saved_mode : int = int(profile.get("control_mode", GlobalSettings.ControlMode.AUTO))
	if saved_mode >= 0 and saved_mode <= GlobalSettings.ControlMode.TOUCH:
		GlobalSettings.current_control_mode = saved_mode as GlobalSettings.ControlMode

	GlobalSettings.apply_input_bindings()
	deserialized_profile["mouse_keyboard_inputs"] = GlobalSettings.mouse_keyboard_inputs.duplicate(true)
	deserialized_profile["controller_inputs"] = GlobalSettings.controller_inputs.duplicate(true)
	deserialized_profile["control_mode"] = int(GlobalSettings.current_control_mode)
	deserialized_profile["control_mode_locked"] = GlobalSettings.control_mode_locked

	return deserialized_profile


static func _restore_binding_map(saved_raw : Variant, defaults : Dictionary[String, Array]) -> Dictionary[String, Array]:
	var result : Dictionary[String, Array] = {}
	for action_name : String in defaults.keys():
		result[action_name] = (defaults[action_name] as Array).duplicate()

	if not (saved_raw is Dictionary):
		return result

	for action_name : String in defaults.keys():
		if not saved_raw.has(action_name):
			continue
		var entry : Variant = saved_raw[action_name]
		if entry is Array:
			var cleaned : Array = []
			for item : Variant in entry:
				var token : String = str(item)
				if not token.is_empty():
					cleaned.append(token)
			result[action_name] = cleaned

	return result

static func fill_missing_crew(crew : Array[CrewData]) -> Array[CrewData]:
	#var duplicate_profile : Dictionary = profile.duplicate(true)
	#if not duplicate_profile.has("crew"):
	#	duplicate_profile["crew"] = []
	#var crew : Array[CrewData] = duplicate_profile.get("crew", [])
	while crew.size() < GameData.MAX_CREW:
		var new_crew : CrewData = CrewData.generate()
		crew.append(new_crew)
	#profile["crew"] = crew
	return crew

static func _scrub_stats_duplicates(profile : Dictionary) -> void:
	var stats : Dictionary = profile.get("stats", {})
	if stats.is_empty():
		return

	var raw_lost : Array = stats.get("lost_crew", [])
	var scrubbed_lost : Array[String] = []
	var seen_names : Dictionary[String, bool] = {}
	for entry : Variant in raw_lost:
		var crew_name : String = str(entry)
		if crew_name != "" and not seen_names.has(crew_name):
			seen_names[crew_name] = true
			scrubbed_lost.append(crew_name)

	# If losses was inflated by duplicate match_over calls, clamp it to a sane ceiling
	var current_losses : int = int(stats.get("losses", 0))
	if raw_lost.size() > scrubbed_lost.size() and current_losses > scrubbed_lost.size():
		stats["losses"] = maxi(1, ceili(float(scrubbed_lost.size()) / float(GameData.MAX_CREW)))

	stats["lost_crew"] = scrubbed_lost
	profile["stats"] = stats
