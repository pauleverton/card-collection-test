class_name DeckView
extends Control
## THE MATCH'S PILES, side by side: click the draw pile or the discard pile to open it.
##   Draw pile (left)     what's still to come, grouped by type with ×N, sorted by name, so you
##                        know what's left but not what's next.
##   Discard pile (right) every card as it was played, newest first (cards that bring back your
##                        last cards need the order).
## Closes with Esc, the Close button or a click outside the panel. Nothing here changes the piles.
##
## grouped(cards, factor) builds the grouped list; DeckTab (your deck between matches) uses it too.

const CARD_UI := preload("res://Scenes/action_card_view.tscn")
const CARD_SCRIPT := preload("res://Scripts/cards/action_card_view.gd")   ## for TYPE_COLOURS
const PANEL_RECT := Rect2(110, 60, 1700, 960)
const DIM := Color(0, 0, 0, 0.72)
const PANEL := Color("14211a")
const PANEL_EDGE := Color("3e6b4a")
const GOLD := Color("f2c14e")
const GREY := Color("9fb09f")
const WHITE := Color("edefe9")
const CARD_FACTOR := 0.6                          ## cards in the view (1.0 = hand size)
const TYPE_ORDER := ["attacking", "move", "utility", "defending", "skills"]

static func open(parent: Node) -> DeckView:
	var view := DeckView.new()
	parent.add_child(view)
	view._build()
	return view

func _build() -> void:
	z_index = 100
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = DIM
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			close())

	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.border_color = PANEL_EDGE
	style.set_border_width_all(3)
	style.set_corner_radius_all(14)
	style.set_content_margin_all(28)
	panel.add_theme_stylebox_override("panel", style)
	panel.position = PANEL_RECT.position
	panel.size = PANEL_RECT.size
	add_child(panel)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 14)
	panel.add_child(page)

	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 36)
	page.add_child(columns)
	columns.add_child(_column("DRAW PILE", DeckState.draw_pile.size(), "What's left to come. Not in order.",
			grouped(DeckState.draw_pile, CARD_FACTOR)))
	var divider := ColorRect.new()
	divider.color = PANEL_EDGE
	divider.custom_minimum_size.x = 2
	columns.add_child(divider)
	var discards := DeckState.discard_pile.duplicate()
	discards.reverse()                           ## newest first
	columns.add_child(_column("DISCARD PILE", discards.size(), "Newest first.", _in_order(discards)))

	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_END
	page.add_child(bottom)
	var close_button := Button.new()
	close_button.text = "Close"
	close_button.custom_minimum_size = Vector2(160, 52)
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.pressed.connect(close)
	UiStyle.secondary(close_button)
	bottom.add_child(close_button)

## One half of the view: a heading, a line under it, and its cards (scrolling if there are many).
func _column(title: String, count: int, note: String, cards: Control) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_stretch_ratio = 1.0
	column.add_theme_constant_override("separation", 6)
	column.add_child(_label("%s  ·  %d" % [title, count], 30, WHITE))
	column.add_child(_label(note, 18, GREY))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	scroll.add_child(cards)
	return column

## The discard pile: every card, in the order given, no grouping.
static func _in_order(cards: Array) -> Control:
	var row := HFlowContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("h_separation", 12)
	row.add_theme_constant_override("v_separation", 12)
	if cards.is_empty():
		row.add_child(_label("Empty", 24, GREY))
	for c in cards:
		row.add_child(_card_with_count(c, 1, CARD_FACTOR))
	return row

## One of each card, grouped by type, with ×N on copies. Sorted by name within each type,
## so a pile's order is never given away.
static func grouped(cards: Array, factor: float) -> VBoxContainer:
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	if cards.is_empty():
		list.add_child(_label("Empty", 24, GREY))
		return list
	var counts := {}
	for c in cards:
		counts[c] = counts.get(c, 0) + 1
	var types := TYPE_ORDER.duplicate()
	for c in counts:
		if c.card_type not in types:
			types.append(c.card_type)
	for type in types:
		var of_type: Array = counts.keys().filter(func(c): return c.card_type == type)
		if of_type.is_empty():
			continue
		of_type.sort_custom(func(a, b): return a.display_name < b.display_name)
		var total := 0
		for c in of_type:
			total += counts[c]
		var heading := HBoxContainer.new()
		heading.add_theme_constant_override("separation", 10)
		var swatch := ColorRect.new()
		swatch.color = CARD_SCRIPT.TYPE_COLOURS.get(type, Color.GRAY)
		swatch.custom_minimum_size = Vector2(14, 14)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		heading.add_child(swatch)
		heading.add_child(_label("%s  ·  %d" % [type.to_upper(), total], 20, GREY))
		list.add_child(heading)
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 14)
		row.add_theme_constant_override("v_separation", 10)
		list.add_child(row)
		for c in of_type:
			row.add_child(_card_with_count(c, counts[c], factor))
	return list

## A card, with a gold ×N badge on its right edge when you have more than one.
static func _card_with_count(card: ActionCard, n: int, factor: float) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = CARD_SCRIPT.BASE_SIZE * factor + Vector2(14, 0)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ui = CARD_UI.instantiate()
	ui.setup(card, factor)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(ui)
	if n > 1:
		var badge := PanelContainer.new()
		var style := StyleBoxFlat.new()
		style.bg_color = GOLD
		style.set_corner_radius_all(16)
		style.content_margin_left = 10
		style.content_margin_right = 10
		badge.add_theme_stylebox_override("panel", style)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_child(_label("×%d" % n, roundi(30 * factor), Color("232323")))
		holder.add_child(badge)
		## On the card's right edge, level with the big number: clear of the name and the cost.
		badge.position = Vector2(CARD_SCRIPT.BASE_SIZE.x * factor - 22 * factor, CARD_SCRIPT.BASE_SIZE.y * factor * 0.42)
	return holder

func close() -> void:
	queue_free()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):     ## Esc closes this, not the pause menu
		get_viewport().set_input_as_handled()
		close()

static func _label(text: String, font_size: int, colour: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", colour)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
