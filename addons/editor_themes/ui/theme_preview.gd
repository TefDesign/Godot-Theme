@tool
extends Control
## Miniature d'un thème : un petit éditeur dessiné avec ses vraies couleurs
## (barre d'onglets, panneau latéral, lignes de code colorées).

## [indentation, [[couleur de code, longueur relative], ...]]
const LINES := [
	[0, [["keyword_color", 0.14], ["function_color", 0.26], ["symbol_color", 0.05]]],
	[1, [["control_flow_keyword_color", 0.1], ["member_variable_color", 0.22]]],
	[2, [["engine_type_color", 0.18], ["string_color", 0.32]]],
	[1, [["comment_color", 0.44]]],
	[0, [["keyword_color", 0.12], ["user_type_color", 0.2], ["number_color", 0.08]]],
	[1, [["base_type_color", 0.15], ["text_color", 0.24]]],
]
const CURRENT_LINE := 2
const SELECTED_LINE := 4

var theme_data: Dictionary = {}:
	set(value):
		theme_data = value
		queue_redraw()
var corner_radius := 6


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(0, 64)


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 24 or h < 24:
		return
	var base := _color("interface", "base_color", Color("#292929"))
	var accent := _color("interface", "accent_color", Color("#56a0ff"))
	var bg := _color("code", "background_color", base.darkened(0.2))
	var text := _color("code", "text_color", Color(0.9, 0.9, 0.9))
	var panel := base.darkened(0.18) if base.get_luminance() < 0.5 else base.darkened(0.07)
	var dim := Color(text, 0.3)

	# Fenêtre
	var frame := StyleBoxFlat.new()
	frame.bg_color = base
	frame.set_corner_radius_all(corner_radius)
	frame.anti_aliasing = true
	draw_style_box(frame, Rect2(Vector2.ZERO, size))

	# Barre du haut : pastille d'accent + onglets (le premier est actif)
	var bar_h := maxf(8.0, h * 0.15)
	draw_circle(Vector2(w * 0.06, bar_h * 0.55), maxf(1.5, bar_h * 0.17), accent)
	var tab_w := w * 0.15
	for i in 3:
		var x := w * 0.27 + i * (tab_w + 3.0)
		draw_rect(Rect2(x, bar_h * 0.25, tab_w, bar_h * 0.75), bg if i == 0 else panel)
		if i == 0:
			draw_rect(Rect2(x, bar_h * 0.25, tab_w, 2.0), accent)

	# Panneau latéral
	var side := Rect2(3.0, bar_h + 2.0, w * 0.22, h - bar_h - 5.0)
	draw_rect(side, panel)
	var row_h := side.size.y / 5.0
	for i in 4:
		var y := side.position.y + row_h * (i + 0.8)
		var line_w := side.size.x * (0.72 - 0.14 * (i % 3))
		if i == 1:
			draw_rect(Rect2(side.position.x, y - row_h * 0.4, side.size.x, row_h * 0.8), Color(accent, 0.25))
		draw_rect(Rect2(side.position.x + 4.0, y - 1.0, line_w - 6.0, 2.0), accent if i == 1 else dim)

	# Zone de code
	var code := Rect2(side.end.x + 3.0, bar_h + 2.0, w - side.end.x - 6.0, h - bar_h - 5.0)
	draw_rect(code, bg)
	var line_h := code.size.y / (LINES.size() + 0.6)
	var thick := clampf(line_h * 0.38, 2.0, 5.0)
	var gutter := code.size.x * 0.09
	for i in LINES.size():
		var y := code.position.y + line_h * (i + 0.8)
		if i == CURRENT_LINE:
			draw_rect(Rect2(code.position.x, y - line_h * 0.5, code.size.x, line_h),
				_color("code", "current_line_color", bg.lightened(0.05)))
		draw_rect(Rect2(code.position.x + 3.0, y - thick * 0.5, gutter * 0.45, thick),
			_color("code", "line_number_color", dim))
		var x: float = code.position.x + gutter + LINES[i][0] * code.size.x * 0.06
		var line_start := x
		for segment: Array in LINES[i][1]:
			var seg_len := minf(segment[1] * code.size.x, code.end.x - 3.0 - x)
			if seg_len <= 0.0:
				break
			draw_rect(Rect2(x, y - thick * 0.5, seg_len, thick), _color("code", segment[0], text))
			x += seg_len + thick * 1.2
		if i == SELECTED_LINE:
			draw_rect(Rect2(line_start - 2.0, y - line_h * 0.45, x - line_start, line_h * 0.9),
				_color("code", "selection_color", Color(accent, 0.25)))
		if i == CURRENT_LINE:
			draw_rect(Rect2(x, y - line_h * 0.4, maxf(1.0, thick * 0.45), line_h * 0.8),
				_color("code", "caret_color", accent))


func _color(section: String, key: String, fallback: Color) -> Color:
	var values: Dictionary = theme_data.get(section, {})
	var value = values.get(key)
	if value is Color:
		return value
	if value is String:
		return Color.from_string(value, fallback)
	return fallback
