@tool
extends Control
## Carte « Nouveau thème » : contour en pointillés, s'éclaire au survol.

signal activated

const Style := preload("res://addons/editor_themes/ui/style.gd")

var _hovered := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(0, 104)
	tooltip_text = "Créer un thème à partir des réglages actuels"
	mouse_entered.connect(func() -> void: _hovered = true; queue_redraw())
	mouse_exited.connect(func() -> void: _hovered = false; queue_redraw())


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		activated.emit()
		accept_event()


func _draw() -> void:
	var accent := Style.accent()
	var color := accent if _hovered else Style.dim_font_color()
	if _hovered:
		draw_style_box(Style.flat(Color(accent, 0.08), 10), Rect2(Vector2.ZERO, size))
	var r := Rect2(Vector2.ONE, size - Vector2(2, 2))
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4:
		draw_dashed_line(corners[i], corners[(i + 1) % 4], color, 1.5, 6.0)

	var font := Style.bold_font() if Style.bold_font() else get_theme_default_font()
	var font_size := get_theme_default_font_size()
	var label := "Nouveau thème"
	var text_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var center := size * 0.5
	var plus := 7.0
	var plus_center := center - Vector2(0, text_size.y * 0.5 + 4)
	draw_line(plus_center - Vector2(plus, 0), plus_center + Vector2(plus, 0), color, 2.0)
	draw_line(plus_center - Vector2(0, plus), plus_center + Vector2(0, plus), color, 2.0)
	draw_string(font, Vector2(center.x - text_size.x * 0.5, center.y + text_size.y + 2),
		label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
