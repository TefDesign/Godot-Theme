@tool
extends RefCounted
## Ciel et sol de l'« Environnement d'aperçu » de la vue 3D.
##
## Godot n'offre pas d'API publique pour ces couleurs : on retrouve les deux
## sélecteurs du panneau interne de la vue 3D (Node3DEditor), repérés par leur
## étiquette « Sky Color » / « Ground Color », puis on demande à Godot de
## rafraîchir l'aperçu. Si une future version change ce panneau, tout est
## ignoré sans erreur.

const DEFAULTS := {
	"sky_color": Color(0.385, 0.454, 0.55),
	"ground_color": Color(0.2, 0.169, 0.133),
}
const LABELS := {
	"sky_color": "Sky Color",
	"ground_color": "Ground Color",
}
const REFRESH_METHOD := "_preview_settings_changed"


static func is_available() -> bool:
	return _pickers().size() == LABELS.size()


## Couleurs actuelles {"sky_color": "#rrggbb", ...}, ou {} si le panneau est introuvable.
static func get_colors() -> Dictionary:
	var pickers := _pickers()
	if pickers.size() != LABELS.size():
		return {}
	var colors := {}
	for key: String in pickers:
		colors[key] = "#" + pickers[key].color.to_html(false)
	return colors


## Applique les couleurs données ; une couleur absente reprend la valeur par défaut de Godot.
static func apply(values: Dictionary) -> void:
	var editor := _node_3d_editor()
	var pickers := _pickers(editor)
	if pickers.size() != LABELS.size() or not editor.has_method(REFRESH_METHOD):
		return
	for key: String in LABELS:
		var value = values.get(key)
		var color: Color = DEFAULTS[key]
		if value is Color:
			color = value
		elif value is String:
			color = Color.from_string(value, DEFAULTS[key])
		color.a = 1.0
		pickers[key].color = color
	editor.call(REFRESH_METHOD)


static func _node_3d_editor() -> Node:
	var found := EditorInterface.get_base_control().find_children("*", "Node3DEditor", true, false)
	return found[0] if not found.is_empty() else null


static func _pickers(editor: Node = null) -> Dictionary:
	if editor == null:
		editor = _node_3d_editor()
	var result := {}
	if editor == null:
		return result
	for picker in editor.find_children("*", "ColorPickerButton", true, false):
		# Structure : Label("Sky Color") puis MarginContainer > ColorPickerButton.
		var container := picker.get_parent()
		if container == null or container.get_index() == 0:
			continue
		var label := container.get_parent().get_child(container.get_index() - 1) as Label
		if label == null:
			continue
		for key: String in LABELS:
			if label.text == LABELS[key]:
				result[key] = picker
	return result
