extends CanvasLayer
class_name UIManager

const MODAL_FOCUS_OVERLAYS : Array[OverlayType] = [
	OverlayType.CREDITS,
	OverlayType.OPTIONS,
	OverlayType.PROFILE_SELECT,
	OverlayType.PREP,
	OverlayType.SUMMARY,
]

const BUCKLED_ICON : Texture2D = preload("res://ui/assets/buckled.png")
const CROSSHAIR_ICON : Texture2D = preload("res://ui/assets/crosshair.png")
const DOWN_ICON : Texture2D = preload("res://ui/assets/down.png")
const GEAR_ICON : Texture2D = preload("res://ui/assets/gear.png")
const GENERATOR_ICON : Texture2D = preload("res://ui/assets/generator.png")
const MOVE_ICON : Texture2D = preload("res://ui/assets/move.png")
const OVERWATCH_ICON : Texture2D = preload("res://ui/assets/overwatch.png")
const PILOT_ICON : Texture2D = preload("res://ui/assets/pilot.png")
const RELOAD_ICON : Texture2D = preload("res://ui/assets/reload.png")
const SENSOR_ICON : Texture2D = preload("res://ui/assets/sensor.png")
const SKIP_ICON : Texture2D = preload("res://ui/assets/skip.png")
const SKULL_ICON : Texture2D = preload("res://ui/assets/skull.png")
const UNBUCKLE_ICON : Texture2D = preload("res://ui/assets/unbuckle.png")

enum UIState {
	MENU,
	SYSTEM_PHASE_HUD,
	BOARDING_PHASE_HUD,
}

enum OverlayType {
	NONE,
	CREDITS,
	OPTIONS,
	PROFILE_SELECT,
	PREP,
	SYSTEM_ACTION,
	BOARDING_ACTION,
	SUMMARY,
}

const UI_STATE_SCENES : Dictionary[UIState, PackedScene] = {
	UIState.MENU : preload("res://ui/menu.tscn"),
	UIState.SYSTEM_PHASE_HUD : preload("res://ui/system_hud.tscn"),
	UIState.BOARDING_PHASE_HUD : preload("res://ui/boarding_hud.tscn"),
}
const OVERLAY_SCENES : Dictionary[OverlayType, PackedScene] = {
	OverlayType.NONE : null,
	OverlayType.CREDITS : preload("res://ui/credits.tscn"),
	OverlayType.OPTIONS : preload("res://ui/options.tscn"),
	OverlayType.PROFILE_SELECT : preload("res://ui/profile_select.tscn"),
	OverlayType.PREP : preload("res://ui/prep.tscn"),
	OverlayType.SYSTEM_ACTION : preload("res://ui/system_action.tscn"),
	OverlayType.BOARDING_ACTION : preload("res://ui/boarding_action.tscn"),
	OverlayType.SUMMARY : preload("res://ui/summary.tscn"),
}

const OVERLAY_TYPE_TO_STRING_DICT : Dictionary[OverlayType, String] = {
	OverlayType.NONE : "None",
	OverlayType.CREDITS : "Credits",
	OverlayType.OPTIONS : "Options",
	OverlayType.PROFILE_SELECT : "ProfileSelect",
	OverlayType.PREP : "Prep",
	OverlayType.SYSTEM_ACTION : "SystemAction",
	OverlayType.BOARDING_ACTION : "BoardingAction",
	OverlayType.SUMMARY : "Summary",
}
static func _overlay_string(type : OverlayType) -> String:
	return OVERLAY_TYPE_TO_STRING_DICT[type]

var overlays : Array[Control] = []

var fallback_ui_state : UIState = UIState.MENU
var current_ui_state : UIState = UIState.MENU

var main_menu_instance : Menu = null
var system_hud_instance : SystemHUD = null
var boarding_hud_instance : BoardingHud = null

var debug_fps_label : Label = null

var log_entries : Array[Dictionary] = [] # { "text": String, "is_roll": bool }
var show_rolls : bool = false

