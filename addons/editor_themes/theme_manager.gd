@tool
extends RefCounted
## Applique un thème aux paramètres de l'éditeur, sauvegarde et restaure l'origine.

const ThemeLibrary := preload("res://addons/editor_themes/theme_library.gd")

## Section du thème JSON -> préfixe des paramètres de l'éditeur.
const SECTIONS := {
	"interface": "interface/theme/",
	"code": "text_editor/theme/highlighting/",
}
const PRESET_SETTING := "interface/theme/color_preset"
const CODE_THEME_SETTING := "text_editor/theme/color_theme"
const BACKUP_FILE := "original_settings.json"
const STATE_FILE := "state.json"
## Réglages qui écraseraient les couleurs du thème s'ils restaient actifs.
const SYSTEM_OVERRIDES := [
	"interface/theme/follow_system_theme",
	"interface/theme/use_system_accent_color",
]


## remember = false pour un simple aperçu : le thème actif mémorisé ne change pas.
static func apply(theme: Dictionary, remember: bool = true) -> void:
	var settings := EditorInterface.get_editor_settings()
	if not has_backup():
		_save_backup()
	# En mode « Custom », Godot garde nos couleurs au lieu de celles d'un preset.
	_set_if_exists(settings, PRESET_SETTING, "Custom")
	_set_if_exists(settings, CODE_THEME_SETTING, "Custom")
	for path: String in SYSTEM_OVERRIDES:
		_set_if_exists(settings, path, false)
	for section: String in SECTIONS:
		var values: Dictionary = theme.get(section, {})
		for key: String in values:
			_set_if_exists(settings, SECTIONS[section] + key, values[key])
	if remember:
		ThemeLibrary.write_json(_state_path(), {
			"active": theme.get("name", ""),
			"builtin": theme.get("builtin", false),
			"file": theme.get("file", ""),
		})


## Dernier thème appliqué : {active, builtin, file}, ou {} si les réglages d'origine sont en place.
static func active_state() -> Dictionary:
	return ThemeLibrary.read_json(_state_path())


static func is_active(theme: Dictionary) -> bool:
	var state := active_state()
	return not state.is_empty() \
		and state.get("builtin", false) == theme.get("builtin", false) \
		and state.get("file", "") == theme.get("file", "")


## Remet les réglages d'avant le premier thème appliqué. Renvoie false s'il n'y a rien à restaurer.
static func restore_original() -> bool:
	var backup := ThemeLibrary.read_json(_backup_path())
	if backup.is_empty():
		return false
	restore_snapshot(backup)
	DirAccess.remove_absolute(_backup_path())
	DirAccess.remove_absolute(_state_path())
	return true


## Copie de tous les réglages gérés par le plugin (pour annuler un aperçu).
static func snapshot() -> Dictionary:
	var settings := EditorInterface.get_editor_settings()
	var snap := {}
	for prop in settings.get_property_list():
		var path: String = prop.name
		if _is_themed_setting(path):
			snap[path] = serialize(settings.get_setting(path))
	return snap


static func restore_snapshot(snap: Dictionary) -> void:
	var settings := EditorInterface.get_editor_settings()
	# Les presets en dernier : ils doivent retrouver leur valeur d'origine.
	for path: String in snap:
		if path != PRESET_SETTING and path != CODE_THEME_SETTING:
			_set_if_exists(settings, path, snap[path])
	for path: String in [PRESET_SETTING, CODE_THEME_SETTING]:
		if snap.has(path):
			_set_if_exists(settings, path, snap[path])


static func has_backup() -> bool:
	return FileAccess.file_exists(_backup_path())


## Thème construit à partir des réglages actuels (base pour « Nouveau thème »).
static func capture_current(theme_name: String = "Mon thème") -> Dictionary:
	var settings := EditorInterface.get_editor_settings()
	var theme := {"name": theme_name}
	for section: String in SECTIONS:
		var prefix: String = SECTIONS[section]
		var values := {}
		for prop in settings.get_property_list():
			var path: String = prop.name
			if path.begins_with(prefix) and path != PRESET_SETTING and not path in SYSTEM_OVERRIDES:
				values[path.trim_prefix(prefix)] = serialize(settings.get_setting(path))
		theme[section] = values
	return theme


static func _save_backup() -> void:
	ThemeLibrary.write_json(_backup_path(), snapshot())


static func _is_themed_setting(path: String) -> bool:
	if path == PRESET_SETTING or path == CODE_THEME_SETTING:
		return true
	for prefix: String in SECTIONS.values():
		if path.begins_with(prefix):
			return true
	return false


static func _set_if_exists(settings: EditorSettings, path: String, value: Variant) -> void:
	if not settings.has_setting(path):
		push_warning("Editor Themes : réglage inconnu ignoré « %s »." % path)
		return
	settings.set_setting(path, _convert(value, typeof(settings.get_setting(path))))


## Le JSON ne connaît que texte/nombres : on convertit selon le type attendu par Godot.
static func _convert(value: Variant, target_type: int) -> Variant:
	match target_type:
		TYPE_COLOR:
			return Color.from_string(value, Color.MAGENTA) if value is String else value
		TYPE_INT:
			return int(value)
		TYPE_FLOAT:
			return float(value)
		TYPE_BOOL:
			return bool(value)
	return value


static func serialize(value: Variant) -> Variant:
	if value is Color:
		return "#" + value.to_html(true)
	return value


static func _backup_path() -> String:
	return ThemeLibrary.data_dir().path_join(BACKUP_FILE)


static func _state_path() -> String:
	return ThemeLibrary.data_dir().path_join(STATE_FILE)
