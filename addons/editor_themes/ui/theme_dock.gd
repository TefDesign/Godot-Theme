@tool
extends VBoxContainer
## Dock « Thèmes » : thème actif, galerie de cartes, gestion des thèmes personnels.

const ThemeManager := preload("res://addons/editor_themes/theme_manager.gd")
const ThemeLibrary := preload("res://addons/editor_themes/theme_library.gd")
const ThemeEditor := preload("res://addons/editor_themes/ui/theme_editor.gd")
const ThemeCard := preload("res://addons/editor_themes/ui/theme_card.gd")
const NewThemeCard := preload("res://addons/editor_themes/ui/new_theme_card.gd")
const ThemePreview := preload("res://addons/editor_themes/ui/theme_preview.gd")
const Style := preload("res://addons/editor_themes/ui/style.gd")

const CARD_MIN_WIDTH := 150.0

var _content: VBoxContainer
var _browser: VBoxContainer
var _editor: ThemeEditor

var _active_panel: PanelContainer
var _active_preview: ThemePreview
var _active_name: Label
var _active_kind: Label
var _active_caption: Label
var _restore_button: Button

var _builtin_title: Label
var _user_title: Label
var _builtin_grid: GridContainer
var _user_grid: GridContainer
var _new_button: Button
var _import_button: Button

var _confirm_delete: ConfirmationDialog
var _file_dialog: EditorFileDialog
var _file_dialog_mode := ""
var _target: Dictionary = {}  # thème visé par le menu d'une carte
var _refresh_queued := false


func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	scroll.add_child(margin)

	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 10)
	_content.resized.connect(_update_columns)
	margin.add_child(_content)

	_browser = VBoxContainer.new()
	_browser.add_theme_constant_override("separation", 10)
	_content.add_child(_browser)
	_build_browser()

	_editor = ThemeEditor.new()
	_editor.visible = false
	_editor.finished.connect(_on_editor_finished)
	_content.add_child(_editor)

	_build_dialogs()
	refresh()


func _notification(what: int) -> void:
	# Le thème de l'éditeur vient de changer : on redessine le dock à ses couleurs.
	if what == NOTIFICATION_THEME_CHANGED and is_node_ready():
		_queue_refresh()


func _build_browser() -> void:
	# Carte « thème actif »
	_active_panel = PanelContainer.new()
	_browser.add_child(_active_panel)
	var active_row := HBoxContainer.new()
	active_row.add_theme_constant_override("separation", 10)
	_active_panel.add_child(active_row)
	_active_preview = ThemePreview.new()
	_active_preview.custom_minimum_size = Vector2(84, 52)
	active_row.add_child(_active_preview)
	var active_text := VBoxContainer.new()
	active_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	active_text.alignment = BoxContainer.ALIGNMENT_CENTER
	active_text.add_theme_constant_override("separation", 0)
	active_row.add_child(active_text)
	_active_caption = Label.new()
	_active_caption.text = "Thème actif"
	active_text.add_child(_active_caption)
	_active_name = Label.new()
	_active_name.clip_text = true
	_active_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_active_name.add_theme_font_size_override("font_size", 16)
	active_text.add_child(_active_name)
	_active_kind = Label.new()
	active_text.add_child(_active_kind)
	_restore_button = Button.new()
	_restore_button.text = "Origine"
	_restore_button.tooltip_text = "Restaurer les réglages d'origine de l'éditeur"
	_restore_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_restore_button.pressed.connect(_on_restore)
	active_row.add_child(_restore_button)

	# Thèmes intégrés
	_builtin_title = Label.new()
	_builtin_title.text = "Intégrés"
	_browser.add_child(_builtin_title)
	_builtin_grid = _make_grid()
	_browser.add_child(_builtin_grid)

	# Mes thèmes
	var user_header := HBoxContainer.new()
	_browser.add_child(user_header)
	_user_title = Label.new()
	_user_title.text = "Mes thèmes"
	_user_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	user_header.add_child(_user_title)
	_new_button = _icon_button("Nouveau thème", _on_new)
	user_header.add_child(_new_button)
	_import_button = _icon_button("Importer un thème (.json)", _on_import)
	user_header.add_child(_import_button)
	_user_grid = _make_grid()
	_browser.add_child(_user_grid)


func _make_grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	return grid


func _icon_button(tooltip: String, callback: Callable) -> Button:
	var button := Button.new()
	button.flat = true
	button.tooltip_text = tooltip
	button.pressed.connect(callback)
	return button


func _build_dialogs() -> void:
	_confirm_delete = ConfirmationDialog.new()
	_confirm_delete.title = "Supprimer le thème"
	_confirm_delete.ok_button_text = "Supprimer"
	_confirm_delete.confirmed.connect(_on_delete_confirmed)
	add_child(_confirm_delete)

	_file_dialog = EditorFileDialog.new()
	_file_dialog.access = EditorFileDialog.ACCESS_FILESYSTEM
	_file_dialog.add_filter("*.json", "Thème JSON")
	_file_dialog.file_selected.connect(_on_file_selected)
	add_child(_file_dialog)


func _queue_refresh() -> void:
	if not _refresh_queued:
		_refresh_queued = true
		refresh.call_deferred()


