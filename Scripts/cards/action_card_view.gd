extends Button
## One action card drawn as a card: a colour band by type (energy cost + name), the value,
## the description, the zones it plays in (5 little boxes), and type + rarity along the bottom. A card with `art` is full-art instead:
## the picture is the whole face, with only the energy cost drawn on top (_build_full_art).
## The match hand uses it at its normal size (180×250); setup's `factor` makes it bigger
## or smaller elsewhere (reward screen 1.3, deck grids ~0.8).
## Play state (set by the match screen) is shown on the card itself, never by tinting it:
## greyed = can't play here, green outline = gets you through.

signal card_clicked(card: ActionCard)

const BASE_SIZE := Vector2(180, 250)     ## the hand's card size (hand_view CARD_SIZE)
const PAPER := Color("f7f4ec")
const INK := Color("141a15")
const SOFT_INK := Color("3a453c")
const EDGE := Color("ddd7c8")
const GOLD := Color("f2c14e")
const THROUGH := Color("3fbf55")         ## outline: this card gets you through
const THROUGH_WIDTH := 7         ## outline thickness at factor 1.0
const THROUGH_GLOW := 18         ## how far the green glow spreads (px)
const BOOSTED := Color("2e8b4e")  ## a number boosted right now (Lucky Charm odds, Gegenpress)
const BLOCKED := Color(0.5, 0.5, 0.5)    ## greyed out (solid, so the pitch doesn't show through)
const BANNED_TINT := Color(0.75, 0.45, 0.45)   ## switched off by the boss: dim and red
const BANNED := Color("ff5a4a")                ## its outline
const TYPE_COLOURS := {"attacking": Color("c9302c"), "move": Color("2b5bc4"),
		"utility": Color("d9822b"), "defending": Color("2f7a3a"), "skills": Color("1f8a8a")}
const RARITY_COLOURS := {"common": Color("9aa59b"), "uncommon": Color("3e8fd0"),
		"rare": Color("c9302c"), "special": Color("c99a2e")}
## Cards WITH art are full-art: the picture is the whole card face (it carries its own name and
## look), and only these live bits are drawn on top. Cards without art keep the plain design.
const FULL_ART_COST := true      ## draw the energy cost circle over the art (top left)
const FULL_ART_VALUE := false    ## draw the value over the art (top right)
## Font sizes at factor 1.0.
const NAME_SIZE := 20
const NAME_MIN_SIZE := 12        ## long names shrink down to this to stay on one line
const VALUE_SIZE := 44
const VALUE_SIZE_WITH_ART := 30
const DESC_SIZE := 13
const FOOTER_SIZE := 12
const COIN_SIZE := 28
## The zones strip near the bottom (match hand only): 5 little boxes, your box on the left to their box on the
## right (as the pitch is drawn), filled in the card's colour where it can be played.
const SHOW_ZONES := true
const ZONE_BOX := Vector2(15, 8)     ## one box, at factor 1.0
const ZONE_GAP := 3.0
const ZONE_NAMES := ["Your box", "Your half", "Midfield", "Their half", "Their box"]

var card: ActionCard
var _factor := 1.0
var _full_art := false           ## true = this card shows its artwork as the whole face
var _value_label: Label = null   ## the big number, so a chance card can show boosted odds
var _cost_label: Label = null    ## the energy cost, so a free card (One-Two) can show 0
var _show_zones := false         ## the zones strip (match hand only)


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	pressed.connect(func(): card_clicked.emit(card))

## `factor` scales the whole card (1.0 = hand size, 1.3 = a big reward card).
## `zones` = show where it can be played (the match hand only: that's when you need it).
func setup(data: ActionCard, factor: float = 1.0, zones: bool = false) -> void:
	card = data
	_factor = factor
	text = ""
	custom_minimum_size = BASE_SIZE * factor
	_full_art = data.art != null
	_apply_outline(Color(0, 0, 0, 0), 0)
	var colour: Color = TYPE_COLOURS.get(data.card_type, Color.GRAY)
	_show_zones = zones and SHOW_ZONES
	if _show_zones:
		tooltip_text = _zones_text(data)
	if _full_art:
		_build_full_art(data, colour)
		return
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.add_child(_band(data, colour))
	box.add_child(_middle(data))
	if _show_zones:
		var strip := _zones(data, colour, SOFT_INK)
		strip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(strip)
	box.add_child(_footer(data, colour))
	_ignore_mouse(box)

