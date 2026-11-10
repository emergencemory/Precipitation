extends RefCounted
class_name ProfileModule


const PROFILE_SCHEMA_CUTOFF : int = 1773360000
const PROFILE_DIR : String = "user://dnd_profiles"
const WEB_PROFILE_PREFIX : String = "dnd_profile_"
const WEB_PROFILE_INDEX : String = "dnd_profile_index"
const JS_GLOBAL : bool = true

static var availiable_profiles : Array = []
static var first_time_launch : bool = true
#static var user_id : String = ""
static var current_profile : Dictionary = {}:
	set(value):
		current_profile = value
		if current_profile.has("mouse_keyboard_inputs") and current_profile["mouse_keyboard_inputs"] is Dictionary:
			var to_remove : Array = []
			Globals.mouse_keyboard_inputs = Globals.MOUSE_KEYBOARD_DEFAULT_INPUTS.duplicate(true)
			for input in current_profile["mouse_keyboard_inputs"]:
				if Globals.mouse_keyboard_inputs.has(input):
					Globals.mouse_keyboard_inputs[input] = current_profile["mouse_keyboard_inputs"][input]
				else:
					to_remove.append(input)
			for input in to_remove:
				current_profile["mouse_keyboard_inputs"].erase(input)
			for input in Globals.MOUSE_KEYBOARD_DEFAULT_INPUTS:
				if not Globals.mouse_keyboard_inputs.has(input):
					Globals.mouse_keyboard_inputs[input] = Globals.MOUSE_KEYBOARD_DEFAULT_INPUTS[input]
		if current_profile.has("controller_inputs") and current_profile["controller_inputs"] is Dictionary:
			var to_remove : Array = []
			Globals.controller_inputs = Globals.CONTROLLER_DEFAULT_INPUTS.duplicate(true)
			for input in current_profile["controller_inputs"]:
				if Globals.controller_inputs.has(input):
					Globals.controller_inputs[input] = current_profile["controller_inputs"][input]
				else:
					to_remove.append(input)
			for input in to_remove:
				current_profile["controller_inputs"].erase(input)
		if current_profile.has("alt_inputs") and current_profile["alt_inputs"] is Dictionary:
			var to_remove : Array = []
			Globals.alt_inputs = Globals.ALT_DEFAULT_INPUTS.duplicate(true)
			for input in current_profile["alt_inputs"]:
				if Globals.alt_inputs.has(input):
					Globals.alt_inputs[input] = current_profile["alt_inputs"][input]
				else:
					to_remove.append(input)
			for input in to_remove:
				current_profile["alt_inputs"].erase(input)
		if current_profile.get("character", {}) != {}:
			GameDataResource.normalize_enums(current_profile.get("character", {}))
			if current_profile["character"].get("name", "") != "" and not current_profile["character"].get("id", ""):
				current_profile["character"]["id"] = current_profile["character"]["name"] + "_" + HelperModule.get_random_string(16)
		if current_profile.get("companion", {}) != {}:
			GameDataResource.normalize_enums(current_profile.get("companion", {}))
			#MessageBus.hud_companion_name.emit(str(current_profile.get("companion", {}).get("name", "")))
			#MessageBus.companion_portrait.emit(current_profile.get("companion", {}).get("portrait_index", 0))
			if current_profile["companion"].get("name", "") != "" and not current_profile["companion"].get("id", ""):
				current_profile["companion"]["id"] = current_profile["companion"]["name"] + "_" + HelperModule.get_random_string(16)
		#else:
		#	MessageBus.hud_companion_name.emit("")
		
		if current_profile.get("pet", {}) != {}:
			
			GameDataResource.normalize_enums(current_profile.get("pet", {}))
			#MessageBus.hud_pet_name.emit(str(current_profile.get("pet", {}).get("name", "")))
			#MessageBus.pet_portrait.emit(current_profile.get("pet", {}).get("portrait_index", 0))
			if current_profile["pet"].get("name", "") != "" and not current_profile["pet"].get("id", ""):
				current_profile["pet"]["id"] = current_profile["pet"]["name"] + "_" + HelperModule.get_random_string(16)
			if current_profile["pet"].get("owner", "") == "":
				current_profile["pet"]["owner"] = current_profile["character"].get("id", "")
			if not current_profile.get("flags", {}):
				current_profile["flags"] = {}
			if not current_profile["flags"].get("spoke_to_beast_vendor", false):
				current_profile["flags"]["spoke_to_beast_vendor"] = true
			#if not current_profile.get("quests", {}):
			#	current_profile["quests"] = {}

			if not current_profile.get("stash", {}):
				current_profile["stash"] = {}
			if not current_profile["stash"].get("offhand_slot", []):
				current_profile["stash"]["offhand_slot"] = []
			if current_profile["stash"]["offhand_slot"].has("egg_1"):
				current_profile["stash"]["offhand_slot"].erase("egg_1")
				current_profile["stash"]["offhand_slot"].erase(&"egg_1")
			#	if OS.is_debug_build():
			#		print("Removed egg_1 from offhand_slot stash for current profile since pet is already obtained.Current offhand_slot stash: " + str(current_profile["stash"]["offhand_slot"]))
			#elif OS.is_debug_build():
			#	print("egg_1 not found in offhand_slot stash for current profile. Current offhand_slot stash: " + str(current_profile["stash"]["offhand_slot"]))
		#else:
		#	if not current_profile.get("stash", {}):
		#		current_profile["stash"] = {}
		#	if not current_profile["stash"].get("offhand_slot", []):
		#		current_profile["stash"]["offhand_slot"] = []
			#if current_profile["stash"]["offhand_slot"].has("egg_1"):
			#	if not current_profile.get("flags", {}):
			#		current_profile["flags"] = {}
			#	if not current_profile["flags"].get("spoke_to_beast_vendor", false):
			#		current_profile["flags"]["spoke_to_beast_vendor"] = true
