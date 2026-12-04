@tool
extends PanelContainer
## Carte d'un thème : miniature + nom. Clic = appliquer, ⋮ ou clic droit = options.

signal activated
signal action_chosen(action: int)

enum Action { DUPLICATE, EDIT, EXPORT, DELETE }

const Style := preload("res://addons/editor_themes/ui/style.gd")
const ThemePreview := preload("res://addons/editor_themes/ui/theme_preview.gd")

var data: Dictionary = {}
var is_active := false

var _hovered := false
var _styling := false  # évite la boucle : modifier son style déclenche THEME_CHANGED
var _name_label: Label
var _check: Label
var _menu_button: Button
var _menu: PopupMenu


## À appeler avant d'ajouter la carte à l'arbre.
func setup(theme_data: Dictionary, active: bool) -> void:
	data = theme_data
	is_active = active


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tooltip_text = "Cliquer pour appliquer « %s »" % data.get("name", "")

	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 6)
	add_child(box)

	var preview := ThemePreview.new()
	preview.theme_data = data
	box.add_child(preview)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)
	_name_label = Label.new()
	_name_label.text = str(data.get("name", ""))
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_label.clip_text = true
	_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_name_label)
	_check = Label.new()
	_check.text = "✓"
	_check.visible = is_active
	_check.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_check)
	_menu_button = Button.new()
	_menu_button.flat = true
	_menu_button.tooltip_text = "Options"
	_menu_button.focus_mode = Control.FOCUS_NONE
	_menu_button.pressed.connect(_open_menu)
	row.add_child(_menu_button)

	_menu = PopupMenu.new()
	_menu.add_item("Dupliquer", Action.DUPLICATE)
	if not data.get("builtin", false):
		_menu.add_item("Modifier", Action.EDIT)
	_menu.add_item("Exporter…", Action.EXPORT)
	if not data.get("builtin", false):
		_menu.add_separator()
		_menu.add_item("Supprimer", Action.DELETE)
	_menu.id_pressed.connect(func(id: int) -> void: action_chosen.emit(id))
	add_child(_menu)

	mouse_entered.connect(_set_hovered.bind(true))
	mouse_exited.connect(_set_hovered.bind(false))
	_apply_style()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and is_node_ready() and not _styling:
		_apply_style()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			activated.emit()
			accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_open_menu()
			accept_event()


func _open_menu() -> void:
	_menu.reset_size()
	_menu.position = Vector2i(get_screen_position() + get_local_mouse_position())
	_menu.popup()


func _set_hovered(value: bool) -> void:
	_hovered = value
	_apply_style()


func _apply_style() -> void:
	_styling = true
	var accent := Style.accent()
	var border := Color.TRANSPARENT
	if is_active:
		border = accent
	elif _hovered:
		border = Color(accent, 0.45)
	add_theme_stylebox_override("panel",
		Style.flat(Style.surface(2.0 if _hovered else 1.0), 10, border, 2, 6, 6))
	_name_label.add_theme_color_override("font_color", Style.font_color())
	var font := Style.bold_font()
	if font:
		_name_label.add_theme_font_override("font", font)
	_check.add_theme_color_override("font_color", accent)
	var menu_icon := Style.icon("GuiTabMenuHl")
	_menu_button.icon = menu_icon
	_menu_button.text = "" if menu_icon else "⋮"
	_styling = false
