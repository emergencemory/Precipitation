extends Node
class_name GameManager


enum GameState {
	READY,
	IN_GAME,
}

const GAME_STATE_TO_STRING_DICT : Dictionary = {
	GameState.READY : "Ready",
	GameState.IN_GAME: "In Game",
}
static func _state_string(state : GameState) -> String:
	return GAME_STATE_TO_STRING_DICT[state]


enum SFXType {
	NONE,
	WURBLE,
	SYMBOL_CRASH_1,
	SYMBOL_CRASH_2,
	CLICK_TAP_1,
	CLICK_TAP_2,
	CLICK_TAP_3,
	HUM,
	INVALID,
	EXPLOSION,
	MISSILE,
	PDC_SHORT,
	PDC_LONG,

}
const SFX_STREAMS : Dictionary[SFXType, AudioStream] = {
	SFXType.NONE : null,
	SFXType.WURBLE : preload("res://audio/sfx/Sci-Fi Digi Wurb.wav"),
	SFXType.SYMBOL_CRASH_1 : preload("res://audio/sfx/Sci-Fi Down Click 1.wav"),
	SFXType.SYMBOL_CRASH_2 :preload("res://audio/sfx/Sci-Fi Down Click 2.wav"),
	SFXType.CLICK_TAP_1 : preload("res://audio/sfx/Sci-Fi Up Click 1.wav"),
	SFXType.CLICK_TAP_2 : preload("res://audio/sfx/Sci-Fi Up Click 2.wav"),
	SFXType.CLICK_TAP_3 : preload("res://audio/sfx/Sci-Fi Up Click 3.wav"),
	SFXType.HUM : preload("res://audio/sfx/short bass riser.wav"),
	SFXType.INVALID: preload("res://audio/sfx/UI_Negative.wav"),
	SFXType.EXPLOSION : preload("res://audio/sfx/explosion_muffled.wav"),
	SFXType.MISSILE : preload("res://audio/sfx/missile_fire.wav"),
	SFXType.PDC_SHORT : preload("res://audio/sfx/pdc_short_burst.wav"),
	SFXType.PDC_LONG : preload("res://audio/sfx/pdc_long_burst.wav"),
}
enum MusicTrack {
	NONE,
	SHIPYARD,
	PRECIPICE,
}
const MUSIC_STREAMS : Dictionary[MusicTrack, AudioStream] = {
	MusicTrack.NONE : null,
	MusicTrack.SHIPYARD : preload("res://audio/music/Ship Yard.mp3"),
	MusicTrack.PRECIPICE : preload("res://audio/music/Precipice.mp3"),
}

@onready var sfx_audio_stream_player : AudioStreamPlayer = $SFXAudioStreamPlayer
@onready var music_audio_stream_player : AudioStreamPlayer = $MusicAudioStreamPlayer


var current_game_state : GameState = GameState.READY
var match_manager : MatchManager = null
var ui_manager : UIManager = null
var current_profile : Dictionary = {}
var opponent_profile : Dictionary = {}
var _match_over_handled : bool = false