#
		# check quests
		
		if current_profile.get("mouse_sensitivity", 0.0) != 0.0:
			Globals.mouse_sensitivity = current_profile["mouse_sensitivity"]
			Globals.mouse_calibrated = true
		if current_profile.get("stats", {}).get("overmap_seed", 0.0) is float:
			current_profile["stats"]["overmap_seed"] = int(current_profile["stats"].get("overmap_seed", 0.0))
			if not current_profile["stats"]["overmap_seed"]:
				current_profile["stats"]["overmap_seed"] = randi()
		QuestModule.normalize_quest_format(current_profile)
		if current_profile.get("stats", {}).get("overmap_position", null) is String:
			current_profile["stats"]["overmap_position"] = WorldModule.normalize_vector2i(current_profile["stats"]["overmap_position"])
		if current_profile.get("owner_id", "") == "" or current_profile.get("owner_id", "") != Online.user_id:
			current_profile["owner_id"] = Online.user_id
		if current_profile["owner_id"] == "":
			current_profile["owner_id"] = Online.device_id


		Globals.emit_signal("input_mode_changed")
		GameplayServiceModule.character_skill_cache = SkillCache.build(current_profile.get("character", {}))
		UiManager.skill_tree_viewed = false
		
		UiManager.changed_party_member = ""
		UiManager.changed_inventory_item = ""
		GameManager.current_profile = current_profile


static func get_device_id() -> String:
	var device_id = ""
	if OS.get_name() == "Web":
		
		device_id = JavaScriptBridge.eval("localStorage.getItem('nakama_device_id');", JS_GLOBAL)
		if device_id == null or device_id == "":
			device_id = HelperModule.get_random_string(32)
			# Save it to localStorage
			JavaScriptBridge.eval("localStorage.setItem('nakama_device_id', '%s');" % device_id, JS_GLOBAL)
			#user_id = id
			# first_time_login
			#current_profile = generate_new_profile()
			#save_current_profile()
		else:
			first_time_launch = false
			#user_id = id
	else:
		# Use Godot's user:// path to store/retrieve the device ID locally
		var save_path = "user://nakama_device_id.txt"
		var file = FileAccess.open(save_path, FileAccess.READ)
		if file:
			device_id = file.get_as_text().strip_edges()
			file.close()
		if device_id == "":
			device_id = HelperModule.get_random_string(32)
			#user_id = device_id
			file = FileAccess.open(save_path, FileAccess.WRITE)
			if file:
				file.store_string(device_id)
				file.close()
			#current_profile = generate_new_profile()
			#save_current_profile()
		else:
			first_time_launch = false
			#user_id = device_id

	availiable_profiles = get_profiles()
	availiable_profiles = _cull_outdated_profiles(availiable_profiles)
	if availiable_profiles.size() > 0:
		current_profile = availiable_profiles[0]
		
	elif availiable_profiles.size() == 0:
		first_time_launch = true
	return device_id



