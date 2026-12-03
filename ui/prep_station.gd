extends MarginContainer
class_name PrepStation



@onready var grid_container: GridContainer = $VBoxContainer/ShipPanel/GridContainer

var coord_button_map : Dictionary[Vector2i, Button] = {}
var ship_data_ref : ShipData = null
var selected_crew_ref : CrewData = null:
	set(value):
		#if OS.is_debug_build():
		#	print("PrepStation selected crew from ", selected_crew_ref, " to ", value)
		selected_crew_ref = value

func _ready() -> void:
	var err : Error = Error.OK
	err = SignalBus.select_crew.connect(_on_select_crew) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("PrepStation failed to connect select crew from SignalBus.")
	err = SignalBus.prep_crew_position_changed.connect(_on_prep_crew_position_changed) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("PrepStation failed to connect request crew position changed from signal bus.")

	var buttons : Array[Node] = grid_container.get_children()
	for i : int in range(buttons.size()):
		var _button : Variant = buttons[i]
		if not is_instance_valid(_button) or not _button is Button:
			if OS.is_debug_build():
				printerr("Grid container child: ", i, " not button in prep station.  ", (_button) , " " , _button.name) 

			continue
		var button : Button = _button
		var coord : Vector2i = Vector2i(i % ShipData.GRID_WIDTH, floori(float(i) / float(ShipData.GRID_WIDTH)))
		coord_button_map[coord] = button
		err = button.pressed.connect(_on_cell_pressed.bind(coord)) as Error
		if not err == Error.OK and OS.is_debug_build():
			printerr("PrepStation failed to connect button pressed to _on_cell_pressed.")

func initialize(context : Dictionary) -> void:
	ship_data_ref = context.get("own_ship", null)
	if ship_data_ref == null:
		if OS.is_debug_build():
			printerr("Ship data not set in prep station before init.")
		return
	_refresh_board()

func _refresh_board() -> void:
	if ship_data_ref == null:
		if OS.is_debug_build():
			printerr("Ship data not set in prep station before refresh board called.")
		return

	for cell : CellData in ship_data_ref.cells:
		if not is_instance_valid(cell):
			if OS.is_debug_build():
				printerr("Attempted to parse invalid cell data.")
			continue
		var button : Button = coord_button_map.get(cell.coords, null)
		if not is_instance_valid(button):
			if OS.is_debug_build():
				printerr("Button for cell: ", cell.coords, " not button in prep station.")
			continue
		
		# Clear existing portrait children before redrawing
		for child : Node in button.get_children():
			child.queue_free()

		button.icon = null
		if not cell.has_restraint():
			button.disabled = true
			continue

		match cell.cell_type:
			CellData.CellType.AUX_SEAT:
				button.icon = UIManager.BUCKLED_ICON
			CellData.CellType.GENERATOR_STATION:
				button.icon = UIManager.GENERATOR_ICON
			CellData.CellType.SENSORS_STATION:
				button.icon = UIManager.SENSOR_ICON
			CellData.CellType.HELM_STATION:
				button.icon = UIManager.PILOT_ICON
			CellData.CellType.WEAPONS_STATION:
				button.icon = UIManager.CROSSHAIR_ICON
			
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
		button.expand_icon = true
		button.disabled = false
		if cell.crew_member != null:
			_add_portrait(button, cell.crew_member)

	_update_cell_highlights()

func _on_select_crew(crew_data : CrewData) -> void:
	if crew_data == null and selected_crew_ref == null:
		return
	if selected_crew_ref == crew_data:
		#clear_selection()
		return
	selected_crew_ref = crew_data

func _on_cell_pressed(coord : Vector2i) -> void:
	if not is_instance_valid(ship_data_ref):
		if OS.is_debug_build():
			printerr("Ship data not set in prep station before update cell pressed called.")
		return
	var target_cell : CellData = ship_data_ref.get_cell(coord) 
	if not is_instance_valid(target_cell) or not target_cell.has_restraint():
		if OS.is_debug_build():
			printerr("Invalid coord pressed: ", coord)
		return
	if selected_crew_ref == null:
		if target_cell.crew_member != null:
			SignalBus.select_crew.emit(target_cell.crew_member)
			if OS.is_debug_build():
				print("Selecting crew: ", target_cell.crew_member.crew_name, " from prep station grid.")
		else:
			if OS.is_debug_build():
				print("Empty cell selected")
		return
	if target_cell == selected_crew_ref.current_cell:
		if OS.is_debug_build():
			print("Same cell selected: ", selected_crew_ref.crew_name, " on ", target_cell.coords)
		clear_selection()
		return

	var crew_to_place : CrewData = selected_crew_ref
	clear_selection()
	SignalBus.prep_crew_reposition.emit(crew_to_place, target_cell.coords)

	#if target_cell.get_child_count() > 0 and is_instance_valid(selected_crew_ref.current_cell):
	#	var occupant_id : String = cell.get_children()[0].get_meta("id")
	#	var swap_state : CrewData.CrewState = selected_crew_ref.current_state
	#	var swap_coord : Vector2i = selected_crew_ref.current_cell.coords

func _add_portrait(button: Button, crew_data: CrewData) -> void:
	var portrait_texture : Texture2D = GameData.get_portrait_texture(crew_data.portrait_index)
	var portrait_rect : TextureRect = TextureRect.new()
	portrait_rect.texture = portrait_texture
	button.add_child(portrait_rect)
	portrait_rect.expand_mode = TextureRect.ExpandMode.EXPAND_IGNORE_SIZE
	portrait_rect.stretch_mode = TextureRect.StretchMode.STRETCH_KEEP_ASPECT_CENTERED
	portrait_rect.size = Vector2(24.0, 24.0)
	portrait_rect.show_behind_parent = true
	portrait_rect.set_meta("id", crew_data.id)
	portrait_rect.mouse_filter = Control.MouseFilter.MOUSE_FILTER_IGNORE
	#clear_selection()

func _on_prep_crew_position_changed() -> void:
	clear_selection()
	


func clear_selection() -> void:
	selected_crew_ref = null
	SignalBus.select_crew.emit(null)
	_refresh_board()
	


func _update_cell_highlights() -> void:
	if not is_instance_valid(ship_data_ref):
		if OS.is_debug_build():
			printerr("Ship data not set in prep station before update highlight called.")
		return
	#if OS.is_debug_build():
	#	print("Updating cell highlights")
	var unmanned_system : bool = false
	for cell : CellData in ship_data_ref.cells:
		var button : Button = coord_button_map.get(cell.coords, null)
		if not is_instance_valid(button) or not cell.is_walkable():
			
			continue
		if selected_crew_ref != null and cell.crew_member == selected_crew_ref:
			button.modulate = Color(0.45, 0.95, 1.0)
			#if OS.is_debug_build():
			#	print("Selected cell is highlighted")
		elif selected_crew_ref != null:
			button.modulate = Color(0.85, 1.0, 0.85) if cell.has_restraint() else Color(0.8, 0.8, 0.8)
			#if OS.is_debug_build():
			#	print("Cell is highlighted")
		elif cell.crew_member == null and cell.is_system():
			button.modulate = Color.RED
			unmanned_system = true
			#if OS.is_debug_build():
			#	print("System cell is empty, highlight RED")
		else:
			button.modulate = Color.WHITE
			#if OS.is_debug_build():
			#	print("Cell is WHITE")
	if unmanned_system:
		SignalBus.toggle_proceed_button_disable.emit(true)
	else:
		SignalBus.toggle_proceed_button_disable.emit(false)
