class_name GameLogo
extends Control
## The game's logo (D-034): three stacked, tilted word stickers (cream, mint, cream), built from text.
## Shared by the main menu and the Credits card (D-041). `px` = font size of each word; the layout
## scales with it (designed at 50 px).

const DESIGN_PX := 50.0
const FILLS: Array[Color] = [UiKit.PAPER, UiKit.MINT, UiKit.PAPER]
const TILTS: Array[float] = [-4.0, 3.0, -2.0]
const OFFSETS: Array[Vector2] = [Vector2(0, 0), Vector2(118, 50), Vector2(34, 104)]


func _init(words: Array = ["Baby", "First", "Step"], px: int = 50) -> void:
	name = "Logo"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var k: float = float(px) / DESIGN_PX
	var extent := Vector2.ZERO
	for i in mini(words.size(), 3):
		var st := Stamp.new(str(words[i]), px, FILLS[i], TILTS[i])
		st.name = "Word%d" % i
		add_child(st)
		st.position = OFFSETS[i] * k
		st.size = st.get_combined_minimum_size()
		extent = extent.max(st.position + st.size)
	# Hugs the words (the sticker padding does not scale with px), so a centred logo really sits in the middle.
	custom_minimum_size = extent
