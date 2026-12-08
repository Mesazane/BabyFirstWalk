class_name HintBar
extends HBoxContainer
## A row of key hints (D-034): badge(s) + what they do, e.g. [D-pad] move  [A] select  [B] back.
## Entries: [[action or [actions...], "text"], ...]. Badges follow the device and the keybinds
## (KeyHint); plain_text() gives the same row as "[Q] left hand   [E] right hand".

var entries: Array = []
var font_px: int = 17
var badge_h: float = 28.0
var text_color: Color = UiKit.INK
var _hints: Array = []  ## per entry: Array[KeyHint]


func _init(p_entries: Array = [], p_font_px: int = 17, p_badge_h: float = 28.0) -> void:
	font_px = p_font_px
	badge_h = p_badge_h
	alignment = BoxContainer.ALIGNMENT_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 8)
	set_entries(p_entries)


func set_entries(p_entries: Array) -> void:
	entries = p_entries
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_hints.clear()
	for i in entries.size():
		var e: Array = entries[i]
		if i > 0:
			var gap := Control.new()
			gap.custom_minimum_size.x = 10
			gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(gap)
		var row: Array = []
		var acts: Array = e[0] if e[0] is Array else [e[0]]
		for a in acts:
			var k := KeyHint.new(str(a), badge_h)
			add_child(k)
			k.refresh()
			row.append(k)
		_hints.append(row)
		var l := UiKit.label(str(e[1]), font_px, text_color)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(l)


func plain_text() -> String:
	var out: Array[String] = []
	for i in entries.size():
		var badges: Array[String] = []
		for k in _hints[i]:
			badges.append((k as KeyHint).plain())
		out.append("%s %s" % [" ".join(badges), str(entries[i][1])])
	return "   ".join(out)
