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


static func get_profiles() -> Array:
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
	var serialized_profile : Dictionary = _serialize_profile(current_profile)
	if OS.get_name() == "Web":
		_save_profile_web(serialized_profile)
	else:
		_save_profile_native(serialized_profile)
	var i : int = 0
	var found : bool = false
	for profile in availiable_profiles:
		if profile.get("profile_id", "") == current_profile.get("profile_id", ""):
			availiable_profiles[i] = current_profile
			found = true
			break
		i += 1
	if not found:
		availiable_profiles.append(current_profile)
	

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
				profiles.append(parsed)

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
static func _get_profiles_native() -> Array:
	var profiles : Array = []
	var dir : DirAccess = DirAccess.open(PROFILE_DIR)
	if not dir:
		return profiles

	dir.list_dir_begin()
	var file_name : String = dir.get_next()
	while file_name != "":
		if file_name.ends_with(".json"):
			var parsed_profile : Dictionary = parse_profile(file_name)
			if parsed_profile.size() > 0:
				profiles.append(parsed_profile)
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

	var parsed = JSON.parse_string(text)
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
		var err = OS.move_to_trash(ProjectSettings.globalize_path(path))
		if err != OK:
			if OS.is_debug_build():
				printerr("Error: " + str(err) + " Failed to delete profile file: " + path)
		availiable_profiles = _get_profiles_native()

## Generation/Formatting functions


static func generate_new_profile() -> Dictionary:
	var new_character : Dictionary = GameDataResource.CHARACTER_TEMPLATE.duplicate(true)#generate_new_character(true, GameDataResource.CharacterType.HUMAN)
	new_character["name"] = character_data.get("name", GameDataResource.generate_name(GameDataResource.CharacterType.HUMAN))
	new_character["portrait_index"] = character_data.get("portrait_index", GameDataResource.generate_portrait_index(GameDataResource.CharacterType.HUMAN))
	new_character["line_color_index"] = character_data.get("line_color_index", GameDataResource.generate_line_color_index(GameDataResource.CharacterType.HUMAN))
	new_character["fill_color_index"] = character_data.get("fill_color_index", GameDataResource.generate_fill_color_index(GameDataResource.CharacterType.HUMAN))
	new_character["personality"] = character_data.get("personality", GameDataResource.generate_personality_index(GameDataResource.CharacterType.HUMAN))
	new_character["id"] = new_character["name"] + "_" + HelperModule.get_random_string(16)
	var new_profile_id : String = new_character["name"] + " " + str(randi() % 10000)
	var new_profile : Dictionary = GameData.PROFILE_TEMPLATE.duplicate(true)
	new_profile["profile_id"] = new_profile_id
	new_profile["owner_id"] = Online.user_id
	if new_profile["owner_id"] == "":
		new_profile["owner_id"] = Online.device_id
	new_profile["stats"]["created"] = int(Time.get_unix_time_from_system())
	new_profile["character"] = new_character
	new_profile["companion_offer"] = GameDataResource.generate_new_character(GameData.CharacterType.HUMAN)
	new_profile["stats"]["overmap_seed"] = map_seed
	if OS.is_debug_build():
		print("Overmap seed for new profile: " + str(map_seed))
	return new_profile

func _serialize_profile(profile : Dictionary) -> Dictionary:
	var serialized_profile : Dictionary = profile.duplicate()
	return serialized_profile

func _deserialize_profile(profile : Dictionary) -> Dictionary:
	var deserialized_profile : Dictionary = profile.duplicate()
	return deserialized_profile