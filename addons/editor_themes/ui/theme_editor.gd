@tool
extends VBoxContainer
## Formulaire de création / modification d'un thème personnel,
## avec miniature en direct et aperçu dans l'éditeur.

## Émis à la fermeture : le thème enregistré, ou {} si l'édition est annulée.
signal finished(saved_theme: Dictionary)

const ThemeManager := preload("res://addons/editor_themes/theme_manager.gd")
const PreviewEnvironment := preload("res://addons/editor_themes/preview_environment.gd")
const ThemeLibrary := preload("res://addons/editor_themes/theme_library.gd")
const ThemePreview := preload("res://addons/editor_themes/ui/theme_preview.gd")
const Style := preload("res://addons/editor_themes/ui/style.gd")

const SECTION_TITLES := {
	"interface": "Interface",
	"code": "Éditeur de code",
	"preview_environment": "Vue 3D : ciel et sol",
	"viewport_3d": "Vue 3D : grille",
	"viewport_2d": "Vue 2D",
}
## [clé, libellé, type, (min, max, pas pour les nombres)]
const FIELDS := {
	"interface": [
		["base_color", "Couleur de base", "color"],
		["accent_color", "Couleur d'accent", "color"],
		["contrast", "Contraste", "float", -1.0, 1.0, 0.01],
		["corner_radius", "Arrondi des coins", "int", 0, 6, 1],
		["icon_saturation", "Saturation des icônes", "float", 0.0, 3.0, 0.05],
	],
	"code": [
		["background_color", "Fond", "color"],
		["text_color", "Texte", "color"],
		["current_line_color", "Ligne courante", "color"],
		["selection_color", "Sélection", "color"],
		["caret_color", "Curseur", "color"],
		["line_number_color", "Numéros de ligne", "color"],
		["keyword_color", "Mots-clés", "color"],
		["control_flow_keyword_color", "Mots-clés de contrôle", "color"],
		["base_type_color", "Types de base", "color"],
		["engine_type_color", "Types du moteur", "color"],
		["user_type_color", "Types personnels", "color"],
		["function_color", "Fonctions", "color"],
		["member_variable_color", "Variables membres", "color"],
		["string_color", "Chaînes", "color"],
		["number_color", "Nombres", "color"],
		["symbol_color", "Symboles", "color"],
		["comment_color", "Commentaires", "color"],
		["doc_comment_color", "Commentaires de doc", "color"],
	],
	# Couleurs opaques : Godot ignore la transparence du ciel et du sol.
	"preview_environment": [
		["sky_color", "Ciel", "opaque"],
		["ground_color", "Sol", "opaque"],
	],
	"viewport_3d": [
		["primary_grid_color", "Grille principale", "color"],
		["secondary_grid_color", "Grille secondaire", "color"],
	],
	"viewport_2d": [
		["grid_color", "Grille", "color"],
		["guides_color", "Guides", "color"],
		["viewport_border_color", "Bordure du viewport", "color"],
	],
}
const PREVIEW_DELAY := 0.25

var _theme: Dictionary = {}
var _original_file := ""
var _before_edit: Dictionary = {}
var _previewed := false
var _built := false

var _preview: ThemePreview
var _name_edit: LineEdit
var _error_label: Label
var _preview_check: CheckBox
var _preview_timer: Timer
var _save_button: Button
var _back_button: Button
var _title: Label
var _name_caption: Label
var _cards: Array[PanelContainer] = []
var _section_headers: Array[Button] = []
var _dim_labels: Array[Label] = []


## Ne garde que les réglages modifiables dans ce formulaire (pour un nouveau thème).
static func filter_to_schema(data: Dictionary) -> Dictionary:
	var result := {"name": data.get("name", "")}
	for section: String in FIELDS:
		var source: Dictionary = data.get(section, {})
		var values := {}
		for field: Array in FIELDS[section]:
			if source.has(field[0]):
				values[field[0]] = source[field[0]]
		result[section] = values
	return result


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	_preview_timer = Timer.new()
	_preview_timer.one_shot = true
	_preview_timer.wait_time = PREVIEW_DELAY
	_preview_timer.timeout.connect(_apply_preview)
	add_child(_preview_timer)