static func delete_profile(profile_id : String) -> void:
	if OS.get_name() == "Web":
		_delete_profile_web(profile_id)
	else:
		_delete_profile_native(profile_id)

static func _cull_outdated_profiles(profiles : Array) -> Array:
	var valid_profiles : Array = []
	var old_profiles_count : int = 0
	for profile in profiles:
		if typeof(profile) != TYPE_DICTIONARY:
			continue	
		if not profile.has("stats"):
			continue
		var saved : int = int(profile["stats"].get("saved", 0))
		if saved < PROFILE_SCHEMA_CUTOFF:
			if profile.get("stats", {}).get("current_stage", 0) > 0:
				profile["stats"]["current_stage"] = 0
			old_profiles_count += 1
		valid_profiles.append(profile)
	if old_profiles_count >= valid_profiles.size():
		first_time_launch = true
	return valid_profiles


static func get_profiles() -> Array:
	if OS.get_name() == "Web":
		return _get_profiles_web()
	else:
		return _get_profiles_native()

static func save_current_profile() -> void:
	if not current_profile or not current_profile.has("profile_id") or not current_profile.has("stats"):
		if OS.is_debug_build():
			printerr("Error: Invalid current profile data, cannot save profile: " + str(current_profile))
		return
	if not current_profile["stats"].has("saved"):
		current_profile["stats"]["saved"] = 0
	current_profile["stats"]["saved"] = int(Time.get_unix_time_from_system())
	current_profile["mouse_keyboard_inputs"] = Globals.mouse_keyboard_inputs.duplicate(true)
	current_profile["controller_inputs"] = Globals.controller_inputs.duplicate(true)
	current_profile["alt_inputs"] = Globals.alt_inputs.duplicate(true)
	GameplayServiceModule.character_skill_cache = SkillCache.build(current_profile.get("character", {}))
	MessageBus.emit_signal("profile_saved")
	if OS.get_name() == "Web":
		_save_profile_web(current_profile)
	else:
		_save_profile_native(current_profile)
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

static func _get_profiles_web() -> Array:
	var profiles : Array = []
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
			current_profile = profile
			MessageBus.emit_signal("profile_loaded", current_profile)
			return profile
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

## Generation functions

static func generate_leaderboard_metadata() -> Dictionary:
	var character_data : Dictionary = current_profile.get("character", {})
	var companion_data : Dictionary = current_profile.get("companion", {})
	var pet_data : Dictionary = current_profile.get("pet", {})
	var metadata_dict : Dictionary = {
		"character_name" : character_data.get("name", "none"),
		"character_skills" : character_data.get("skills", {}),
		"character_portrait_index" : character_data.get("portrait_index", 0),
		"character_line_color_index" : character_data.get("line_color_index", 0),
		"character_fill_color_index" : character_data.get("fill_color_index", 0),
		"character_armor_slot" : character_data.get("equipment", {}).get("armor_slot", "light_1"),
		"character_primary_weapon" : character_data.get("equipment", {}).get("primary_weapon", "sword_1"),
		"character_offhand_slot" : character_data.get("equipment", {}).get("offhand_slot", "none"),
		"companion_name" : companion_data.get("name", "none"),
		"companion_skills" : companion_data.get("skills", {}),
		"companion_portrait_index" : companion_data.get("portrait_index", 0),
		"companion_line_color_index" : companion_data.get("line_color_index", 0),
		"companion_fill_color_index" : companion_data.get("fill_color_index", 0),
		"companion_armor_slot" : companion_data.get("equipment", {}).get("armor_slot", "light_1"),
		"companion_primary_weapon" : companion_data.get("equipment", {}).get("primary_weapon", "sword_1"),
		"companion_offhand_slot" : companion_data.get("equipment", {}).get("offhand_slot", "none"),
		"pet_name" : pet_data.get("name", "none"),
		"pet_type" : pet_data.get("pet_type", GameDataResource.PetType.NONE),
		"pet_aggression" : pet_data.get("attributes", {}).get("aggression", 0.0),
		"pet_loyalty" : pet_data.get("attributes", {}).get("loyalty", 0.0),
		"pet_discipline" : pet_data.get("attributes", {}).get("discipline", 0.0),
		"pet_instinct" : pet_data.get("attributes", {}).get("instinct", 0.0),
		"current_stage" : current_profile.get("stats", {}).get("current_stage", 0),
		"versus_wins" : current_profile.get("stats", {}).get("versus_wins", 0),
		"pet_skills" : pet_data.get("skills", {})
	}
	if pet_data.get("attributes", {}).get("element", 0):
		metadata_dict["pet_element"] = pet_data.get("attributes", {}).get("element", 0)
	return metadata_dict