func _ready() -> void:
	Globals.debug_print_input_map()
	#if OS.is_debug_build():
	#	for item : String in GameData.STRING_TO_ITEM_TYPE:
	#		print((item))
	#initialize game data
	GameData.initialize_enum_to_string_array()
	#initialize game state

	var err : Error = Error.OK
	err = SignalBus.request_game_state.connect(_on_request_game_state) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("GameManager failed to connect request game state from signal bus.")
	err = SignalBus.request_sfx.connect(_on_request_sfx) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("GameManager failed to connect request sfx from signal bus.")
	err = SignalBus.request_profile_select.connect(_on_request_profile_select) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("GameManager failed to connect request load from signal bus.")
	err = SignalBus.request_load_profile.connect(_on_request_load_profile) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("GameManager failed to connect request profile select from signal bus.")
	err = SignalBus.request_new_profile.connect(_on_request_new_profile) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("GameManager failed to connect request new profile from signal bus.")
	err = SignalBus.request_delete_profile.connect(_on_request_delete_profile) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("GameManager failed to connect request delete profile from signal bus.")
	err = SignalBus.request_accept_prep.connect(_on_request_accept_prep) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("GameManager failed to connect request accept prep from signal bus.")
	err = SignalBus.ship_disabled.connect(_on_ship_disabled) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("GameManager failed to connect request disabled ship from signal bus.")
	err = SignalBus.match_over.connect(_on_match_over) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("GameManager failed to connect request match over from signal bus.")
	err = SignalBus.request_equip.connect(equip_crew_member_item) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("GameManager failed to connect request equip from signal bus.")
	err = SignalBus.prep_crew_reposition.connect(_on_prep_crew_reposition) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("GameManager failed to connect request prep crew reposition from signal bus.")
	err = SignalBus.request_prep_phase.connect(_on_request_prep_phase) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("GameManager failed to connect request prep phase from signal bus.")
	err = SignalBus.request_save_profile.connect(_on_request_save_profile) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("GameManager failed to connect request save game from signal bus.")
	err = SignalBus.request_buy_item.connect(_on_request_buy_item) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("GameManager failed to connect request buy item from signal bus.")
	err = SignalBus.request_reroll_crew.connect(_on_request_reroll_crew) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("GameManager failed to connect request reroll crew from signal bus.")
	current_profile = ProfileModule.initialize()

	#if OS.is_debug_build():
	#	ProfileModule.delete_profile(current_profile.get("profile_id", ""))

	reset_game_state()


func reset_game_state() -> void:
	if OS.is_debug_build():
		print("Resetting game state.")
		
	if is_instance_valid(ui_manager):
		ui_manager.queue_free()
		ui_manager = null
	ui_manager = UIManager.new()
	add_child(ui_manager)
	ui_manager.name = "UIManager"
	if is_instance_valid(match_manager):
		match_manager.queue_free()
		match_manager = null
	match_manager = MatchManager.new()
	add_child(match_manager)
	match_manager.name = "MatchManager"
	_match_over_handled = false

	#if OS.is_debug_build():
	#	SignalBus.request_music_track(MusicTrack.SHIPYARD)
	#opponent_profile = GameData.PROFILE_TEMPLATE.duplicate(true)
	#ui_manager.initialize(input_manager)
	#_on_request_music_track(MusicTrack.SHIPYARD)

func _enter_prep_phase() -> void:
	#if not is_instance_valid(ui_manager) or not is_instance_valid(match_manager):
	reset_game_state()
	
	ProfileModule.save_profile(current_profile)
	opponent_profile = _generate_opponent_profile()
	if is_instance_valid(match_manager.turn_manager):
		match_manager.turn_manager.loot_pool.clear()
		match_manager.turn_manager.fallen_crew_names.clear()

	# 1. Build ships, cells, and crew arrays first
	var init_ctx : Dictionary = _build_match_context()
	ui_manager._on_request_overlay(UIManager.OverlayType.NONE, init_ctx)
	await match_manager._on_request_match_state(MatchManager.MatchState.PREP, init_ctx)
	_init_crew_positions(true)
	_init_crew_positions(false)
	ui_manager.clear_log()

	# 2. Snapshot context AFTER own_ship, other_ship, and crew positions are populated
	var context : Dictionary = _build_match_context()
	ui_manager._on_request_ui_state(UIManager.UIState.SYSTEM_PHASE_HUD, context)
	ui_manager._on_request_overlay(UIManager.OverlayType.PREP, context)
	SignalBus.inventory_changed.emit(current_profile)
	_on_request_music_track(MusicTrack.SHIPYARD)
	current_game_state = GameState.IN_GAME
	ui_manager.game_state_changed(current_game_state, _build_match_context())


func _on_request_prep_phase() -> void:
	await _enter_prep_phase()

