extends Node2D
class_name Pawn

const FRAME_TIME : float = 0.25
const FLASH_SPEED : float = 5.5
const PULSE_MODIFIER : float = 0.5
const BLUE_TEAM_COLOR : Color = Color(0, 0.55, 1, 1)
const BLUE_OUTLINE_COLOR : Color = Color.BLACK
const GREEN_TEAM_COLOR : Color = Color(0, 0.67, 0.08, 1)
const GREEN_OUTLINE_COLOR : Color = Color.RED
const HIGHLIGHT_COLOR : Color = Color.WHITE
const SELECTED_FLASH_COLOR : Color = Color(1.0, 0.92, 0.35, 1.0)

#const PULSING_OVERLAY_STATES : Array[CrewData.CrewState] = [
#	CrewData.CrewState.OVERWATCH,
#	CrewData.CrewState.HUNKERED_DOWN,
#]

const STATE_ICONS : Dictionary[CrewData.CrewState, Texture2D] = {
	CrewData.CrewState.IDLE: null,
	CrewData.CrewState.ACTING : null,
	CrewData.CrewState.DEAD : null,
	CrewData.CrewState.RESTRAINED: UIManager.BUCKLED_ICON,
	CrewData.CrewState.SENSORS: UIManager.SENSOR_ICON,
	CrewData.CrewState.GENERATOR: UIManager.GENERATOR_ICON,
	CrewData.CrewState.HELM: UIManager.PILOT_ICON,
	CrewData.CrewState.SHIP_WEAPONS: UIManager.CROSSHAIR_ICON,
	CrewData.CrewState.REPAIRING: UIManager.GEAR_ICON,
	CrewData.CrewState.OVERWATCH: UIManager.OVERWATCH_ICON,
	CrewData.CrewState.HUNKERED_DOWN: UIManager.DOWN_ICON,
}

@onready var actor_sprite: Sprite2D = $ActorSprite
@onready var weapon_sprite: Sprite2D = $ActorSprite/WeaponSprite
@onready var name_label: Label = $Label
@onready var shadow: Sprite2D = $ActorSprite/Shadow
@onready var overlay: Sprite2D = $Overlay # Hunkered and Overwatch states
@onready var flash: Sprite2D = $ActorSprite/Flash


var dim_overlay : bool = false
var flash_timer : float = 0.0
var is_selected : bool = false:
	set(value):
		if is_selected == value:
			return
		is_selected = value
		flash_timer = 0.0
		_reset_flash_visuals()
var is_peeking : bool = false
var _peek_rest_pos : Vector2 = Vector2.ZERO
var _peek_tween : Tween = null
var _recoil_tween : Tween = null
var dir : Vector2i = Vector2i.DOWN
var moving : bool = false:
	set(value):
		moving = value
		if moving:
			set_seated_offset(false)
		else:
			set_dir(dir)
var iterate_forwards : bool = true
var anim_timer : float = 0.0
var outline_shader : ShaderMaterial = null
var blue_team : bool = false:
	set(value):
		blue_team = value
		_set_outline_shader()
		_set_team_color()

var highlighted : bool = false:
	set(value):
		highlighted = value
		_set_outline_shader()

var bound_crew : CrewData = null


func _ready() -> void:
	if actor_sprite.material is ShaderMaterial:
		actor_sprite.material = actor_sprite.material.duplicate()
		outline_shader = actor_sprite.material as ShaderMaterial
	overlay.visible = false
	flash.self_modulate.a = 0.0

func initialize(crew_data : CrewData) -> void:
	bound_crew = crew_data
	crew_data.state_changed.connect(_on_crew_state_changed)
	crew_data.damaged.connect(func(_amount : float) -> void: damage_effect())
	crew_data.died.connect(die)
	if not SignalBus.select_crew.is_connected(_on_crew_selected):
		SignalBus.select_crew.connect(_on_crew_selected)
	set_weapon(crew_data.current_item)
	sync_seat_visuals()

func _on_crew_selected(crew : CrewData) -> void:
	is_selected = (is_instance_valid(bound_crew) and crew == bound_crew and bound_crew.current_state != CrewData.CrewState.DEAD)

func _is_flashing_active() -> bool:
	if not is_instance_valid(bound_crew) or bound_crew.current_state == CrewData.CrewState.DEAD:
		return false
	return is_selected or bound_crew.current_state == CrewData.CrewState.ACTING

func _reset_flash_visuals() -> void:
	_set_outline_shader()
	if is_instance_valid(name_label):
		if is_instance_valid(bound_crew) and bound_crew.current_state == CrewData.CrewState.DEAD:
			name_label.self_modulate = Color(0.5, 0.5, 0.5, 0.5)
		else:
			name_label.self_modulate = _get_base_label_color()

