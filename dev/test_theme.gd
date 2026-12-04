@tool
extends EditorScript
## Test manuel, en attendant le dock.
## Ouvrir ce script puis Fichier > Exécuter (Cmd+Maj+X) dans l'éditeur de script.

const ThemeManager := preload("res://addons/editor_themes/theme_manager.gd")
const ThemeLibrary := preload("res://addons/editor_themes/theme_library.gd")

## Nom d'un thème intégré, ou "" pour restaurer les réglages d'origine.
const THEME_TO_TEST := "Néon"


func _run() -> void:
	if THEME_TO_TEST.is_empty():
		print("Restauration : ", "OK" if ThemeManager.restore_original() else "rien à restaurer")
		return
	for theme in ThemeLibrary.list_builtin():
		if theme.name == THEME_TO_TEST:
			ThemeManager.apply(theme)
			print("Thème appliqué : ", THEME_TO_TEST)
			return
	push_error("Thème introuvable : %s" % THEME_TO_TEST)