func _on_request_game_state(state: GameState) -> void:
	if current_game_state == state:
		if OS.is_debug_build():
			printerr("Game state already set to " + _state_string(state) + ".")
		return
	if OS.is_debug_build():
		print("Game state changed from " + _state_string(current_game_state) + " to " + _state_string(state) + ".")

	match state:
		GameState.READY:
			reset_game_state()
			var ready_ctx : Dictionary = _build_match_context()
			ui_manager._on_request_ui_state(UIManager.UIState.MENU, ready_ctx)
			ui_manager._on_request_overlay(UIManager.OverlayType.NONE, ready_ctx)
			ProfileModule.save_profile(current_profile)
			match_manager._on_request_match_state(MatchManager.MatchState.NONE, ready_ctx)
			current_game_state = state
			ui_manager.game_state_changed(state, _build_match_context())
		GameState.IN_GAME:
			await _enter_prep_phase()

	


func _on_request_sfx(sfx_type: SFXType = SFXType.NONE) -> void:
	if sfx_type == SFXType.NONE:
		sfx_audio_stream_player.stop()
	else:
		sfx_audio_stream_player.stream = SFX_STREAMS[sfx_type]
		sfx_audio_stream_player.play()

func _on_request_music_track(music_track : MusicTrack = MusicTrack.NONE) -> void:
	if music_track == MusicTrack.NONE:
		music_audio_stream_player.stop()
	elif MUSIC_STREAMS[music_track] == music_audio_stream_player.stream:
		return
	else:
		music_audio_stream_player.stream = MUSIC_STREAMS[music_track]
		music_audio_stream_player.play()

func _on_request_profile_select() -> void:
	ui_manager._on_request_overlay(UIManager.OverlayType.PROFILE_SELECT, {"current_profile" : current_profile.get("profile_id", "None")})

func _on_request_load_profile(profile_id : String) -> void:
	current_profile = ProfileModule.load_profile(profile_id)
	if not current_profile and OS.is_debug_build():
		printerr("Failed to load profile: ", profile_id)
	#reset_game_state()
	#_on_request_game_state(GameState.IN_GAME)

func _on_request_new_profile(ship_name : String = "") -> void:
	current_profile = ProfileModule.generate_new_profile(ship_name)
	if not current_profile and OS.is_debug_build():
		printerr("Failed to create profile: ", ship_name)

func _on_request_delete_profile(profile_id : String) -> void:
	ProfileModule.delete_profile(profile_id)

func _on_request_save_profile() -> void:
	ProfileModule.save_profile(current_profile)
	if OS.is_debug_build():
		print("Saved profile: ", current_profile.get("profile_id", "None"))

func _on_request_accept_prep() -> void:
	var context : Dictionary = _build_match_context()
	ui_manager._on_request_overlay(UIManager.OverlayType.NONE, context)
	await get_tree().create_timer(0.1).timeout
	match_manager._on_request_match_state(MatchManager.MatchState.SYSTEM_PHASE, context)
	await get_tree().create_timer(0.1).timeout
	context = _build_match_context()
	ui_manager._on_request_ui_state(UIManager.UIState.SYSTEM_PHASE_HUD, context)
	_on_request_music_track(MusicTrack.PRECIPICE)
	

func _on_ship_disabled() -> void:
	var context : Dictionary = _build_match_context()
	ui_manager._on_request_overlay(UIManager.OverlayType.NONE, context)
	await get_tree().create_timer(0.1).timeout
	match_manager._on_request_match_state(MatchManager.MatchState.BOARDING_PHASE, context)
	await get_tree().create_timer(0.1).timeout
	context = _build_match_context()
	ui_manager._on_request_ui_state(UIManager.UIState.BOARDING_PHASE_HUD, context)


