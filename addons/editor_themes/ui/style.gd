@tool
extends RefCounted
## Couleurs, icônes et styles tirés du thème actuel de l'éditeur,
## pour que le dock s'accorde avec n'importe quel thème.


static func editor_color(color_name: String, fallback: Color) -> Color:
	var editor_theme := EditorInterface.get_editor_theme()
	if editor_theme and editor_theme.has_color(color_name, "Editor"):
		return editor_theme.get_color(color_name, "Editor")
	return fallback


static func icon(icon_name: String) -> Texture2D:
	var editor_theme := EditorInterface.get_editor_theme()
	if editor_theme and editor_theme.has_icon(icon_name, "EditorIcons"):
		return editor_theme.get_icon(icon_name, "EditorIcons")
	return null


static func bold_font() -> Font:
	var editor_theme := EditorInterface.get_editor_theme()
	if editor_theme and editor_theme.has_font("bold", "EditorFonts"):
		return editor_theme.get_font("bold", "EditorFonts")
	return null


static func accent() -> Color:
	return editor_color("accent_color", Color("#56a0ff"))


static func base() -> Color:
	return editor_color("base_color", Color("#292929"))


static func font_color() -> Color:
	var editor_theme := EditorInterface.get_editor_theme()
	if editor_theme and editor_theme.has_color("font_color", "Label"):
		return editor_theme.get_color("font_color", "Label")
	return Color(0.9, 0.9, 0.9)


static func dim_font_color() -> Color:
	var color := font_color()
	color.a = 0.55
	return color


static func is_dark() -> bool:
	return base().get_luminance() < 0.5


## Fond de carte, légèrement décollé de la couleur de base.
static func surface(level: float = 1.0) -> Color:
	return base().lightened(0.05 * level) if is_dark() else base().darkened(0.04 * level)


static func flat(bg: Color, radius: int = 8, border := Color.TRANSPARENT, border_width: int = 0,
		margin_x: float = 8.0, margin_y: float = 8.0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_corner_radius_all(radius)
	style.border_color = border
	style.set_border_width_all(border_width)
	style.content_margin_left = margin_x
	style.content_margin_right = margin_x
	style.content_margin_top = margin_y
	style.content_margin_bottom = margin_y
	style.anti_aliasing = true
	return style


static func contrast_text(bg: Color) -> Color:
	return Color(0.08, 0.08, 0.1) if bg.get_luminance() > 0.55 else Color.WHITE


## Titre de section discret, en petites capitales.
static func style_section_title(label: Label) -> void:
	label.uppercase = true
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_color", dim_font_color())
	var font := bold_font()
	if font:
		label.add_theme_font_override("font", font)


## Bouton principal, rempli avec la couleur d'accent.
static func style_primary_button(button: Button) -> void:
	var color := accent()
	button.add_theme_stylebox_override("normal", flat(color, 6, Color.TRANSPARENT, 0, 14, 6))
	button.add_theme_stylebox_override("hover", flat(color.lightened(0.12), 6, Color.TRANSPARENT, 0, 14, 6))
	button.add_theme_stylebox_override("pressed", flat(color.darkened(0.12), 6, Color.TRANSPARENT, 0, 14, 6))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var text := contrast_text(color)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, text)
	var font := bold_font()
	if font:
		button.add_theme_font_override("font", font)