func _ready() -> void:
	var _err : Error = Error.OK
	_err = SignalBus.add_to_log.connect(_on_add_to_log) as Error
	if not _err == Error.OK and OS.is_debug_build():
		printerr("UIManager failed to connect add_to_log signal.")
	_err = SignalBus.request_overlay.connect(_on_request_overlay) as Error
	if not _err == Error.OK and OS.is_debug_build():
		printerr("UIManager failed to connect request overlay signal.")
	_err = SignalBus.request_free_overlay.connect(_on_request_free_overlay) as Error
	if not _err == Error.OK and OS.is_debug_build():
		printerr("UIManager failed to connect request_free_overlay signal.")
	_err = SignalBus.request_resume.connect(_on_request_resume) as Error
	if not _err == Error.OK and OS.is_debug_build():
		printerr("UIManager failed to connect request resume signal.")
	_err = SignalBus.request_focus_hud_action.connect(_on_request_focus_hud_action) as Error
	if not _err == Error.OK and OS.is_debug_build():
		printerr("UIManager failed to connect request_focus_hud_action signal.")
	_err = SignalBus.back_pressed.connect(_on_back_pressed) as Error
	_err = SignalBus.log_rolls.connect(_on_log_rolls) as Error
	_err = SignalBus.request_show_rolls.connect(_on_request_show_rolls) as Error
	_err = SignalBus.request_focus_menu.connect(_on_request_focus_menu) as Error
	if OS.is_debug_build():
		#debug_fps_label = Label.new()
		#add_child(debug_fps_label)
		#debug_fps_label.z_index = 999
		show_rolls = true
	else:
		set_process(false)

	main_menu_instance = UI_STATE_SCENES[UIState.MENU].instantiate()
	add_child(main_menu_instance)
	main_menu_instance.name = "MainMenu"

	system_hud_instance = UI_STATE_SCENES[UIState.SYSTEM_PHASE_HUD].instantiate()
	add_child(system_hud_instance)
	system_hud_instance.name = "SystemHUD"
	system_hud_instance.visible = false

	boarding_hud_instance = UI_STATE_SCENES[UIState.BOARDING_PHASE_HUD].instantiate()
	add_child(boarding_hud_instance)
	boarding_hud_instance.name = "BoardingHUD"
	boarding_hud_instance.visible = false

	_refresh_focus.call_deferred()

func _process(_delta : float) -> void:
	if is_instance_valid(debug_fps_label) and not debug_fps_label.is_queued_for_deletion():
		debug_fps_label.text = "FPS: " + str(Engine.get_frames_per_second()).pad_decimals(1)

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("back"):
		_on_back_pressed()
	if OS.is_debug_build() and event.is_action_pressed("dev_key"):
		visible = !visible

func _on_back_pressed() -> void:
	if current_ui_state == UIState.MENU:
		var visible_overlay : bool = _free_visible_overlays()
		if visible_overlay:
			return
	_on_request_resume()

func _on_request_resume() -> void:
	_on_request_ui_state(fallback_ui_state, {})

func _free_visible_overlays() -> bool:
	var found : bool = false
	var to_remove : Array[Control] = []
	for overlay : Control in overlays:
		if not is_instance_valid(overlay) or overlay.is_queued_for_deletion():
			to_remove.append(overlay)
			continue
		if overlay.is_visible_in_tree():
			found = true
			to_remove.append(overlay)
	#if OS.is_debug_build():
	#	print("Visible overlays freed: ", to_remove)
	for overlay : Control in to_remove:
		overlays.erase(overlay)
		if is_instance_valid(overlay) and not overlay.is_queued_for_deletion():
			overlay.queue_free()
	
	return found

func _on_request_overlay(overlay_type : OverlayType = OverlayType.NONE, context : Dictionary = {}) -> void:
	if overlay_type == OverlayType.NONE:
		var _visible_overlay : bool = _free_visible_overlays()
		_refresh_focus.call_deferred()
		return
	if not OVERLAY_SCENES[overlay_type] is PackedScene:
		printerr("No overlay scene found for overlay type: " + _overlay_string(overlay_type))
		return

	_on_request_free_overlay(overlay_type)
	var overlay_instance : Control = OVERLAY_SCENES[overlay_type].instantiate()

	match overlay_type:
		OverlayType.CREDITS, OverlayType.OPTIONS, OverlayType.PROFILE_SELECT:
			main_menu_instance.add_child(overlay_instance)

		OverlayType.PREP, OverlayType.SYSTEM_ACTION, OverlayType.BOARDING_ACTION, OverlayType.SUMMARY:
			if current_ui_state == UIState.SYSTEM_PHASE_HUD or fallback_ui_state == UIState.SYSTEM_PHASE_HUD:
				if is_instance_valid(system_hud_instance):
					system_hud_instance.right_sidebar.visible = (overlay_type != OverlayType.PREP)
					system_hud_instance.add_child(overlay_instance)
			elif current_ui_state == UIState.BOARDING_PHASE_HUD or fallback_ui_state == UIState.BOARDING_PHASE_HUD:
				var summary_screen : Control =  _get_visible_overlay(OverlayType.SUMMARY)
				if is_instance_valid(summary_screen):
					return
				boarding_hud_instance.add_child(overlay_instance)

	if is_instance_valid(overlay_instance):
		overlay_instance.name = "Overlay_" + _overlay_string(overlay_type)
		if overlay_instance.has_method("initialize"):
			overlay_instance.initialize(context)
		overlay_instance.set_meta("overlay_type", overlay_type)
		overlay_instance.tree_exited.connect(_refresh_focus.call_deferred)
		overlays.append(overlay_instance)
		_refresh_focus.call_deferred()


