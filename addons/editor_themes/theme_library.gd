@tool
extends RefCounted
## Charge, enregistre, importe et exporte les thèmes (fichiers JSON).

const BUILTIN_DIR := "res://addons/editor_themes/themes/"
const INTERNAL_KEYS := ["builtin", "file"]


## Dossier de données du plugin, partagé par tous les projets
## (dans le dossier de configuration de l'éditeur Godot).
static func data_dir() -> String:
	var dir := EditorInterface.get_editor_paths().get_config_dir().path_join("editor_themes")
	DirAccess.make_dir_recursive_absolute(dir)
	return dir


static func user_dir() -> String:
	var dir := data_dir().path_join("themes")
	DirAccess.make_dir_recursive_absolute(dir)
	return dir


static func list_builtin() -> Array[Dictionary]:
	return _load_dir(BUILTIN_DIR, true)


static func list_user() -> Array[Dictionary]:
	return _load_dir(user_dir(), false)


## Enregistre un thème personnalisé. Renvoie le chemin du fichier.
static func save_user(theme: Dictionary) -> String:
	var clean := _strip_internal(theme)
	var path := user_dir().path_join(file_name_for(clean.name))
	var err := write_json(path, clean)
	if err != OK:
		push_error("Editor Themes : impossible d'enregistrer « %s » (%s)." % [path, error_string(err)])
		return ""
	return path


static func delete_user(theme: Dictionary) -> void:
	if theme.get("builtin", false):
		push_error("Editor Themes : un thème intégré ne peut pas être supprimé.")
		return
	var path := user_dir().path_join(theme.get("file", file_name_for(theme.get("name", ""))))
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


## Lit un fichier de thème externe. Renvoie {} s'il est invalide.
static func import_file(path: String) -> Dictionary:
	var theme := read_json(path)
	if not is_valid(theme):
		push_error("Editor Themes : « %s » n'est pas un thème valide." % path)
		return {}
	return _strip_internal(theme)


static func export_file(theme: Dictionary, path: String) -> Error:
	return write_json(path, _strip_internal(theme))


static func is_valid(theme: Dictionary) -> bool:
	if not (theme.get("name") is String) or String(theme.name).strip_edges().is_empty():
		return false
	return theme.get("interface") is Dictionary or theme.get("code") is Dictionary


static func read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}


static func write_json(path: String, data: Dictionary) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(data, "\t"))
	return OK


static func _load_dir(dir: String, builtin: bool) -> Array[Dictionary]:
	var themes: Array[Dictionary] = []
	var files := Array(DirAccess.get_files_at(dir))
	files.sort()
	for file: String in files:
		if file.get_extension() != "json":
			continue
		var theme := read_json(dir.path_join(file))
		if not is_valid(theme):
			push_warning("Editor Themes : thème invalide ignoré « %s »." % file)
			continue
		theme["builtin"] = builtin
		theme["file"] = file
		themes.append(theme)
	return themes


static func _strip_internal(theme: Dictionary) -> Dictionary:
	var clean := theme.duplicate(true)
	for key in INTERNAL_KEYS:
		clean.erase(key)
	return clean


## Nom du fichier JSON d'un thème personnel.
static func file_name_for(theme_name: String) -> String:
	var slug := theme_name.strip_edges().to_lower().validate_filename().replace(" ", "_")
	return (slug if not slug.is_empty() else "theme") + ".json"
