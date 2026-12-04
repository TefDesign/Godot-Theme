@tool
extends EditorPlugin

const ThemeManager := preload("res://addons/editor_themes/theme_manager.gd")

## Délai laissé à Godot pour recharger l'état de la vue 3D après un changement de scène.
const PREVIEW_REAPPLY_DELAY := 0.1

var _dock: Control


func _enter_tree() -> void:
	_dock = preload("res://addons/editor_themes/ui/theme_dock.gd").new()
	_dock.name = "Thèmes"
	add_control_to_dock(DOCK_SLOT_RIGHT_UL, _dock)
	scene_changed.connect(_on_scene_changed)
	_on_scene_changed(null)


func _exit_tree() -> void:
	if scene_changed.is_connected(_on_scene_changed):
		scene_changed.disconnect(_on_scene_changed)
	if _dock:
		remove_control_from_docks(_dock)
		_dock.queue_free()
		_dock = null


## Godot recharge le ciel et le sol de l'aperçu 3D avec chaque scène :
## on remet ceux du thème actif juste après.
func _on_scene_changed(_scene_root: Node) -> void:
	get_tree().create_timer(PREVIEW_REAPPLY_DELAY).timeout.connect(ThemeManager.reapply_preview_environment)