func _on_request_ui_state(state : UIState = UIState.MENU, context : Dictionary = {}) -> void:
	if state == current_ui_state and context.is_empty():
		_refresh_focus.call_deferred()
		return

	main_menu_instance.visible = false
	system_hud_instance.visible = false
	boarding_hud_instance.visible = false
	var current_ui_instance : Control = null
	match state:
		UIState.MENU:
			current_ui_instance = main_menu_instance
			if current_ui_state != UIState.MENU:
				fallback_ui_state = current_ui_state
		UIState.SYSTEM_PHASE_HUD:
			current_ui_instance = system_hud_instance
			fallback_ui_state = UIState.MENU
		UIState.BOARDING_PHASE_HUD:
			current_ui_instance = boarding_hud_instance
			fallback_ui_state = UIState.MENU

	var hud_context : Dictionary = context.duplicate()
	hud_context["log_entries"] = log_entries
	hud_context["show_rolls"] = show_rolls

	current_ui_instance.visible = true
	if current_ui_instance.has_method("initialize"):
		current_ui_instance.initialize(hud_context)

	current_ui_state = state
	_refresh_focus.call_deferred()


func game_state_changed(game_state : GameManager.GameState, _context : Dictionary = {}) -> void:
	if is_instance_valid(main_menu_instance):
		await get_tree().create_timer(0.1).timeout
		main_menu_instance.game_state_changed(game_state)
		_refresh_focus.call_deferred()


func _on_request_free_overlay(overlay_type : UIManager.OverlayType) -> void:
	for i : int in range(overlays.size() - 1, -1, -1):
		var overlay : Control = overlays[i]
		if not is_instance_valid(overlay) or overlay.is_queued_for_deletion():
			overlays.remove_at(i)
			continue
		var _meta_type : Variant = overlay.get_meta("overlay_type", OverlayType.NONE)
		if not _meta_type is int or _meta_type < 0:
			continue
		if overlay_type == (_meta_type as OverlayType):
			overlay.queue_free()
			overlays.remove_at(i)
	_refresh_focus.call_deferred()
func clear_log() -> void:
	log_entries.clear()
	if is_instance_valid(system_hud_instance) and is_instance_valid(system_hud_instance.combat_log):
		system_hud_instance.combat_log.clear()
	if is_instance_valid(boarding_hud_instance) and is_instance_valid(boarding_hud_instance.combat_log):
		boarding_hud_instance.combat_log.clear()


func _on_add_to_log(message : String) -> void:
	log_entries.append({ "text": message, "is_roll": false })
	SignalBus.log_entry_appended.emit(message, false)
	if OS.is_debug_build():
		print(message)


func _on_log_rolls(message : String) -> void:
	log_entries.append({ "text": message, "is_roll": true })
	SignalBus.log_entry_appended.emit(message, true)
	if OS.is_debug_build() and show_rolls:
		print("  -> ", message)


func _on_request_show_rolls(show : bool) -> void:
	if show_rolls == show:
		return
	show_rolls = show
	SignalBus.show_rolls_changed.emit(show_rolls, log_entries)

func _unhandled_input(event : InputEvent) -> void:
	if event.is_action_pressed("focus_hud"):
		if _toggle_hud_action_focus():
			get_viewport().set_input_as_handled()


func _toggle_hud_action_focus() -> bool:
	var viewport : Viewport = get_viewport()
	if not is_instance_valid(viewport):
		return false

	# If an action bar button is currently focused during Boarding Phase, release back to the grid
	var current_focus : Control = viewport.gui_get_focus_owner()
	if current_ui_state == UIState.BOARDING_PHASE_HUD and is_instance_valid(current_focus):
		viewport.gui_release_focus()
		SignalBus.request_sfx.emit(GameManager.SFXType.CLICK_TAP_1)
		return true

	# Otherwise focus the visible action bar (SYSTEM_ACTION or BOARDING_ACTION)
	var target_type : OverlayType = (
		OverlayType.SYSTEM_ACTION
		if current_ui_state == UIState.SYSTEM_PHASE_HUD else
		OverlayType.BOARDING_ACTION
	)
	var action_overlay : Control = _get_visible_overlay(target_type)
	if is_instance_valid(action_overlay):
		_focus_container(action_overlay)
		SignalBus.request_sfx.emit(GameManager.SFXType.CLICK_TAP_1)
		return true
	return false