## A gold outline: picked (e.g. on the training ground).
func highlight(on: bool) -> void:
	_apply_outline(GOLD if on else Color(0, 0, 0, 0), 4 if on else 0)

## Match hand: "blocked" = can't play here (greyed), "through" = gets you through
## (green outline), anything else = normal.
func set_play_state(state: String) -> void:
	match state:
		"blocked":
			modulate = BLOCKED
			_apply_outline(Color(0, 0, 0, 0), 0)
		"banned":
			modulate = BANNED_TINT
			_apply_outline(BANNED, int(THROUGH_WIDTH * _factor))
		"through":
			modulate = Color.WHITE
			_apply_outline(THROUGH, int(THROUGH_WIDTH * _factor))
		_:
			modulate = Color.WHITE
			_apply_outline(Color(0, 0, 0, 0), 0)

## The card's background in every state, with an optional outline. A THROUGH outline also
## glows. Hover adds a thin gold edge unless the card already has an outline of its own.
func _apply_outline(outline: Color, width: int) -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = PAPER
		style.draw_center = not _full_art       ## full-art: the picture sits behind, the edge on top
		style.set_corner_radius_all(int(10 * _factor))
		style.shadow_color = Color(0, 0, 0, 0.4)
		style.shadow_size = int(6 * _factor)
		style.shadow_offset = Vector2(0, 3 * _factor)
		if width > 0:
			style.border_color = outline
			style.set_border_width_all(width)
			if outline == THROUGH:
				style.shadow_color = Color(THROUGH, 0.75)    ## the glow
				style.shadow_size = int(THROUGH_GLOW * _factor)
				style.shadow_offset = Vector2.ZERO
		elif state == "hover":
			style.border_color = GOLD
			style.set_border_width_all(2)
		add_theme_stylebox_override(state, style)

## The value as shown: a chance card shows its % (Long Shot: 10%), a card with no value (0, e.g.
## Cruyff Turn, Switch it up) shows nothing, everything else its value.
static func value_text(data: ActionCard) -> String:
	if data.base_value == 0 and data.chance > 0:
		return "%d%%" % roundi(data.chance * 100)
	if data.base_value == 0:
		return ""
	return str(data.base_value)
	
## A chance card shows its chance as it stands in this match (green when boosted, e.g. by Lucky Charm).
func show_chance(chance: float) -> void:
	if _value_label == null or card.chance <= 0 or card.base_value != 0:
		return
	_value_label.text = "%d%%" % roundi(chance * 100)
	if chance > card.chance:
		_value_label.add_theme_color_override("font_color", Color("2e8b4e"))

## Gegenpress: while a boost is on, cards with a value show it boosted, in green (back to normal
## when it ends). percent = MatchRules.possession_boost. Not on defending cards: the boost ends
## when you lose the ball, so it never reaches them.
func show_boost(percent: int) -> void:
	if _value_label == null or card.base_value == 0 or card.usable_when == "defending":
		return
	if not has_meta("value_colour"):
		set_meta("value_colour", _value_label.get_theme_color("font_color"))
	if percent > 0:
		_value_label.text = str(roundi(card.base_value * (1.0 + percent / 100.0)))
		_value_label.add_theme_color_override("font_color", BOOSTED)
	else:
		_value_label.text = str(card.base_value)
		_value_label.add_theme_color_override("font_color", get_meta("value_colour"))
# ---------- Pieces ----------



