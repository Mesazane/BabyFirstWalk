class_name UiKit
extends RefCounted
## Shared look of every menu and HUD panel (D-034): the "bold ink sticker" language (thick ink outline,
## hard offset shadow with no blur, a separate focus ring, tilted sticker headers, Fredoka type, radius
## by element: panel 14 / button 8 / small 4) in Baby First Step's own nursery palette: cream paper,
## cocoa-brown ink, mint for the main action, coral for danger and focus, gold only for stars and
## treasures. The project theme (assets/ui/cozy_theme.tres) is generated from build_theme() by
## tools/build_theme.gd, so this file is the single source of the look.

const INK := Color("#4A3428")
const PAPER := Color("#FFF4E0")
const WELL := Color("#F4E0C2")
const PEACH := Color("#FFE0C7")
const PEACH_HOVER := Color("#FFEBDB")
const PEACH_PRESSED := Color("#F0C7A8")
const MINT := Color("#8FD6C2")
const MINT_HOVER := Color("#A9E4D4")
const MINT_PRESSED := Color("#6CBFA7")
const CORAL := Color("#E0786C")
const CORAL_HOVER := Color("#EA9187")
const CORAL_PRESSED := Color("#C95E53")
const FOCUS := Color("#D2544A")
const GOLD := Color("#F5C84C")
const SKY := Color("#A9D3F2")
const MUTED := Color("#8A6E5C")
const DISABLED := Color("#E9DCCB")
const BACKDROP := Color(0.29, 0.20, 0.16, 0.58)

const INK_PANEL := 4
const INK_BUTTON := 3
const INK_SMALL := 2
const R_PANEL := 14
const R_BUTTON := 8
const R_SMALL := 4
const SHADOW_PANEL := Vector2(5, 6)
const SHADOW_BUTTON := Vector2(4, 5)
const SHADOW_SMALL := Vector2(3, 4)
const FOCUS_GAP := 6

const DISPLAY_FONT_PATH := "res://assets/fonts/Fredoka-Bold.ttf"
const BODY_FONT_PATH := "res://assets/fonts/Fredoka-Medium.ttf"

## Buttons that are the main action of their screen (Play, Resume, Play Again, the active tab).
const PRIMARY := &"PrimaryButton"
## Buttons that erase something (Yes, reset).
const DANGER := &"DangerButton"


static func display_font() -> Font:
	return load(DISPLAY_FONT_PATH) as Font


static func body_font() -> Font:
	return load(BODY_FONT_PATH) as Font


## Dark text for a coloured fill: the fill pushed toward the ink, not plain black.
static func dark_of(fill: Color) -> Color:
	return fill.lerp(INK, 0.8)