func _get_visible_overlay(target_type : OverlayType) -> Control:
	for i : int in range(overlays.size() - 1, -1, -1):
		var overlay : Control = overlays[i]
		if not is_instance_valid(overlay) or overlay.is_queued_for_deletion():
			continue
		if not overlay.is_visible_in_tree():
			continue
		if (overlay.get_meta("overlay_type", OverlayType.NONE) as OverlayType) == target_type:
			return overlay
	return null

func _refresh_focus() -> void:
	if not is_inside_tree():
		return

	# 1. Highest-priority visible modal overlay currently on screen
	for i : int in range(overlays.size() - 1, -1, -1):
		var overlay : Control = overlays[i]
		if not is_instance_valid(overlay) or overlay.is_queued_for_deletion():
			continue
		if not overlay.is_visible_in_tree():
			continue
		var ov_type : OverlayType = overlay.get_meta("overlay_type", OverlayType.NONE) as OverlayType
		if ov_type in MODAL_FOCUS_OVERLAYS:
			_focus_container(overlay)
			return

	# 2. Main Menu when active
	if current_ui_state == UIState.MENU and is_instance_valid(main_menu_instance) and main_menu_instance.is_visible_in_tree():
		_focus_container(main_menu_instance)
		return
	# 3. System Phase: auto-focus SYSTEM_ACTION so Arrows/D-Pad + Enter/A cycle station actions immediately
	if current_ui_state == UIState.SYSTEM_PHASE_HUD:
		var sys_overlay : Control = _get_visible_overlay(OverlayType.SYSTEM_ACTION)
		if is_instance_valid(sys_overlay):
			_focus_container(sys_overlay)
			return
	# 4. Active tactical HUD (no modal open): release focus so Space / Arrow keys stay bound to grid controls
	var viewport : Viewport = get_viewport()
	if is_instance_valid(viewport):
		viewport.gui_release_focus()


func _focus_container(root : Control) -> void:
	if not is_instance_valid(root) or not root.is_visible_in_tree():
		return

	# Keep existing focus if it is already inside this active container and still valid
	var viewport : Viewport = get_viewport()
	var current_focus : Control = viewport.gui_get_focus_owner() if is_instance_valid(viewport) else null
	if is_instance_valid(current_focus) and current_focus.is_visible_in_tree() and root.is_ancestor_of(current_focus):
		if not (current_focus is BaseButton and (current_focus as BaseButton).disabled):
			return

	# Tier 1: Explicit initial focus hook defined by the screen/overlay
	if root.has_method("get_initial_focus"):
		var preferred : Variant = root.call("get_initial_focus")
		if preferred is Control and is_instance_valid(preferred) and (preferred as Control).is_visible_in_tree():
			(preferred as Control).grab_focus()
			return

	# Tier 2: Automatic fallback to the first visible, enabled focusable Control
	var fallback : Control = _find_first_focusable(root)
	if is_instance_valid(fallback):
		fallback.grab_focus()


func _find_first_focusable(node : Node) -> Control:
	if node is Control:
		var ctrl : Control = node as Control
		if not ctrl.visible:
			return null
		if ctrl.focus_mode != Control.FOCUS_NONE and ctrl.is_visible_in_tree():
			if not (ctrl is BaseButton and (ctrl as BaseButton).disabled):
				return ctrl

	for child : Node in node.get_children():
		var found : Control = _find_first_focusable(child)
		if is_instance_valid(found):
			return found
	return null

# In UIManager.gd (replaces the duplicate loop in focus_active_hud_buttons):
func _on_request_focus_hud_action() -> void:
	if focus_active_hud_buttons():
		SignalBus.request_sfx.emit(GameManager.SFXType.CLICK_TAP_1)


func focus_active_hud_buttons() -> bool:
	if not is_inside_tree():
		return false

	var target_type : OverlayType = OverlayType.NONE
	if current_ui_state == UIState.SYSTEM_PHASE_HUD:
		target_type = OverlayType.SYSTEM_ACTION
	elif current_ui_state == UIState.BOARDING_PHASE_HUD:
		target_type = OverlayType.BOARDING_ACTION
	else:
		return false

	var action_overlay : Control = _get_visible_overlay(target_type)
	if is_instance_valid(action_overlay):
		_focus_container(action_overlay)
		return true
	return false