func _notification(what: int) -> void:
	# L'aperçu change le thème de l'éditeur : on met juste à jour les styles,
	# sans reconstruire le formulaire (un sélecteur de couleur peut être ouvert).
	if what == NOTIFICATION_THEME_CHANGED and _built:
		_apply_styles()


func edit(data: Dictionary) -> void:
	_theme = data.duplicate(true)
	_original_file = "" if data.get("builtin", false) else str(data.get("file", ""))
	_theme.erase("builtin")
	_theme.erase("file")
	for section: String in FIELDS:
		if not (_theme.get(section) is Dictionary):
			_theme[section] = {}
	_before_edit = ThemeManager.snapshot()
	_previewed = false
	_build()


func _build() -> void:
	_built = false
	_cards.clear()
	_section_headers.clear()
	_dim_labels.clear()
	for child in get_children():
		if child != _preview_timer:
			remove_child(child)
			child.queue_free()

	# En-tête : retour + titre
	var header := HBoxContainer.new()
	add_child(header)
	_back_button = Button.new()
	_back_button.flat = true
	_back_button.text = "Retour"
	_back_button.tooltip_text = "Annuler et revenir à la liste"
	_back_button.pressed.connect(_on_cancel)
	header.add_child(_back_button)
	_title = Label.new()
	_title.text = "Modifier le thème" if not _original_file.is_empty() else "Nouveau thème"
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_title.add_theme_font_size_override("font_size", 16)
	header.add_child(_title)

	# Grande miniature
	var preview_card := _make_card()
	add_child(preview_card)
	_preview = ThemePreview.new()
	_preview.custom_minimum_size.y = 130
	_preview.corner_radius = 8
	preview_card.add_child(_preview)

	# Nom
	var name_box := VBoxContainer.new()
	name_box.add_theme_constant_override("separation", 4)
	add_child(name_box)
	_name_caption = Label.new()
	_name_caption.text = "Nom"
	name_box.add_child(_name_caption)
	_name_edit = LineEdit.new()
	_name_edit.text = str(_theme.get("name", ""))
	_name_edit.placeholder_text = "Mon thème"
	_name_edit.text_changed.connect(func(_text: String) -> void: _error_label.visible = false)
	name_box.add_child(_name_edit)

	for section: String in FIELDS:
		_build_section(section)

	# Pied : aperçu, erreur, boutons
	_preview_check = CheckBox.new()
	_preview_check.text = "Aperçu en direct dans l'éditeur"
	_preview_check.button_pressed = true
	_preview_check.toggled.connect(_on_preview_toggled)
	add_child(_preview_check)

	_error_label = Label.new()
	_error_label.add_theme_color_override("font_color", Color(1, 0.45, 0.45))
	_error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error_label.visible = false
	add_child(_error_label)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 8)
	add_child(buttons)
	var cancel := Button.new()
	cancel.text = "Annuler"
	cancel.flat = true
	cancel.pressed.connect(_on_cancel)
	buttons.add_child(cancel)
	_save_button = Button.new()
	_save_button.text = "Enregistrer"
	_save_button.pressed.connect(_on_save)
	buttons.add_child(_save_button)

	_preview.theme_data = _theme
	_built = true
	_apply_styles()


func _make_card() -> PanelContainer:
	var card := PanelContainer.new()
	_cards.append(card)
	return card


func _build_section(section: String) -> void:
	var card := _make_card()
	add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	card.add_child(box)

	var header := Button.new()
	header.flat = true
	header.toggle_mode = true
	header.button_pressed = true
	header.alignment = HORIZONTAL_ALIGNMENT_LEFT
	header.text = SECTION_TITLES[section]
	header.focus_mode = Control.FOCUS_NONE
	box.add_child(header)
	_section_headers.append(header)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 6)
	box.add_child(grid)
	header.toggled.connect(func(open: bool) -> void:
		grid.visible = open
		_update_header_icon(header))

	var values: Dictionary = _theme[section]
	for field: Array in FIELDS[section]:
		var key: String = field[0]
		var label := Label.new()
		label.text = field[1]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		grid.add_child(label)
		var current = values.get(key, _current_setting(section, key))
		if field[2] in ["color", "opaque"]:
			grid.add_child(_make_color_picker(current, section, key, field[2] == "color"))
		else:
			grid.add_child(_make_slider(field, float(current), section, key))
		# Le thème contient toujours toutes les valeurs affichées.
		values[key] = current if current is String else ThemeManager.serialize(current)


