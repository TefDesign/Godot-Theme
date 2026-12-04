@tool
extends RefCounted
## Applique un thème aux paramètres de l'éditeur, sauvegarde et restaure l'origine.
##
## Un thème est une surcouche des réglages d'origine : ce qu'il ne définit pas
## reprend la valeur d'origine (pas celle du thème précédent).

const ThemeLibrary := preload("res://addons/editor_themes/theme_library.gd")
const PreviewEnvironment := preload("res://addons/editor_themes/preview_environment.gd")

## Section du thème JSON -> préfixe des paramètres de l'éditeur.
const SECTIONS := {
	"interface": "interface/theme/",
	"code": "text_editor/theme/highlighting/",
	"viewport_3d": "editors/3d/",
	"viewport_2d": "editors/2d/",
}
## Sections dont seules certaines clés sont des couleurs de thème
## (les autres réglages du préfixe, comme la navigation 3D, ne sont pas touchés).
const SECTION_KEYS := {
	"viewport_3d": ["primary_grid_color", "secondary_grid_color"],
	"viewport_2d": ["grid_color", "guides_color", "viewport_border_color"],
}
## Ciel et sol de l'aperçu 3D : pas des paramètres de l'éditeur, voir preview_environment.gd.
const PREVIEW_SECTION := "preview_environment"
const PREVIEW_SNAPSHOT_KEY := "__preview_environment"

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
	var original := _complete_backup()

	# Valeurs cibles : l'origine, puis le mode « Custom », puis le thème par-dessus.
	var target := {}
	for path: String in original:
		if path != PREVIEW_SNAPSHOT_KEY:
			target[path] = original[path]
	target[PRESET_SETTING] = "Custom"
	target[CODE_THEME_SETTING] = "Custom"
	for path: String in SYSTEM_OVERRIDES:
		target[path] = false
	for section: String in SECTIONS:
		var values: Dictionary = theme.get(section, {})
		for key: String in values:
			target[SECTIONS[section] + key] = values[key]

	# Presets d'abord : en « Custom », Godot garde nos couleurs.
	for path: String in [PRESET_SETTING, CODE_THEME_SETTING]:
		_set_if_exists(settings, path, target[path])
	for path: String in target:
		if path != PRESET_SETTING and path != CODE_THEME_SETTING:
			_set_if_exists(settings, path, target[path])

	var preview: Dictionary = theme.get(PREVIEW_SECTION, original.get(PREVIEW_SNAPSHOT_KEY, {}))
	PreviewEnvironment.apply(preview)

	if remember:
		ThemeLibrary.write_json(_state_path(), {
			"active": theme.get("name", ""),
			"builtin": theme.get("builtin", false),
			"file": theme.get("file", ""),
			PREVIEW_SECTION: preview,
		})


## Godot recharge le ciel et le sol à chaque changement de scène :
## le plugin rappelle cette fonction pour remettre ceux du thème actif.
static func reapply_preview_environment() -> void:
	var state := active_state()
	if state.has(PREVIEW_SECTION):
		PreviewEnvironment.apply(state[PREVIEW_SECTION])


## Dernier thème appliqué : {active, builtin, file, ...}, ou {} si les réglages d'origine sont en place.
static func active_state() -> Dictionary:
	return ThemeLibrary.read_json(_state_path())


static func is_active(theme: Dictionary) -> bool:
	var state := active_state()
	return not state.is_empty() \
		and state.get("builtin", false) == theme.get("builtin", false) \
		and state.get("file", "") == theme.get("file", "")


## Remet les réglages d'avant le premier thème appliqué. Renvoie false s'il n'y a rien à restaurer.
static func restore_original() -> bool:
	if not has_backup():
		return false
	restore_snapshot(_complete_backup())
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
	var preview := PreviewEnvironment.get_colors()
	if not preview.is_empty():
		snap[PREVIEW_SNAPSHOT_KEY] = preview
	return snap


static func restore_snapshot(snap: Dictionary) -> void:
	var settings := EditorInterface.get_editor_settings()
	# Les presets en dernier : ils doivent retrouver leur valeur d'origine.
	for path: String in snap:
		if path not in [PRESET_SETTING, CODE_THEME_SETTING, PREVIEW_SNAPSHOT_KEY]:
			_set_if_exists(settings, path, snap[path])
	for path: String in [PRESET_SETTING, CODE_THEME_SETTING]:
		if snap.has(path):
			_set_if_exists(settings, path, snap[path])
	PreviewEnvironment.apply(snap.get(PREVIEW_SNAPSHOT_KEY, {}))


static func has_backup() -> bool:
	return FileAccess.file_exists(_backup_path())


## Thème construit à partir des réglages actuels (base pour « Nouveau thème »).
static func capture_current(theme_name: String = "Mon thème") -> Dictionary:
	var settings := EditorInterface.get_editor_settings()
	var theme := {"name": theme_name}
	for section: String in SECTIONS:
		theme[section] = {}
	for prop in settings.get_property_list():
		var path: String = prop.name
		if not _is_themed_setting(path) or path == PRESET_SETTING or path in SYSTEM_OVERRIDES:
			continue
		for section: String in SECTIONS:
			if path.begins_with(SECTIONS[section]):
				theme[section][path.trim_prefix(SECTIONS[section])] = serialize(settings.get_setting(path))
				break
	var preview := PreviewEnvironment.get_colors()
	if not preview.is_empty():
		theme[PREVIEW_SECTION] = preview
	return theme


static func _save_backup() -> void:
	ThemeLibrary.write_json(_backup_path(), snapshot())


## Complète une sauvegarde faite par une version antérieure du plugin
## avec les valeurs par défaut de Godot pour les réglages ajoutés depuis.
static func _complete_backup() -> Dictionary:
	var backup := ThemeLibrary.read_json(_backup_path())
	var settings := EditorInterface.get_editor_settings()
	var changed := false
	for prop in settings.get_property_list():
		var path: String = prop.name
		if _is_themed_setting(path) and not backup.has(path) and settings.property_can_revert(path):
			backup[path] = serialize(settings.property_get_revert(path))
			changed = true
	if not backup.has(PREVIEW_SNAPSHOT_KEY):
		var defaults := {}
		for key: String in PreviewEnvironment.DEFAULTS:
			defaults[key] = "#" + PreviewEnvironment.DEFAULTS[key].to_html(false)
		backup[PREVIEW_SNAPSHOT_KEY] = defaults
		changed = true
	if changed:
		ThemeLibrary.write_json(_backup_path(), backup)
	return backup


static func _is_themed_setting(path: String) -> bool:
	if path == PRESET_SETTING or path == CODE_THEME_SETTING:
		return true
	for section: String in SECTIONS:
		var prefix: String = SECTIONS[section]
		if path.begins_with(prefix):
			if SECTION_KEYS.has(section):
				return path.trim_prefix(prefix) in SECTION_KEYS[section]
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