func _on_match_over() -> void:
	if _match_over_handled:
		return
	_match_over_handled = true
	var original_crew : Array = current_profile.get("crew", [])
	var roster_target_size : int = maxi(GameData.MAX_CREW, original_crew.size())

	var own_alive : Array[CrewData] = []
	var own_dead : Array[CrewData] = []
	for c : CrewData in match_manager.own_crew:
		if not is_instance_valid(c):
			continue
		if c.current_state == CrewData.CrewState.DEAD:
			own_dead.append(c)
		else:
			own_alive.append(c)

	var enemy_alive : bool = match_manager.other_crew.any(func(c : CrewData) -> bool:
		return is_instance_valid(c) and c.current_state != CrewData.CrewState.DEAD
	)

	var outcome : String = "DRAW"
	var stage_reward_mult : float = 0.25

	if own_alive.is_empty():
		outcome = "DEFEAT"
		stage_reward_mult = 0.0
	elif not enemy_alive:
		outcome = "VICTORY"
		stage_reward_mult = 1.0
	elif match_manager.phase_manager.disabled_ship == match_manager.other_ship and match_manager.phase_manager.boarding_turns_remaining > 0:
		outcome = "VICTORY"
		stage_reward_mult = 1.0
	elif match_manager.phase_manager.disabled_ship == match_manager.own_ship and match_manager.phase_manager.boarding_turns_remaining > 0:
		outcome = "DEFEAT"
		stage_reward_mult = 0.0

	# Update profile win/loss stats and record KIA crew (deduplicated by unique CrewData.id)
	var profile_stats : Dictionary = current_profile.get("stats", {"wins": 0, "losses": 0, "lost_crew": [], "lost_crew_ids": []})
	if outcome == "VICTORY":
		profile_stats["wins"] = int(profile_stats.get("wins", 0)) + 1
	elif outcome == "DEFEAT":
		profile_stats["losses"] = int(profile_stats.get("losses", 0)) + 1

	var lost_crew_list : Array = profile_stats.get("lost_crew", [])
	var lost_crew_ids : Array = profile_stats.get("lost_crew_ids", [])
	for dead_member : CrewData in own_dead:
		if not lost_crew_ids.has(dead_member.id):
			lost_crew_ids.append(dead_member.id)
			lost_crew_list.append(dead_member.crew_name)
	profile_stats["lost_crew"] = lost_crew_list
	profile_stats["lost_crew_ids"] = lost_crew_ids
	current_profile["stats"] = profile_stats
	var money_earned : float = GameData.BASE_MONEY_REWARD * stage_reward_mult
	current_profile["money"] = current_profile.get("money", 0.0) + money_earned

	# Award +100 victory XP to each surviving player crew member
	#if outcome == "VICTORY":
	for survivor : CrewData in own_alive:
		survivor.xp += GameData.BASE_XP_REWARD * stage_reward_mult
		survivor.xp_earned_this_match += GameData.BASE_XP_REWARD * stage_reward_mult

	# Build summary rows for survivors before resetting transient match counters
	var survivor_summaries : Array[Dictionary] = []
	var updated_crew : Array[CrewData] = []
	for survivor : CrewData in own_alive:
		survivor_summaries.append({
			"crew": survivor,
			"name": survivor.crew_name,
			"kills": survivor.current_kills.size(),
			"xp_gained": int(survivor.xp_earned_this_match),
			"leveled_up": survivor.can_level_up(),
		})
		survivor.reset_state()
		updated_crew.append(survivor)

	# Replace every dead crew member with a fresh Level 1 recruit
	while updated_crew.size() < roster_target_size:
		var recruit : CrewData = CrewData.generate(1)
		updated_crew.append(recruit)

	# Write the living + replacement CrewData array back to current_profile["crew"]
	current_profile["crew"] = updated_crew

	# Add salvaged weapons into current_profile["inventory"] on Victory or Draw
	var awarded_loot : Array[GameData.ItemType] = []
	if outcome != "DEFEAT":
		awarded_loot = match_manager.turn_manager.loot_pool.duplicate()
		var inventory : Dictionary = current_profile.get("inventory", {})
		for item : GameData.ItemType in awarded_loot:
			inventory[item] = int(inventory.get(item, 0)) + 1
		current_profile["inventory"] = inventory

	ProfileModule.save_profile(current_profile)

	var context : Dictionary = {
		"profile_data": current_profile,
		"outcome": outcome,
		"survivors": survivor_summaries,
		"fallen": match_manager.turn_manager.fallen_crew_names.duplicate(),
		"money_earned" : money_earned,
		"loot_gained": awarded_loot,
	}

	ui_manager._on_request_overlay(UIManager.OverlayType.NONE, context)
	await get_tree().create_timer(0.1).timeout
	match_manager._on_request_match_state(MatchManager.MatchState.SUMMARY, context)
	ui_manager._on_request_overlay(UIManager.OverlayType.SUMMARY, context)