func _make_color_picker(current: Variant, section: String, key: String, with_alpha: bool) -> ColorPickerButton:
	var picker := ColorPickerButton.new()
	picker.custom_minimum_size = Vector2(64, 24)
	picker.edit_alpha = with_alpha
	picker.color = current if current is Color else Color.from_string(str(current), Color.MAGENTA)
	picker.color_changed.connect(func(color: Color) -> void: _set_value(section, key, color))
	return picker


func _make_slider(field: Array, current: float, section: String, key: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size.x = 120
	var slider := HSlider.new()
	slider.min_value = field[3]
	slider.max_value = field[4]
	slider.step = field[5]
	slider.value = current
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var value_label := Label.new()
	value_label.custom_minimum_size.x = 34
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_dim_labels.append(value_label)
	row.add_child(value_label)
	var is_int: bool = field[2] == "int"
	var display := func(value: float) -> void:
		value_label.text = str(int(value)) if is_int else "%.2f" % value
	display.call(current)
	slider.value_changed.connect(func(value: float) -> void:
		display.call(value)
		_set_value(section, key, int(value) if is_int else value))
	return row


func _apply_styles() -> void:
	for card in _cards:
		card.add_theme_stylebox_override("panel", Style.flat(Style.surface(1.0), 10, Color.TRANSPARENT, 0, 10, 8))
	for header in _section_headers:
		var font := Style.bold_font()
		if font:
			header.add_theme_font_override("font", font)
		_update_header_icon(header)
	for label in _dim_labels:
		label.add_theme_color_override("font_color", Style.dim_font_color())
	Style.style_section_title(_name_caption)
	Style.style_primary_button(_save_button)
	_back_button.icon = Style.icon("Back")
	_save_button.icon = Style.icon("ImportCheck")
	var title_font := Style.bold_font()
	if title_font:
		_title.add_theme_font_override("font", title_font)


func _update_header_icon(header: Button) -> void:
	header.icon = Style.icon("GuiTreeArrowDown" if header.button_pressed else "GuiTreeArrowRight")


func _current_setting(section: String, key: String) -> Variant:
	if section == ThemeManager.PREVIEW_SECTION:
		return PreviewEnvironment.get_colors().get(key, PreviewEnvironment.DEFAULTS[key])
	var path: String = ThemeManager.SECTIONS[section] + key
	var settings := EditorInterface.get_editor_settings()
	return settings.get_setting(path) if settings.has_setting(path) else Color.MAGENTA


func _set_value(section: String, key: String, value: Variant) -> void:
	_theme[section][key] = ThemeManager.serialize(value)
	_preview.theme_data = _theme
	if _preview_check.button_pressed:
		_preview_timer.start()


func _on_preview_toggled(enabled: bool) -> void:
	if enabled:
		_apply_preview()
	elif _previewed:
		ThemeManager.restore_snapshot(_before_edit)
		_previewed = false


func _apply_preview() -> void:
	ThemeManager.apply(_theme_with_name(), false)
	_previewed = true


func _theme_with_name() -> Dictionary:
	var data := _theme.duplicate(true)
	data["name"] = _name_edit.text.strip_edges()
	return data


func _on_save() -> void:
	var data := _theme_with_name()
	if str(data.name).is_empty():
		_show_error("Donne un nom à ton thème.")
		return
	var file_name := ThemeLibrary.file_name_for(data.name)
	var target := ThemeLibrary.user_dir().path_join(file_name)
	if file_name != _original_file and FileAccess.file_exists(target):
		_show_error("Un de tes thèmes porte déjà ce nom.")
		return
	if ThemeLibrary.save_user(data).is_empty():
		_show_error("Impossible d'enregistrer le thème (voir la Sortie).")
		return
	if not _original_file.is_empty() and _original_file != file_name:
		ThemeLibrary.delete_user({"file": _original_file})
	_preview_timer.stop()
	if _previewed:
		# L'aperçu devient le thème actif.
		data["builtin"] = false
		data["file"] = file_name
		ThemeManager.apply(data)
	finished.emit(data)


func _on_cancel() -> void:
	_preview_timer.stop()
	if _previewed:
		ThemeManager.restore_snapshot(_before_edit)
		_previewed = false
	finished.emit({})


func _show_error(message: String) -> void:
	_error_label.text = message
	_error_label.visible = true