## Reconstruit la galerie et le bandeau « thème actif ».
func refresh() -> void:
	_refresh_queued = false
	_apply_styles()

	var state := ThemeManager.active_state()
	_active_preview.theme_data = ThemeManager.capture_current()
	if state.is_empty():
		_active_name.text = "Réglages d'origine"
		_active_kind.text = "Thème de l'éditeur Godot"
	else:
		_active_name.text = str(state.get("active", ""))
		_active_kind.text = "Thème intégré" if state.get("builtin", false) else "Thème personnel"
	_restore_button.visible = ThemeManager.has_backup()

	_fill_grid(_builtin_grid, ThemeLibrary.list_builtin(), false)
	_fill_grid(_user_grid, ThemeLibrary.list_user(), true)
	_update_columns()


func _apply_styles() -> void:
	_active_panel.add_theme_stylebox_override("panel",
		Style.flat(Style.surface(1.0), 10, Color(Style.accent(), 0.35), 1, 10, 8))
	Style.style_section_title(_active_caption)
	Style.style_section_title(_builtin_title)
	Style.style_section_title(_user_title)
	_active_kind.add_theme_color_override("font_color", Style.dim_font_color())
	var font := Style.bold_font()
	if font:
		_active_name.add_theme_font_override("font", font)
	_restore_button.icon = Style.icon("Reload")
	_new_button.icon = Style.icon("Add")
	_import_button.icon = Style.icon("Load")


func _fill_grid(grid: GridContainer, themes: Array[Dictionary], with_new_card: bool) -> void:
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	for item in themes:
		var card := ThemeCard.new()
		card.setup(item, ThemeManager.is_active(item))
		card.activated.connect(_on_card_activated.bind(item))
		card.action_chosen.connect(_on_card_action.bind(item))
		grid.add_child(card)
	if with_new_card:
		var new_card := NewThemeCard.new()
		new_card.activated.connect(_on_new)
		grid.add_child(new_card)


func _update_columns() -> void:
	var columns := clampi(int(_content.size.x / CARD_MIN_WIDTH), 1, 4)
	_builtin_grid.columns = columns
	_user_grid.columns = columns


# --- Actions -----------------------------------------------------------------

func _on_card_activated(item: Dictionary) -> void:
	ThemeManager.apply(item)
	_toast("Thème « %s » appliqué." % item.name)
	_queue_refresh()


func _on_card_action(action: int, item: Dictionary) -> void:
	_target = item
	match action:
		ThemeCard.Action.DUPLICATE:
			var copy := item.duplicate(true)
			copy.erase("builtin")
			copy.erase("file")
			copy["name"] = _unique_name(str(item.name) + " (copie)")
			_open_editor(copy)
		ThemeCard.Action.EDIT:
			_open_editor(item)
		ThemeCard.Action.EXPORT:
			_file_dialog_mode = "export"
			_file_dialog.file_mode = EditorFileDialog.FILE_MODE_SAVE_FILE
			_file_dialog.title = "Exporter le thème"
			_file_dialog.current_file = ThemeLibrary.file_name_for(item.name)
			_file_dialog.popup_file_dialog()
		ThemeCard.Action.DELETE:
			_confirm_delete.dialog_text = "Supprimer définitivement le thème « %s » ?" % item.name
			_confirm_delete.popup_centered()


func _on_restore() -> void:
	if ThemeManager.restore_original():
		_toast("Réglages d'origine restaurés.")
	_queue_refresh()


func _on_new() -> void:
	var data := ThemeEditor.filter_to_schema(ThemeManager.capture_current(_unique_name("Mon thème")))
	_open_editor(data)


func _on_delete_confirmed() -> void:
	ThemeLibrary.delete_user(_target)
	_queue_refresh()


func _on_import() -> void:
	_file_dialog_mode = "import"
	_file_dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.title = "Importer un thème"
	_file_dialog.popup_file_dialog()


func _on_file_selected(path: String) -> void:
	if _file_dialog_mode == "export":
		var err := ThemeLibrary.export_file(_target, path)
		if err == OK:
			_toast("Thème exporté : " + path)
		else:
			_toast("Export impossible (%s)." % error_string(err), EditorToaster.SEVERITY_ERROR)
		return
	var imported := ThemeLibrary.import_file(path)
	if imported.is_empty():
		_toast("Ce fichier n'est pas un thème valide.", EditorToaster.SEVERITY_ERROR)
		return
	imported["name"] = _unique_name(str(imported.name))
	ThemeLibrary.save_user(imported)
	_toast("Thème « %s » importé." % imported.name)
	_queue_refresh()


func _open_editor(data: Dictionary) -> void:
	_browser.visible = false
	_editor.visible = true
	_editor.edit(data)


func _on_editor_finished(saved_theme: Dictionary) -> void:
	_editor.visible = false
	_browser.visible = true
	if not saved_theme.is_empty():
		_toast("Thème « %s » enregistré." % saved_theme.name)
	_queue_refresh()


## Ajoute un numéro si un thème personnel porte déjà ce nom.
func _unique_name(base_name: String) -> String:
	var candidate := base_name
	var n := 2
	while FileAccess.file_exists(ThemeLibrary.user_dir().path_join(ThemeLibrary.file_name_for(candidate))):
		candidate = "%s %d" % [base_name, n]
		n += 1
	return candidate


func _toast(message: String, severity: int = EditorToaster.SEVERITY_INFO) -> void:
	EditorInterface.get_editor_toaster().push_toast(message, severity)