func _generate_opponent_profile() -> Dictionary:
	var opp : Dictionary = GameData.PROFILE_TEMPLATE.duplicate(true)
	var wins : int = int(current_profile.get("stats", {}).get("wins", 0))
	opp["ship_name"] = "Raider"
	opp["inventory"] = {
		GameData.ItemType.PISTOL: GameData.MAX_CREW,
		GameData.ItemType.SMG: randi_range(1, 2),
		GameData.ItemType.SHOTGUN: randi_range(0, 1),
		GameData.ItemType.CARBINE: 1 if wins >= 1 else randi_range(0, 1),
		GameData.ItemType.BATTLE_RIFLE: 1 if wins >= 2 else 0,
	}
	return opp

func _init_crew_positions(is_player : bool = true) -> void:
	var helm_ranking : Array[CrewData] = []
	var ship_weapons_ranking : Array[CrewData] = []
	var sensors_ranking : Array[CrewData] = []
	var generator_ranking : Array[CrewData] = []
	var all_holding_pistol : bool = true
	var ship : ShipData = null
	var crew : Array[CrewData] = []
	var inventory : Dictionary = {}
	if is_player:
		crew = match_manager.own_crew #current_profile.get("crew", [])
		inventory = current_profile.get("inventory", {})
		ship = match_manager.own_ship
	else:
		crew = match_manager.other_crew#opponent_profile.get("crew", [])
		inventory = opponent_profile.get("inventory", {})
		ship = match_manager.other_ship
	if ship == null or crew == [] or inventory == {}:
		if OS.is_debug_build():
			printerr("Invalid ship: ", ship, " crew: ", crew, " or inventory: ", inventory)
			printerr("Own profile: ", current_profile)
			printerr("Opponent profile: ", opponent_profile)
		return
	for _crew_data : Variant in crew:
		if not _crew_data is CrewData:
			if OS.is_debug_build():
				printerr("Invalid crew data: ", _crew_data)
			continue
		var crew_data : CrewData = _crew_data
		if crew_data.current_item != GameData.ItemType.PISTOL:
			all_holding_pistol = false
		helm_ranking.append(crew_data)
		sensors_ranking.append(crew_data)
		ship_weapons_ranking.append(crew_data)
		generator_ranking.append(crew_data)
	helm_ranking.sort_custom(func(a : CrewData, b : CrewData) -> bool:
		return a.stats[GameData.StatType.HELMESMANSHIP] > b.stats[GameData.StatType.HELMESMANSHIP])
	helm_ranking[0].current_state = CrewData.CrewState.HELM
	var new_cell : CellData = ship.get_unoccupied_cell_of_type(CellData.CellType.HELM_STATION)
	var _displaced_dict : Dictionary = ship.place_crew_member_in_cell(helm_ranking[0], new_cell)
	if OS.is_debug_build():
		for value : Variant in _displaced_dict.values():
			if value != null:
				printerr("Displaced dict not empty for init helm: ", value)
	ship_weapons_ranking.erase(helm_ranking[0])
	sensors_ranking.erase(helm_ranking[0])
	generator_ranking.erase(helm_ranking[0])
	ship_weapons_ranking.sort_custom(func(a : CrewData, b : CrewData) -> bool:
		return a.stats[GameData.StatType.SHIP_WEAPONS] > b.stats[GameData.StatType.SHIP_WEAPONS])
	ship_weapons_ranking[0].current_state = CrewData.CrewState.SHIP_WEAPONS
	new_cell = ship.get_unoccupied_cell_of_type(CellData.CellType.WEAPONS_STATION)
	_displaced_dict = ship.place_crew_member_in_cell(ship_weapons_ranking[0], new_cell)
	if OS.is_debug_build():
		for value : Variant in _displaced_dict.values():
			if value != null:
				printerr("Displaced dict not empty for init ship weapons: ", value)
	sensors_ranking.erase(ship_weapons_ranking[0])
	generator_ranking.erase(ship_weapons_ranking[0])
	sensors_ranking.sort_custom(func(a : CrewData, b : CrewData) -> bool:
		return a.stats[GameData.StatType.SENSORS] > b.stats[GameData.StatType.SENSORS])
	sensors_ranking[0].current_state = CrewData.CrewState.SENSORS
	new_cell = ship.get_unoccupied_cell_of_type(CellData.CellType.SENSORS_STATION)
	_displaced_dict = ship.place_crew_member_in_cell(sensors_ranking[0], new_cell)
	generator_ranking.erase(sensors_ranking[0])
	if OS.is_debug_build():
		for value : Variant in _displaced_dict.values():
			if value != null:
				printerr("Displaced dict not empty for init sensors: ", value)
	generator_ranking.sort_custom(func(a : CrewData, b : CrewData) -> bool:
		return a.stats[GameData.StatType.GENERATORS] > b.stats[GameData.StatType.GENERATORS])
	generator_ranking[0].current_state = CrewData.CrewState.GENERATOR
	new_cell = ship.get_unoccupied_cell_of_type(CellData.CellType.GENERATOR_STATION)
	_displaced_dict = ship.place_crew_member_in_cell(generator_ranking[0], new_cell)
	if OS.is_debug_build():
		for value : Variant in _displaced_dict.values():
			if value != null:
				printerr("Displaced dict not empty for init generator: ", value)
	generator_ranking.remove_at(0)
	for remaining_crew : CrewData in generator_ranking:
		remaining_crew.current_state = CrewData.CrewState.RESTRAINED
		new_cell = ship.get_unoccupied_cell_of_type(CellData.CellType.AUX_SEAT)
		_displaced_dict = ship.place_crew_member_in_cell(remaining_crew, new_cell)
		if OS.is_debug_build():
			for value : Variant in _displaced_dict.values():
				if value != null:
					printerr("Displaced dict not empty for init aux seat: ", value)

	if all_holding_pistol:
		helm_ranking.sort_custom(func(a : CrewData, b : CrewData) -> bool:
			return a.stats[GameData.StatType.MARKSMANSHIP] > b.stats[GameData.StatType.MARKSMANSHIP])
		for battle_rifle : int in inventory.get(GameData.ItemType.BATTLE_RIFLE, 0):
			var crew_data : CrewData = helm_ranking.pop_front()
			if is_instance_valid(crew_data):
				equip_crew_member_item(crew_data, GameData.ItemType.BATTLE_RIFLE, is_player)
		for carbine : int in inventory.get(GameData.ItemType.CARBINE, 0):
			var crew_data : CrewData = helm_ranking.pop_front()
			if is_instance_valid(crew_data):
				equip_crew_member_item(crew_data, GameData.ItemType.CARBINE, is_player)
		for shotgun : int in inventory.get(GameData.ItemType.SHOTGUN, 0):
			var crew_data : CrewData = helm_ranking.pop_front()
			if is_instance_valid(crew_data):
				equip_crew_member_item(crew_data, GameData.ItemType.SHOTGUN, is_player)
		for smg : int in inventory.get(GameData.ItemType.SMG, 0):
			var crew_data : CrewData = helm_ranking.pop_front()
			if is_instance_valid(crew_data):
				equip_crew_member_item(crew_data, GameData.ItemType.SMG, is_player)

