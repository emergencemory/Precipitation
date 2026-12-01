extends Node2D
class_name Pawn

const FRAME_TIME : float = 0.25
const BLUE_TEAM_COLOR : Color = Color(0, 0.55, 1, 1)
const BLUE_OUTLINE_COLOR : Color = Color.BLACK
const GREEN_TEAM_COLOR : Color = Color(0, 0.67, 0.08, 1)
const GREEN_OUTLINE_COLOR : Color = Color.RED
const HIGHLIGHT_COLOR : Color = Color.WHITE

@onready var actor_sprite: Sprite2D = $ActorSprite
@onready var weapon_sprite: Sprite2D = $ActorSprite/WeaponSprite
@onready var name_label: Label = $Label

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



func _ready() -> void:
	outline_shader = actor_sprite.material

func initialize(crew_data : CrewData) -> void:
	crew_data.state_changed.connect(_on_crew_state_changed)
	crew_data.damaged.connect(func(_amount : float) -> void: damage_effect())
	crew_data.died.connect(die)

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
		
func _set_outline_shader() -> void:
	if not is_instance_valid(outline_shader):
		if OS.is_debug_build():
			printerr("Outline shader not valid.")
		return
	if highlighted:
		outline_shader.set_shader_parameter("outline_color", HIGHLIGHT_COLOR)
	else:
		if blue_team:
			outline_shader.set_shader_parameter("outline_color", BLUE_OUTLINE_COLOR)
		else:
			outline_shader.set_shader_parameter("outline_color", GREEN_OUTLINE_COLOR)

func set_weapon(weapon : GameData.ItemType) -> void:
	weapon_sprite.texture = GameData.ITEM_DATA[weapon][GameData.ItemAttribute.ICON]

func damage_effect() -> void:
	actor_sprite.self_modulate = Color(15, 15, 15, 15)
	_set_team_color()

func _set_team_color() -> void:
	var to_color : Color = Color.WHITE
	if blue_team:
		to_color = BLUE_TEAM_COLOR
	else:
		to_color = GREEN_TEAM_COLOR
		name_label.self_modulate = Color.RED
	var new_tween : Tween = create_tween()
	var _property_tweener : PropertyTweener = new_tween.tween_property(actor_sprite, "self_modulate", to_color, 0.25)

func die() -> void:
	moving = false
	var dir_roll : int = randi() % 2
	if dir_roll == 0:
		rotation_degrees = -90.0
	else:
		rotation_degrees = 90.0
	z_index = 0
	name_label.self_modulate = Color(0.5, 0.5, 0.5, 0.5)
	var new_tween : Tween = create_tween()
	var _property_tweener : PropertyTweener = new_tween.tween_property(self, "modulate:a", 0.5, 2.0)


func set_seated_offset(seated : bool) -> void:
	actor_sprite.position.x = 0.0
	if seated:
		match dir:
			Vector2i.DOWN, Vector2i.UP:
				pass
			Vector2i.LEFT:
				actor_sprite.position.x = 15.0
			Vector2i.RIGHT:
				actor_sprite.position.x = -15.0



func _on_crew_state_changed(new_state : CrewData.CrewState) -> void:
	# Toggle status icon / shader tint for OVERWATCH or HUNKERED_DOWN
	if new_state != CrewData.CrewState.ACTING:
		moving = false