extends RichTextLabel
class_name CombatLog

var roll_button : CheckButton = null
var _show_rolls : bool = false


func _ready() -> void:
	roll_button = get_node_or_null("RollButton")
	if is_instance_valid(roll_button):
		roll_button.toggled.connect(_on_roll_button_toggled)
	elif OS.is_debug_build():
		printerr("CombatLog: RollButton child not found.")
	var _err : Error = OK
	_err = SignalBus.log_entry_appended.connect(_on_log_entry_appended) as Error
	_err = SignalBus.show_rolls_changed.connect(_on_show_rolls_changed) as Error


func initialize(context : Dictionary) -> void:
	_show_rolls = bool(context.get("show_rolls", _show_rolls))
	if is_instance_valid(roll_button):
		roll_button.set_pressed_no_signal(_show_rolls)
	_rebuild(context.get("log_entries", []))


func _on_roll_button_toggled(toggled_on : bool) -> void:
	SignalBus.request_show_rolls.emit(toggled_on)


func _on_show_rolls_changed(show : bool, entries : Array[Dictionary]) -> void:
	_show_rolls = show
	if is_instance_valid(roll_button):
		roll_button.set_pressed_no_signal(show)
	_rebuild(entries)


func _on_log_entry_appended(entry : String, is_roll : bool) -> void:
	if is_roll and not _show_rolls:
		return
	_append_formatted(entry, is_roll)


func _rebuild(entries : Array) -> void:
	clear()
	for item : Variant in entries:
		if item is Dictionary:
			var is_roll : bool = bool(item.get("is_roll", false))
			if is_roll and not _show_rolls:
				continue
			_append_formatted(str(item.get("text", "")), is_roll)


func _append_formatted(entry : String, is_roll : bool) -> void:
	if is_roll:
		append_text("[color=a7ffffa0][i]  -> %s[/i][/color]\n" % entry) ##88b4dc
	else:
		append_text(entry + "\n")