## A full-art card: the picture fills the card (corners rounded to match the card), drawn
## BEHIND the card's own edge so the hover and "gets you through" outlines still show on top.
## Then the live numbers the artist leaves off: the energy cost, and the value if switched on.
func _build_full_art(data: ActionCard, colour: Color) -> void:
	var frame := Panel.new()                    ## rounds the picture's corners
	var shape := StyleBoxFlat.new()
	shape.set_corner_radius_all(int(10 * _factor))
	frame.add_theme_stylebox_override("panel", shape)
	frame.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	frame.show_behind_parent = true
	add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var art := TextureRect.new()
	art.texture = data.art
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED   ## fill the card, trim any spare edge
	frame.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := 8 * _factor
	if FULL_ART_COST:
		var coin := _cost_coin(data, colour)
		add_child(coin)
		coin.position = Vector2(margin, margin)
	if FULL_ART_VALUE:
		var value := _label(value_text(data), VALUE_SIZE_WITH_ART, Color.WHITE)
		_value_label = value
		value.add_theme_color_override("font_outline_color", INK)
		value.add_theme_constant_override("outline_size", int(8 * _factor))
		add_child(value)
		value.position = Vector2(BASE_SIZE.x * _factor - margin - value.get_minimum_size().x, margin * 0.5)
	if _show_zones:                     ## on a dark tab along the bottom edge, so it shows on any art
		var tab := PanelContainer.new()
		var tab_style := StyleBoxFlat.new()
		tab_style.bg_color = Color(INK, 0.75)
		tab_style.set_corner_radius_all(int(5 * _factor))
		tab_style.set_content_margin_all(3 * _factor)
		tab.add_theme_stylebox_override("panel", tab_style)
		tab.add_child(_zones(data, colour.lightened(0.25), Color(1, 1, 1, 0.7)))
		add_child(tab)
		var tab_size := tab.get_combined_minimum_size()
		tab.position = Vector2((BASE_SIZE.x * _factor - tab_size.x) / 2.0, BASE_SIZE.y * _factor - tab_size.y - margin * 0.6)
	for child in get_children():
		_ignore_mouse(child)            ## clicks and hovers go to the card itself, not the pieces on it

## The energy cost in a white circle, in the card's type colour (band and full-art cards).
func _cost_coin(data: ActionCard, colour: Color) -> PanelContainer:
	var coin := PanelContainer.new()
	var coin_size := COIN_SIZE * _factor
	coin.custom_minimum_size = Vector2(coin_size, coin_size)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var coin_style := StyleBoxFlat.new()
	coin_style.bg_color = Color.WHITE
	coin_style.set_corner_radius_all(int(coin_size / 2.0))
	coin_style.border_color = colour
	coin_style.set_border_width_all(int(2 * _factor) if _full_art else 0)   ## a ring so it stands out on art
	coin.add_theme_stylebox_override("panel", coin_style)
	var cost := _label(str(data.energy_cost), NAME_SIZE, colour)
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	coin.add_child(cost)
	_cost_label = cost
	return coin

## This card is free to play (One-Two drew it): 0 in a gold circle.
func show_free() -> void:
	if _cost_label == null:
		return
	_cost_label.text = "0"
	var coin: PanelContainer = _cost_label.get_parent()
	var style: StyleBoxFlat = coin.get_theme_stylebox("panel").duplicate()
	style.bg_color = GOLD
	coin.add_theme_stylebox_override("panel", style)

## The zones strip: 5 little boxes, filled where the card can be played, empty where it can't.
func _zones(data: ActionCard, fill: Color, edge: Color) -> Control:
	var strip := ZoneStrip.new()
	strip.zones = data.play_zones
	strip.fill = fill
	strip.edge = edge
	strip.box = ZONE_BOX * _factor
	strip.gap = ZONE_GAP * _factor
	strip.custom_minimum_size = Vector2(strip.box.x * 5 + strip.gap * 4, strip.box.y + 6 * _factor)
	return strip

## Hover text: where it can be played, e.g. "Plays in: Your box, Your half".
static func _zones_text(data: ActionCard) -> String:
	var names := []
	for i in 5:
		if data.play_zones & (1 << i):
			names.append(ZONE_NAMES[i])
	return "Plays in: " + (", ".join(names) if not names.is_empty() else "nowhere")

