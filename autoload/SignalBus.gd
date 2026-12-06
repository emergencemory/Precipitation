extends Node
class_name MessageBus

signal toggle_control_lock
signal toggle_touchscreen
signal toggle_controller
signal toggle_keyboard_mouse
signal add_to_log(msg : String)
signal log_rolls(entry : String)
signal log_entry_appended(entry : String, is_roll : bool)
signal request_show_rolls(show : bool)
signal show_rolls_changed(show : bool, entries : Array[Dictionary])

signal request_ui_state(state : UIManager.UIState)
signal request_game_state(state : GameManager.GameState)
signal request_match_state(state : MatchManager.MatchState, context : Dictionary)
signal request_system_state(state : PhaseManager.SystemState)
signal request_resume
signal request_accept_prep
signal ship_disabled
signal match_over
signal request_profile_select
signal request_load_profile(profile_id : String)
signal request_new_profile(ship_name : String)
signal request_delete_profile(profile_id : String)
signal request_overlay(overlay_type : UIManager.OverlayType, context : Dictionary)
signal request_free_overlay(overlay_type : UIManager.OverlayType)
signal request_sfx(sfx_type : GameManager.SFXType)
signal inventory_changed(current_profile : Dictionary)
signal request_equip(
	crew_data : CrewData, 
	item_type : GameData.ItemType, 
	is_player : bool
)
signal select_crew(crew_data : CrewData)
signal prep_crew_reposition(crew_data : CrewData, target_coords : Vector2i)
signal prep_crew_position_changed
signal toggle_proceed_button_disable(disable : bool)
signal resolve_phase_requested
signal active_boarding_unit_changed(crew_data : CrewData)
signal request_prep_phase
#signal crew_state_changed()
signal bind_turn_manager(turn_manager : TurnManager)
signal execute_crew_action_requested(action_type : CrewData.ActionType)
signal prime_crew_action_requested(action_type : CrewData.ActionType)
signal request_zoom(out : bool)
#signal debug_disable_self
#signal debug_disable_other
signal debug_lose
signal debug_win
signal request_save_profile
signal tactical_kinematics_updated(
	enemy_bearing_rad : float, 
	nav_advantage : float, 
	radar_norm_pos : Vector2
)
signal star_maneuver_updated(
	active : bool, 
	turn_angle_rad : float, 
	speed_mult : float
)
signal star_impulse_requested(push_dir : Vector2, magnitude : float)
signal radar_volley_fired(
	weapon_type : ShipData.ShipWeaponType, 
	from_player : bool, 
	target_norm_pos : Vector2, 
	did_hit : bool
)
signal radar_torpedoes_updated(torpedoes : Array[Dictionary])
signal weapon_cooldown_updated(
	own_progress : float,
	own_ready : bool,
	own_weapon : ShipData.ShipWeaponType,
	enemy_progress : float,
	enemy_ready : bool,
	enemy_weapon : ShipData.ShipWeaponType
)
signal request_boarding_withdraw
signal request_buy_item(item_type : GameData.ItemType)
signal request_reroll_crew(crew_data : CrewData)
signal back_pressed
signal request_camera_pan(screen_delta : Vector2)
signal request_camera_zoom(zoom_factor : float, screen_focal_pos : Vector2)
signal request_focus_hud_action
signal request_focus_menu

func _init_signals() -> void:
	toggle_control_lock.emit()
	toggle_touchscreen.emit()
	toggle_controller.emit()
	toggle_keyboard_mouse.emit()
	add_to_log.emit("")
	log_entry_appended.emit("", false)
	request_show_rolls.emit(false)
	show_rolls_changed.emit(false, [])
	request_ui_state.emit(UIManager.UIState.MENU)
	request_game_state.emit(GameManager.GameState.READY)
	request_resume.emit()
	request_match_state.emit(MatchManager.MatchState.NONE, {})
	request_system_state.emit(PhaseManager.SystemState)
	request_accept_prep.emit()
	ship_disabled.emit()
	match_over.emit()
	request_load_profile.emit("")
	request_new_profile.emit("")
	request_delete_profile.emit("")
	request_profile_select.emit()
	request_overlay.emit(UIManager.OverlayType.NONE, {})
	request_free_overlay.emit(UIManager.OverlayType.NONE)
	request_sfx.emit(GameManager.SFXType.NONE)
	inventory_changed.emit({})
	request_equip.emit(null, GameData.ItemType.NO_ITEM, false)
	select_crew.emit(null)
	prep_crew_reposition.emit(null, Vector2i.ZERO)
	prep_crew_position_changed.emit()
	toggle_proceed_button_disable.emit(false)
	resolve_phase_requested.emit()
	active_boarding_unit_changed.emit(null)
	request_prep_phase.emit()
	#crew_state_changed.emit(null)
	bind_turn_manager.emit(null)
	execute_crew_action_requested.emit(CrewData.ActionType.PASS)
	prime_crew_action_requested.emit(CrewData.ActionType.PASS)
	request_zoom.emit(false)
	#debug_disable_self.emit()
	#debug_disable_other.emit()
	debug_lose.emit()
	debug_win.emit()        
	request_save_profile.emit()  
	tactical_kinematics_updated.emit(0.0, 0.0, Vector2.ZERO, Vector2i.ZERO)
	star_maneuver_updated.emit(false, 0.0, 0.0)
	star_impulse_requested.emit(Vector2.ZERO, 0.0)
	radar_volley_fired.emit(ShipData.ShipWeaponType.PDC, false, Vector2.ZERO, false)
	radar_torpedoes_updated.emit([])
	weapon_cooldown_updated.emit(0.0, false, ShipData.ShipWeaponType.NONE, 0.0, false, ShipData.ShipWeaponType.NONE)
	request_boarding_withdraw.emit()
	request_buy_item.emit(GameData.ItemType.NO_ITEM)
	request_reroll_crew.emit(null)
	back_pressed.emit()
	request_camera_pan.emit(Vector2.ZERO)
	request_camera_zoom.emit(0.0, Vector2.ZERO)
	request_focus_hud_action.emit()
	request_focus_menu.emit()

func emit_roll_log(category : String, data : Dictionary) -> void:
	var parts : Array[String] = []
	for key : Variant in data.keys():
		var val : Variant = data[key]
		if val is float:
			parts.append("%s: %.2f" % [str(key), val])
		else:
			parts.append("%s: %s" % [str(key), str(val)])
	log_rolls.emit("[%s] %s" % [category, " | ".join(parts)])