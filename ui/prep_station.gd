extends MarginContainer
class_name PrepStation

#TODO select portrait then select grid cell

var selected_crew_ref : CrewData = null

func _ready() -> void:
	var err : Error = Error.OK
	err = SignalBus.select_crew.connect(_on_select_crew) as Error
	if not err == Error.OK and OS.is_debug_build():
		printerr("PrepStation failed to connect select crew from SignalBus.")

func _on_select_crew(crew_data : CrewData) -> void:
	if crew_data == null and selected_crew_ref == null:
		return
	if selected_crew_ref == crew_data:
		clear_selection()
		return
	selected_crew_ref = crew_data


func on_diagram_cell_clicked(target_cell: CellData) -> void:
	if not _is_walkable_ship_cell(target_cell):
		return
	# 1. No portrait selected yet -> clicking an occupied cell selects that crew member
	if selected_crew_ref == null:
		if target_cell.crew_member != null:
			SignalBus.select_crew.emit(target_cell.crew_member)
		return

	# 2. Clicking the selected crew member's own cell cancels selection
	if target_cell == selected_crew_ref.current_cell:
		clear_selection()
		return

	# 3. Move to empty cell or swap with existing occupant
	_move_or_swap(selected_crew_ref, target_cell)
	clear_selection()
	#crew_positions_updated.emit()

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

func _is_walkable_ship_cell(cell: CellData) -> bool:
	if cell == null:
		return false
	return cell.cell_type not in [CellData.CellType.WALL, CellData.CellType.EMPTY]
