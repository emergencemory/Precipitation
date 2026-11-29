extends MarginContainer
class_name PrepStation



@onready var grid_container: GridContainer = $VBoxContainer/ShipPanel/GridContainer

var selected_crew_ref : CrewData = null:
	set(value):
		if OS.is_debug_build():
			print("PrepStation selected crew from ", selected_crew_ref, " to ", value)
		selected_crew_ref = value

func _ready() -> void:
	var err : Error = Error.OK
	err = SignalBus.select_crew.connect(_on_select_crew) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("PrepStation failed to connect select crew from SignalBus.")
	var layout_array : Array[String] = []
	var x : int = 0
	var y : int = 0
	var index : int = 0
	for cell : Button in grid_container.get_children():
		var entry_string : String = "."
		if cell.icon == null:
			cell.disabled = true

		else:
			var state : CrewData.CrewState = CrewData.CrewState.RESTRAINED
			match cell.icon:
				UIManager.BUCKLED_ICON:
					entry_string = "A"
					
				UIManager.GENERATOR_ICON:
					entry_string = "G"
					state = CrewData.CrewState.GENERATOR
				UIManager.SENSOR_ICON:
					entry_string = "S"
					state = CrewData.CrewState.SENSORS
				UIManager.CROSSHAIR_ICON:
					entry_string = "W"
					state = CrewData.CrewState.SHIP_WEAPONS
				UIManager.PILOT_ICON:
					entry_string = "H"
					state = CrewData.CrewState.HELM
			cell.pressed.connect(_on_cell_pressed.bind(cell, Vector2i(x, y), state))
		layout_array.append(str(index) + entry_string)
		x += 1
		index += 1
		if x >= 23:
			x = 0
			y += 1
	print("Station layout (. = Empty, G = Generoator, W = ShipWeapons, S = Sensors, A = Aux Seat, H = Helm): " + str(layout_array))


func _on_select_crew(crew_data : CrewData) -> void:
	if crew_data == null and selected_crew_ref == null:
		return
	if selected_crew_ref == crew_data:
		clear_selection()
		return
	selected_crew_ref = crew_data

func _on_cell_pressed(cell: Button, pos: Vector2i, state: CrewData.CrewState) -> void:
	if selected_crew_ref == null:
		if OS.is_debug_build():
			print("Selected cell at: ", pos, " state: ", CrewData._state_string(state) + " with no crew selected.")
		return
	if cell.get_child_count() > 0 and is_instance_valid(selected_crew_ref.current_cell):
		var occupant_id : String = cell.get_children()[0].get_meta("id")
		var swap_state : CrewData.CrewState = selected_crew_ref.current_state
		var swap_coord : Vector2i = selected_crew_ref.current_cell.coords

	var portrait_texture : Texture2D = GameData.get_portrait_texture(selected_crew_ref.portrait_index)
	var portrait_rect : TextureRect = TextureRect.new()
	portrait_rect.texture = portrait_texture
	cell.add_child(portrait_rect)
	portrait_rect.expand_mode = TextureRect.ExpandMode.EXPAND_IGNORE_SIZE
	portrait_rect.stretch_mode = TextureRect.StretchMode.STRETCH_KEEP_ASPECT_CENTERED
	portrait_rect.size = Vector2(24.0, 24.0)
	portrait_rect.show_behind_parent = true
	portrait_rect.set_meta("id", selected_crew_ref.id)
	clear_selection()

#func on_diagram_cell_clicked(target_cell: CellData) -> void:
#	if not _is_walkable_ship_cell(target_cell):
#		return
#	# 1. No portrait selected yet -> clicking an occupied cell selects that crew member
#	if selected_crew_ref == null:
#		if target_cell.crew_member != null:
#			SignalBus.select_crew.emit(target_cell.crew_member)
#		return
#
#	# 2. Clicking the selected crew member's own cell cancels selection
#	if target_cell == selected_crew_ref.current_cell:
#		clear_selection()
#		return
#
#	# 3. Move to empty cell or swap with existing occupant
#	_move_or_swap(selected_crew_ref, target_cell)
#	clear_selection()
#	#crew_positions_updated.emit()

func clear_selection() -> void:
	selected_crew_ref = null
	SignalBus.select_crew.emit(null)

func _move_or_swap(crew: CrewData, target_cell: CellData) -> void:
	var origin_cell: CellData = crew.current_cell
	var displaced_crew: CrewData = target_cell.crew_member

	# Assign selected crew to target cell
	target_cell.crew_member = crew
	crew.current_cell = target_cell
	_sync_restraint_state(crew, target_cell)

	# Vacate origin cell or move displaced crew into it
	if origin_cell != null:
		origin_cell.crew_member = displaced_crew
	if displaced_crew != null:
		displaced_crew.current_cell = origin_cell
		if origin_cell != null:
			_sync_restraint_state(displaced_crew, origin_cell)

func _sync_restraint_state(crew: CrewData, cell: CellData) -> void:
	# Ensure crew placed on stations or restraint chairs start combat strapped in
	if cell.has_restraint():
		crew.current_state = CrewData.CrewState.RESTRAINED
	else:
		crew.current_state = CrewData.CrewState.IDLE