func equip_crew_member_item(crew_data : CrewData, item : GameData.ItemType, is_player : bool = true) -> void:
	var inventory : Dictionary = {}	
	if not is_player:
		inventory = opponent_profile.get("inventory", {})
	else:
		inventory = current_profile.get("inventory", {})
	var old_item : GameData.ItemType  = crew_data.current_item
	if item == old_item:
		if OS.is_debug_build():
			print("Same item already equipped.")
		return
	if inventory.get(item, 0) < 1:
		printerr("Item not present in inventory.")
		return
	inventory[item] -= 1
	crew_data.equip_item(item)
	crew_data.reload_current_item()
	if inventory.get(old_item, -1) == -1:
		inventory[old_item] = 0
	inventory[old_item] += 1
	if is_player:
		SignalBus.inventory_changed.emit(current_profile)


func _on_prep_crew_reposition(crew_data : CrewData, target_coords : Vector2i) -> void:
	if not is_instance_valid(match_manager) or match_manager.own_ship == null:
		return
	var target_cell : CellData = match_manager.own_ship.get_cell(target_coords)
	if target_cell == null or not target_cell.is_walkable():
		_on_request_sfx(SFXType.INVALID)
		return

	var origin_cell : CellData = crew_data.current_cell
	if origin_cell == target_cell:
		return

	var displaced_crew : CrewData = target_cell.crew_member

	# Assign moving crew to target cell
	var _displace_dict : Dictionary = match_manager.own_ship.place_crew_member_in_cell(crew_data, target_cell)

	# Vacate origin cell or swap displaced occupant into origin cell
	if origin_cell != null:
		if displaced_crew != null:
			_displace_dict = match_manager.own_ship.place_crew_member_in_cell(displaced_crew, origin_cell)
		else:
			origin_cell.crew_member = null
	elif displaced_crew != null:
		displaced_crew.current_cell = null
		displaced_crew.current_state = CrewData.CrewState.IDLE

	_on_request_sfx(SFXType.CLICK_TAP_2)
	SignalBus.prep_crew_position_changed.emit()