func set_dir(_dir : Vector2i = Vector2i.DOWN)  -> void:
	match _dir:
		Vector2i.DOWN:
			actor_sprite.frame = 1
			weapon_sprite.show_behind_parent = false
			weapon_sprite.scale = Vector2(0.75, 0.75)

		Vector2i.LEFT:
			actor_sprite.frame = 4
			weapon_sprite.show_behind_parent = false
			weapon_sprite.scale = Vector2(-0.75, 0.75)

		Vector2i.RIGHT:
			actor_sprite.frame = 7
			weapon_sprite.show_behind_parent = false
			weapon_sprite.scale = Vector2(0.75, 0.75)

		Vector2i.UP:
			actor_sprite.frame = 10
			weapon_sprite.show_behind_parent = true
			weapon_sprite.scale = Vector2(-0.75, 0.75)

		_:
			if OS.is_debug_build():
				printerr("Pawn.set_dir: invalid direction: ", _dir)
			return
	dir =  _dir

func _physics_process(delta: float) -> void:
	if moving:
		anim_timer += delta
		if anim_timer > FRAME_TIME:
			_process_move_anim()
			anim_timer = 0.0
	#if dim_overlay:
	#	overlay.self_modulate.a -= delta * PULSE_MODIFIER
	#	if overlay.self_modulate.a < 0.0:
	#		dim_overlay = false
	#		overlay.self_modulate.a = 0.0
	#else:
	#	overlay.self_modulate.a += delta * PULSE_MODIFIER
	#	if overlay.self_modulate.a > 0.7:
	#		dim_overlay = true
	#		overlay.self_modulate.a = 0.7
	if overlay.visible and is_instance_valid(bound_crew):# and bound_crew.current_state in PULSING_OVERLAY_STATES:
		if dim_overlay:
			overlay.self_modulate.a -= delta * PULSE_MODIFIER
			if overlay.self_modulate.a <= 0.08:
				dim_overlay = false
				overlay.self_modulate.a = 0.08
		else:
			overlay.self_modulate.a += delta * PULSE_MODIFIER
			if overlay.self_modulate.a >= 0.7:
				dim_overlay = true
				overlay.self_modulate.a = 0.7
	# Flash outline & nametag while selected or executing an action
	if _is_flashing_active():
		flash_timer += delta * FLASH_SPEED
		var pulse : float = 0.5 + 0.5 * sin(flash_timer)
		if is_instance_valid(outline_shader):
			outline_shader.set_shader_parameter("outline_color", _get_base_outline_color().lerp(SELECTED_FLASH_COLOR, pulse))
		if is_instance_valid(name_label):
			name_label.self_modulate = _get_base_label_color().lerp(SELECTED_FLASH_COLOR, pulse * 0.85)


func _process_move_anim() -> void:
	var last_frame : int = 1
	var first_frame : int = 1
	match dir:
		Vector2i.DOWN: #TODO iterate fowards then back
			last_frame = 2
			first_frame = 0

		Vector2i.LEFT:
			last_frame = 5
			first_frame = 3

		Vector2i.RIGHT:
			last_frame = 8
			first_frame = 6

		Vector2i.UP:
			last_frame = 11
			first_frame = 9

		_:
			if OS.is_debug_build():
				printerr("Pawn dir: invalid direction: ", dir)
	if actor_sprite.frame >= last_frame:
		iterate_forwards = false
	elif actor_sprite.frame <= first_frame:
		iterate_forwards = true
	
	if iterate_forwards:
		actor_sprite.frame += 1
		weapon_sprite.rotation_degrees = lerpf(weapon_sprite.rotation_degrees, -15.0, 0.3)
	else:
		actor_sprite.frame -= 1
		weapon_sprite.rotation_degrees = lerpf(weapon_sprite.rotation_degrees, 25.0, 0.3)

func _get_base_outline_color() -> Color:
	if highlighted:
		return HIGHLIGHT_COLOR
	return BLUE_OUTLINE_COLOR if blue_team else GREEN_OUTLINE_COLOR

func _set_outline_shader() -> void:
	if not is_instance_valid(outline_shader):
		return
	outline_shader.set_shader_parameter("outline_color", _get_base_outline_color())

func set_weapon(weapon : GameData.ItemType) -> void:
	weapon_sprite.texture = GameData.ITEM_DATA[weapon][GameData.ItemAttribute.ICON]

func damage_effect() -> void:
	if is_instance_valid(actor_sprite):
		actor_sprite.self_modulate = Color(3.0, 0.35, 0.35, 1.0)
	if is_instance_valid(outline_shader):
		outline_shader.set_shader_parameter("outline_color", Color.WHITE)

	var flash_tween : Tween = create_tween()
	flash_tween.tween_interval(0.12)
	flash_tween.tween_callback(func() -> void:
		_set_team_color()
		if not _is_flashing_active():
			_reset_flash_visuals()
	)

func _get_base_label_color() -> Color:
	return Color.WHITE if blue_team else Color.RED

func _set_team_color() -> void:
	var to_color : Color = BLUE_TEAM_COLOR if blue_team else GREEN_TEAM_COLOR
	if not _is_flashing_active():
		name_label.self_modulate = _get_base_label_color()
	var new_tween : Tween = create_tween()
	new_tween.tween_property(actor_sprite, "self_modulate", to_color, 0.25)