## A rounded box with an ink outline and, when `shadow` is not zero, a hard offset shadow.
static func box(fill: Color, radius: int = R_PANEL, ink: int = INK_PANEL, shadow: Vector2 = Vector2.ZERO,
		margin: Vector2 = Vector2(18, 12)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = INK
	sb.set_border_width_all(ink)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	sb.content_margin_left = margin.x
	sb.content_margin_right = margin.x
	sb.content_margin_top = margin.y
	sb.content_margin_bottom = margin.y
	if shadow != Vector2.ZERO:
		# shadow_size 1 = no visible blur: the sticker's hard shadow.
		sb.shadow_color = INK
		sb.shadow_size = 1
		sb.shadow_offset = shadow
	return sb


static func panel_box(fill: Color = PAPER, raised: bool = true) -> StyleBoxFlat:
	return box(fill, R_PANEL, INK_PANEL, SHADOW_PANEL if raised else Vector2.ZERO, Vector2(26, 20))


static func well_box() -> StyleBoxFlat:
	return box(WELL, R_BUTTON, INK_BUTTON, Vector2.ZERO, Vector2(18, 14))


## HUD panels: thinner ink, smaller shadow, slightly see-through paper.
static func hud_box() -> StyleBoxFlat:
	return box(Color(PAPER, 0.95), 10, INK_BUTTON, SHADOW_SMALL, Vector2(14, 8))


static func stamp_box(fill: Color) -> StyleBoxFlat:
	return box(fill, R_BUTTON, INK_BUTTON, SHADOW_SMALL, Vector2(16, 4))


## The focus ring: drawn FOCUS_GAP px outside the button, so a focused button never looks like a
## hovered one.
static func focus_box() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = FOCUS
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(R_BUTTON + FOCUS_GAP)
	sb.set_expand_margin_all(FOCUS_GAP)
	sb.anti_aliasing = true
	return sb


## Normal / hover / pressed / disabled boxes of a button filled with `fill`. Pressed sinks: the
## shadow shrinks and the text moves down with it.
static func button_boxes(fill: Color, hover: Color, pressed: Color) -> Dictionary:
	var margin := Vector2(20, 8)
	var normal := box(fill, R_BUTTON, INK_BUTTON, SHADOW_BUTTON, margin)
	var hv := box(hover, R_BUTTON, INK_BUTTON, SHADOW_BUTTON, margin)
	var pr := box(pressed, R_BUTTON, INK_BUTTON, Vector2(1, 2), margin)
	pr.content_margin_top = margin.y + 3
	pr.content_margin_bottom = margin.y - 3
	var dis := box(DISABLED, R_BUTTON, INK_BUTTON, Vector2.ZERO, margin)
	dis.border_color = Color(INK, 0.35)
	return {"normal": normal, "hover": hv, "pressed": pr, "hover_pressed": pr, "disabled": dis}


static func style_button(theme: Theme, type: StringName, fill: Color, hover: Color, pressed: Color, text: Color) -> void:
	var boxes: Dictionary = button_boxes(fill, hover, pressed)
	for k in boxes.keys():
		theme.set_stylebox(k, type, boxes[k])
	theme.set_stylebox("focus", type, focus_box())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		theme.set_color(c, type, text)
	theme.set_color("font_disabled_color", type, Color(INK, 0.4))


## Round slider knob: cream with an ink ring (coral ring while focused or hovered).
static func knob_texture(ring: Color) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.6, 0.66, 0.9, 0.97])
	g.colors = PackedColorArray([PAPER, PAPER, ring, ring, Color(ring, 0.0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 30
	t.height = 30
	return t


## The project theme (written to assets/ui/cozy_theme.tres by tools/build_theme.gd).
static func build_theme() -> Theme:
	var t := Theme.new()
	t.default_font = body_font()
	t.default_font_size = 18
	t.set_color("font_color", "Label", INK)

	t.set_font("font", "Button", display_font())
	t.set_font_size("font_size", "Button", 22)
	style_button(t, "Button", PEACH, PEACH_HOVER, PEACH_PRESSED, INK)
	t.set_type_variation(PRIMARY, "Button")
	style_button(t, PRIMARY, MINT, MINT_HOVER, MINT_PRESSED, dark_of(MINT))
	t.set_type_variation(DANGER, "Button")
	style_button(t, DANGER, CORAL, CORAL_HOVER, CORAL_PRESSED, dark_of(CORAL))

	t.set_stylebox("panel", "PanelContainer", panel_box())

	var track := box(WELL, R_SMALL, INK_SMALL, Vector2.ZERO, Vector2(0, 6))
	var fill := box(MINT, R_SMALL, INK_SMALL, Vector2.ZERO, Vector2(0, 6))
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	t.set_icon("grabber", "HSlider", knob_texture(INK))
	t.set_icon("grabber_highlight", "HSlider", knob_texture(FOCUS))
	t.set_stylebox("focus", "HSlider", focus_box())

	t.set_stylebox("background", "ProgressBar", box(WELL, R_SMALL, INK_SMALL, Vector2.ZERO, Vector2.ZERO))
	t.set_stylebox("fill", "ProgressBar", box(MINT, R_SMALL, INK_SMALL, Vector2.ZERO, Vector2.ZERO))
	return t


## A Label in the display font with an optional ink outline (HUD captions over the 3D room).
static func display_label(text: String, px: int, col: Color = INK, outline: int = 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", display_font())
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	if outline > 0:
		l.add_theme_color_override("font_outline_color", INK)
		l.add_theme_constant_override("outline_size", outline)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func label(text: String, px: int, col: Color = INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## A thin ink rule between the content and the footer of a card.
static func divider() -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(INK, 0.85)
	r.custom_minimum_size = Vector2(0, 3)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Gradient from `col` (left) to transparent (right), behind a menu column over the 3D room.
static func side_fade(col: Color, solid_until: float, gone_at: float) -> TextureRect:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, solid_until, gone_at])
	g.colors = PackedColorArray([col, col, Color(col, 0.0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 256
	tex.height = 4
	var r := TextureRect.new()
	r.texture = tex
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