func _build_match_context() -> Dictionary:
	var ctx : Dictionary = {
		"profile_data": current_profile,
		"match_manager": match_manager,
	}
	if is_instance_valid(match_manager):
		ctx["phase_manager"] = match_manager.phase_manager
		ctx["own_ship"] = match_manager.own_ship
		ctx["other_ship"] = match_manager.other_ship
		ctx["ship_data"] = match_manager.own_ship
		ctx["own_crew"] = match_manager.own_crew
		ctx["other_crew"] = match_manager.other_crew
	return ctx

func _on_request_buy_item(item_type : GameData.ItemType) -> void:
	if item_type == GameData.ItemType.NO_ITEM:
		return

	var item_props : Dictionary = GameData.ITEM_DATA.get(item_type, {})
	var cost : float = float(item_props.get(GameData.ItemAttribute.COST, 0.0))
	if cost <= 0.0:
		_on_request_sfx(SFXType.INVALID)
		return

	var money : float = float(current_profile.get("money", 0.0))
	if money < cost:
		_on_request_sfx(SFXType.INVALID)
		return

	current_profile["money"] = money - cost
	var inventory : Dictionary = current_profile.get("inventory", {})
	inventory[item_type] = int(inventory.get(item_type, 0)) + 1
	current_profile["inventory"] = inventory

	_on_request_sfx(SFXType.WURBLE)
	ProfileModule.save_profile(current_profile)
	SignalBus.inventory_changed.emit(current_profile)


func _on_request_reroll_crew(crew_data : CrewData) -> void:
	if not is_instance_valid(crew_data) or crew_data.level != 1:
		_on_request_sfx(SFXType.INVALID)
		return

	var money : float = float(current_profile.get("money", 0.0))
	if money < GameData.REROLL_CREW_COST:
		_on_request_sfx(SFXType.INVALID)
		return

	current_profile["money"] = money - GameData.REROLL_CREW_COST

	# Reroll base stats and max HP while preserving name, portrait, gear, and ship station
	var rolled : CrewData = CrewData.generate(1)
	crew_data.max_health = rolled.max_health
	crew_data.current_health = rolled.max_health
	crew_data.stats = rolled.stats.duplicate(true)

	_on_request_sfx(SFXType.WURBLE)
	ProfileModule.save_profile(current_profile)
	SignalBus.inventory_changed.emit(current_profile)