static func generate_new_profile(character_data : Dictionary, map_seed : int) -> Dictionary:
	var new_character : Dictionary = GameDataResource.CHARACTER_TEMPLATE.duplicate(true)#generate_new_character(true, GameDataResource.CharacterType.HUMAN)
	new_character["name"] = character_data.get("name", GameDataResource.generate_name(GameDataResource.CharacterType.HUMAN))
	new_character["portrait_index"] = character_data.get("portrait_index", GameDataResource.generate_portrait_index(GameDataResource.CharacterType.HUMAN))
	new_character["line_color_index"] = character_data.get("line_color_index", GameDataResource.generate_line_color_index(GameDataResource.CharacterType.HUMAN))
	new_character["fill_color_index"] = character_data.get("fill_color_index", GameDataResource.generate_fill_color_index(GameDataResource.CharacterType.HUMAN))
	new_character["personality"] = character_data.get("personality", GameDataResource.generate_personality_index(GameDataResource.CharacterType.HUMAN))
	new_character["id"] = new_character["name"] + "_" + HelperModule.get_random_string(16)
	var new_profile_id : String = new_character["name"] + " " + str(randi() % 10000)
	var new_profile : Dictionary = GameDataResource.PROFILE_TEMPLATE.duplicate(true)
	new_profile["profile_id"] = new_profile_id
	new_profile["owner_id"] = Online.user_id
	if new_profile["owner_id"] == "":
		new_profile["owner_id"] = Online.device_id
	new_profile["stats"]["created"] = int(Time.get_unix_time_from_system())
	new_profile["character"] = new_character
	new_profile["companion_offer"] = GameDataResource.generate_new_character(GameDataResource.CharacterType.HUMAN)
	new_profile["stats"]["overmap_seed"] = map_seed
	if OS.is_debug_build():
		print("Overmap seed for new profile: " + str(map_seed))
	return new_profile

## Mutation functions

static func equip_item(item_id : String, slot : String = "") -> void:
	if slot:
		if slot == "primary_weapon":
			current_profile["character"]["equipment"]["primary_weapon"] = item_id.trim_prefix("primary_").trim_prefix("offhand_")
		elif slot == "offhand_slot":
			current_profile["character"]["equipment"]["offhand_slot"] = item_id.trim_prefix("primary_").trim_prefix("offhand_")
		elif slot == "armor_slot":
			current_profile["character"]["equipment"]["armor_slot"] = item_id.trim_prefix("armor_")
	else:
		if item_id.begins_with("primary_") or GameDataResource.PRIMARY_WEAPON.has(item_id):
			current_profile["character"]["equipment"]["primary_weapon"] = item_id.trim_prefix("primary_").trim_prefix("offhand_")
		elif item_id.begins_with("offhand_") or GameDataResource.OFFHAND_SLOT.has(item_id):
			current_profile["character"]["equipment"]["offhand_slot"] = item_id.trim_prefix("primary_").trim_prefix("offhand_")
		elif item_id.begins_with("armor_") or GameDataResource.ARMOR_SLOT.has(item_id):
			current_profile["character"]["equipment"]["armor_slot"] = item_id.trim_prefix("armor_")