func die() -> void:
	moving = false
	is_selected = false
	overlay.visible = false
	if is_instance_valid(_peek_tween):
		_peek_tween.kill()
	if is_instance_valid(_recoil_tween):
		_recoil_tween.kill()
	var was_peeking : bool = is_peeking
	is_peeking = false
	if not was_peeking:
		set_seated_offset(false)

	var dir_roll : int = randi() % 2
	actor_sprite.rotation_degrees = -90.0 if dir_roll == 0 else 90.0
	z_index = 2
	name_label.self_modulate = Color(0.5, 0.5, 0.5, 0.5)
	shadow.visible = false
	var new_tween : Tween = create_tween()
	new_tween.tween_property(self, "modulate:a", 0.5, 2.0)

func set_seated_offset(seated : bool) -> void:
	if is_instance_valid(_peek_tween):
		_peek_tween.kill()
	if is_instance_valid(_recoil_tween):
		_recoil_tween.kill()
	is_peeking = false
	actor_sprite.position = Vector2.ZERO
	if seated:
		match dir:
			Vector2i.DOWN, Vector2i.UP:
				pass
			Vector2i.LEFT:
				actor_sprite.position.x = 15.0
			Vector2i.RIGHT:
				actor_sprite.position.x = -15.0

func sync_seat_visuals() -> void:
	if not is_instance_valid(bound_crew):
		set_seated_offset(false)
		overlay.visible = false
		return
	_on_crew_state_changed(bound_crew.current_state)

func _update_state_overlay(state : CrewData.CrewState) -> void:
	var tex : Texture2D = STATE_ICONS.get(state, null)
	if tex != null:
		overlay.texture = tex
		overlay.visible = true
		overlay.self_modulate.a = 0.25
		dim_overlay = false
	else:
		overlay.visible = false


func _on_crew_state_changed(new_state : CrewData.CrewState) -> void:
	if new_state != CrewData.CrewState.ACTING:
		moving = false

	_update_state_overlay(new_state)

	if not _is_flashing_active():
		_reset_flash_visuals()

	if CrewData.is_restrained_state(new_state):
		var is_aux_seat : bool = (new_state == CrewData.CrewState.RESTRAINED)
		if is_instance_valid(bound_crew) and bound_crew.current_cell != null:
			if bound_crew.current_cell.seat_orientation != Vector2i.ZERO:
				set_dir(bound_crew.current_cell.seat_orientation)
			is_aux_seat = (bound_crew.current_cell.cell_type == CellData.CellType.AUX_SEAT)
		set_seated_offset(is_aux_seat)
	elif not is_peeking:
		set_seated_offset(false)

# Step 1: Lean out into the peek offset and stay there while overwatch resolves
func peek_out(peek_offset : Vector2, face_dir : Vector2i = Vector2i.ZERO) -> void:
	if face_dir != Vector2i.ZERO:
		set_dir(face_dir)
	if peek_offset == Vector2.ZERO or is_peeking:
		return

	is_peeking = true
	_peek_rest_pos = actor_sprite.position
	if is_instance_valid(_peek_tween):
		_peek_tween.kill()
	_peek_tween = create_tween()
	_peek_tween.tween_property(actor_sprite, "position", _peek_rest_pos + peek_offset, 0.11).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await _peek_tween.finished


# Step 2: Fire weapon at the current (peeked or standing) position
func play_shoot_anim(shots : int = 1) -> void:
	_shoot_anim()
	match shots:
		1:
			await get_tree().create_timer(0.26).timeout
		2: 
			await get_tree().create_timer(0.11).timeout
		3:
			await get_tree().create_timer(0.055).timeout


# Step 3: Return to rest position if alive; no-op if killed while peeking
func peek_back() -> void:
	if not is_peeking:
		return
	if is_instance_valid(bound_crew) and bound_crew.current_state == CrewData.CrewState.DEAD:
		is_peeking = false
		return

	if is_instance_valid(_recoil_tween):
		_recoil_tween.kill()
	if is_instance_valid(_peek_tween):
		_peek_tween.kill()
	_peek_tween = create_tween()
	_peek_tween.tween_property(actor_sprite, "position", _peek_rest_pos, 0.11).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await _peek_tween.finished
	is_peeking = false


func _shoot_anim() -> void:
	overlay.visible = false
	if is_instance_valid(_recoil_tween):
		_recoil_tween.kill()
	var base_pos : Vector2 = actor_sprite.position
	var recoil_offset : Vector2 = -Vector2(dir) * 4.0
	actor_sprite.position = base_pos + recoil_offset
	flash.self_modulate.a = 1.0
	_recoil_tween = create_tween()
	_recoil_tween.set_parallel(true)
	_recoil_tween.tween_property(flash, "self_modulate:a", 0.0, 0.1)
	_recoil_tween.tween_property(actor_sprite, "position", base_pos, 0.25)

func get_muzzle_global_pos() -> Vector2:
	return weapon_sprite.global_position if is_instance_valid(weapon_sprite) else global_position