## Draws the 5 boxes (filled = playable there). Its own small Control so it just draws itself.
class ZoneStrip extends Control:
	var zones := 0
	var fill := Color.GRAY
	var edge := Color.GRAY
	var box := Vector2(15, 8)
	var gap := 3.0

	func _draw() -> void:
		var top := (size.y - box.y) / 2.0
		for i in 5:
			var rect := Rect2(Vector2(i * (box.x + gap), top), box)
			if zones & (1 << i):
				draw_rect(rect, fill)
			else:
				draw_rect(rect.grow(-0.5), edge, false, 1.0)

## Coloured band across the top: energy cost in a white circle, then the name.
func _band(data: ActionCard, colour: Color) -> PanelContainer:
	var band := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = colour
	var r := int(10 * _factor)
	style.corner_radius_top_left = r
	style.corner_radius_top_right = r
	style.set_content_margin_all(8 * _factor)
	band.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(6 * _factor))
	band.add_child(row)
	row.add_child(_cost_coin(data, colour))
	var name_label := _label(data.display_name.to_upper(), NAME_SIZE, Color.WHITE)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	## One line, never wrapped, so every band is the same height. The room left for the name
	## is the card's width minus the margins (8 each side), the cost circle and the gap.
	var room := (BASE_SIZE.x - 16 - COIN_SIZE - 6) * _factor
	_fit_on_one_line(name_label, room)
	row.add_child(name_label)
	return band


## The middle: the big value, the description.
func _middle(data: ActionCard) -> VBoxContainer:
	var middle := VBoxContainer.new()
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	middle.add_theme_constant_override("separation", int(2 * _factor))
	var value := _label(value_text(data), VALUE_SIZE, INK)
	_value_label = value
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.visible = value.text != ""         ## no value: the description sits in the middle on its own
	middle.add_child(value)
	var desc := _label(data.description, DESC_SIZE, SOFT_INK)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size.x = (BASE_SIZE.x - 20) * _factor
	middle.add_child(desc)
	return middle

## Along the bottom: type on the left, a rarity dot + word on the right, above a thin line.
func _footer(data: ActionCard, colour: Color) -> PanelContainer:
	var footer := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0)
	style.border_color = EDGE
	style.border_width_top = 1
	style.set_content_margin_all(6 * _factor)
	footer.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	footer.add_child(row)
	var type_label := _label(data.card_type.to_upper(), FOOTER_SIZE, colour)
	type_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(type_label)
	var dot := Panel.new()
	var dot_size := 8 * _factor
	dot.custom_minimum_size = Vector2(dot_size, dot_size)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var dot_style := StyleBoxFlat.new()
	dot_style.bg_color = RARITY_COLOURS.get(data.card_rarity, EDGE)
	dot_style.set_corner_radius_all(int(dot_size / 2.0))
	dot.add_theme_stylebox_override("panel", dot_style)
	row.add_child(dot)
	row.add_child(_label(" " + data.card_rarity.to_upper(), FOOTER_SIZE, SOFT_INK))
	return footer

# ---------- Helpers ----------

func _label(words: String, font_size: int, colour: Color) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_font_size_override("font_size", int(font_size * _factor))
	label.add_theme_color_override("font_color", colour)
	return label

## Shrink a label's font until its text fits `width` on one line (down to NAME_MIN_SIZE).
## If it still doesn't fit, the end is trimmed with "…" rather than wrapping.
func _fit_on_one_line(label: Label, width: float) -> void:
	var font := label.get_theme_font("font")
	var font_size := NAME_SIZE
	while font_size > NAME_MIN_SIZE and font.get_string_size(label.text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, int(font_size * _factor)).x > width:
		font_size -= 1
	label.add_theme_font_size_override("font_size", int(font_size * _factor))
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

## Clicks and hovers go to the card (the button), not the pieces inside it.
func _ignore_mouse(node: Node) -> void:
	if node is Control:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_ignore_mouse(child)