static func unequip_item(slot : String = "", item_id : String = "") -> void:
	if item_id:
		if current_profile["character"]["equipment"]["primary_weapon"] == item_id:
			current_profile["character"]["equipment"]["primary_weapon"] = "sword_1"
		elif current_profile["character"]["equipment"]["offhand_slot"] == item_id:
			current_profile["character"]["equipment"]["offhand_slot"] = "none"
		elif current_profile["character"]["equipment"]["armor_slot"] == item_id:
			current_profile["character"]["equipment"]["armor_slot"] = "light_1"
	if slot:
		if slot == "primary_weapon":
			current_profile["character"]["equipment"]["primary_weapon"] = "sword_1"
		elif slot == "offhand_slot":
			current_profile["character"]["equipment"]["offhand_slot"] = "none"
		elif slot == "armor_slot":
			current_profile["character"]["equipment"]["armor_slot"] = "light_1"

static func add_to_stash(item_id : String) -> void:
	if item_id != "":
		if item_id.begins_with("primary_") or GameDataResource.PRIMARY_WEAPON.has(item_id):
			current_profile["stash"]["primary_weapon"].append(item_id.trim_prefix("primary_"))
		elif item_id.begins_with("offhand_") or GameDataResource.OFFHAND_SLOT.has(item_id):
			current_profile["stash"]["offhand_slot"].append(item_id.trim_prefix("offhand_"))
		elif item_id.begins_with("armor_") or GameDataResource.ARMOR_SLOT.has(item_id):
			current_profile["stash"]["armor_slot"].append(item_id.trim_prefix("armor_"))

static func remove_from_stash(item_id : String) -> void:
	if item_id != "":
		if item_id.begins_with("primary_") or current_profile["stash"]["primary_weapon"].has(item_id):
			var target : String = item_id.trim_prefix("primary_")
			while current_profile["stash"]["primary_weapon"].has(target):
				current_profile["stash"]["primary_weapon"].erase(target)
			#current_profile["stash"]["primary_weapon"].erase(item_id.trim_prefix("primary_"))
		elif item_id.begins_with("offhand_") or current_profile["stash"]["offhand_slot"].has(item_id):

			var target : String = item_id.trim_prefix("offhand_")
			while current_profile["stash"]["offhand_slot"].has(target):
				current_profile["stash"]["offhand_slot"].erase(target)
		elif item_id.begins_with("armor_") or current_profile["stash"]["armor_slot"].has(item_id):
			var target : String = item_id.trim_prefix("armor_")
			while current_profile["stash"]["armor_slot"].has(target):
				current_profile["stash"]["armor_slot"].erase(target)
			#			current_profile["stash"]["armor_slot"].erase(item_id.trim_prefix("armor_"))
		elif OS.is_debug_build():
			printerr("Warning: Attempted to remove item_id: " + item_id + " from stash, but it was not found in stash. Current stash: " + str(current_profile["stash"]))
	else:
		if OS.is_debug_build():
			printerr("Warning: Attempted to remove empty item_id from stash. Current stash: " + str(current_profile["stash"]))

static func update_shop_offer(shop_offer : String) -> void:
	current_profile["shop_offer"] = shop_offer

static func update_companion(companion_data : Dictionary) -> void:
	current_profile["companion"] = companion_data.duplicate(true)

static func update_companion_offer(companion_offer_data : Dictionary) -> void:
	current_profile["companion_offer"] = companion_offer_data.duplicate(true)

static func update_pet(pet_data : Dictionary) -> void:
	current_profile["pet"] = pet_data.duplicate(true)

static func add_money(amount : int) -> void:
	current_profile["money"] += amount

static func set_overmap_time(time : float) -> void:
	if current_profile["stats"].get("overmap_time", 0.0) > time:
		if OS.is_debug_build():
			printerr("Warning: Attempted to set overmap time to an earlier value. Current overmap time: " + str(current_profile["stats"].get("overmap_time", 0.0)) + " attempted new overmap time: " + str(time))
		return
	current_profile["stats"]["overmap_time"] = time
#skills?