func _on_request_focus_menu() -> void:
	if is_instance_valid(main_menu_instance) and main_menu_instance.is_visible_in_tree():
		var fallback : Control = _find_first_focusable(main_menu_instance)
		if is_instance_valid(fallback):
			fallback.grab_focus()

#func _on_request_overlay(overlay_type: OverlayType = OverlayType.NONE, context : Dictionary = {}) -> void:
#	if overlay_type == OverlayType.NONE:
#		var _visible_overlay : bool = _free_visible_overlays()
#		#if is_instance_valid(system_hud_instance):
#		#	system_hud_instance.right_sidebar.visible = true
#		return
#	if not OVERLAY_SCENES[overlay_type] is PackedScene:
#		printerr("No overlay scene found for overlay type: " + _overlay_string(overlay_type))
#		return
#
#	# Free any existing instance of the same overlay type before creating the replacement
#	_on_request_free_overlay(overlay_type)
#	var overlay_instance : Control = OVERLAY_SCENES[overlay_type].instantiate()
#
#	match overlay_type:
#		OverlayType.CREDITS, OverlayType.OPTIONS, OverlayType.PROFILE_SELECT:
#			main_menu_instance.add_child(overlay_instance)
#
#		OverlayType.PREP, OverlayType.SYSTEM_ACTION, OverlayType.BOARDING_ACTION, OverlayType.SUMMARY:
#			if current_ui_state == UIState.SYSTEM_PHASE_HUD or fallback_ui_state == UIState.SYSTEM_PHASE_HUD:
#				if is_instance_valid(system_hud_instance):
#					system_hud_instance.right_sidebar.visible = !overlay_type == OverlayType.PREP
#					system_hud_instance.add_child(overlay_instance)
#			elif current_ui_state == UIState.BOARDING_PHASE_HUD or fallback_ui_state == UIState.BOARDING_PHASE_HUD:
#				boarding_hud_instance.add_child(overlay_instance)
#
#	if is_instance_valid(overlay_instance):
#		overlay_instance.name = "Overlay_" + _overlay_string(overlay_type)
#		#if OS.is_debug_build():
#		#	print("Showing overlay: " + overlay_instance.name)
#		if overlay_instance.has_method("initialize"):
#			overlay_instance.initialize(context)
#		overlay_instance.set_meta("overlay_type", overlay_type)
#		overlays.append(overlay_instance)
#
#func _on_request_ui_state(state: UIState = UIState.MENU, context : Dictionary = {}) -> void:
#	if state == current_ui_state and context.is_empty():
#		return
#
#	main_menu_instance.visible = false
#	system_hud_instance.visible = false
#	boarding_hud_instance.visible = false
#	var current_ui_instance : Control = null
#	match state:
#		UIState.MENU:
#			current_ui_instance = main_menu_instance
#			if current_ui_state != UIState.MENU:
#				fallback_ui_state = current_ui_state
#		UIState.SYSTEM_PHASE_HUD:
#			current_ui_instance = system_hud_instance
#			fallback_ui_state = UIState.MENU
#		UIState.BOARDING_PHASE_HUD:
#			current_ui_instance = boarding_hud_instance
#			fallback_ui_state = UIState.MENU
#
#	var hud_context : Dictionary = context.duplicate()
#	hud_context["log_entries"] = log_entries
#	hud_context["show_rolls"] = show_rolls
#
#	current_ui_instance.visible = true
#	if current_ui_instance.has_method("initialize"):
#		current_ui_instance.initialize(hud_context)
#
#	current_ui_state = state
#
#
#func game_state_changed(game_state : GameManager.GameState, _context : Dictionary = {}) -> void:
#	if is_instance_valid(main_menu_instance):
#		await get_tree().create_timer(0.1).timeout
#		main_menu_instance.game_state_changed(game_state)
#
#func _on_request_free_overlay(overlay_type : UIManager.OverlayType) -> void:
#	for i : int in range(overlays.size() - 1, -1, -1):
#		var overlay : Control = overlays[i]
#		if not is_instance_valid(overlay) or overlay.is_queued_for_deletion():
#			overlays.remove_at(i)
#			continue
#		var _meta_type : Variant = overlay.get_meta("overlay_type", OverlayType.NONE)
#		if not _meta_type is int or _meta_type < 0:
#			if OS.is_debug_build():
#				printerr("⛔ERROR: Value is not an int or is negative for enum conversion: " + str(_meta_type))
#				print_stack()
#			continue
#		if overlay_type == (_meta_type as OverlayType):
#			overlay.queue_free()
#			overlays.remove_at(i)
			
