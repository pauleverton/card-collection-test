class_name DeckTab
extends Control
## YOUR DECK between matches: tucked into the bottom-left edge of the screen (the match's draw pile
## spot), with only its edge showing, so it never sits on top of anything.
##   Hover   your deck slides out, with a drawer of your cards above it (grouped, ×N on copies).
##   Click   keeps it open; click again, click away or Esc to close.
##   A card you win flies to it: the deck slides out, the count ticks up per copy, then tucks away.
## One line per screen, at the end of _ready (so it sits above the screen, and anything opened
## later, like the board meeting, sits above it): deck_tab = DeckTab.add_to(self).

const PILE_COLOUR := Color("2f5d8a")      ## = the match's draw pile
const PILE_SIZE := Vector2(110, 150)      ## = PileView.PILE_SIZE
const PILE_Y := 898                       ## = the match's DRAW_RECT
const OUT_X := 32                         ## slid out: exactly where the match's draw pile sits
const PEEK := 30                          ## how much of the deck shows at the edge when tucked away
const SLIDE_TIME := 0.18
const CLOSE_DELAY := 0.25                 ## leaving the deck/drawer this long closes it (not pinned)
const DRAWER_RECT := Rect2(0, 40, 660, 840)
const DRAWER_FILL := Color("14211a")
const DRAWER_EDGE := Color("3e6b4a")
const CARD_FACTOR := 0.55
## A card flying into the deck.
const FLY_TIME := 0.45
const FLY_GAP := 0.15                     ## between copies (Nutmeg: 4)
const FLY_END_SCALE := 0.3
## Card edges stepping out behind the pile, so the tucked-away sliver reads as a deck.
const EDGE_STEPS := [12, 6]

var deck := Control.new()                 ## the pile and the card edges behind it, slid together
var pile := PileView.new()
var drawer := PanelContainer.new()
var _catcher := Control.new()             ## while pinned: a click anywhere else closes it
var _open := false
var _pinned := false
var _flying := false

static func add_to(screen: Control) -> DeckTab:
	var tab := DeckTab.new()
	screen.add_child(tab)
	return tab

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	_catcher.visible = false
	add_child(_catcher)
	_catcher.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_catcher.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			_close())

	var style := StyleBoxFlat.new()
	style.bg_color = DRAWER_FILL
	style.border_color = DRAWER_EDGE
	style.set_border_width_all(3)
	style.border_width_left = 0
	style.corner_radius_top_right = 14
	style.corner_radius_bottom_right = 14
	style.set_content_margin_all(22)
	drawer.add_theme_stylebox_override("panel", style)
	drawer.size = DRAWER_RECT.size
	drawer.position = Vector2(-DRAWER_RECT.size.x, DRAWER_RECT.position.y)
	drawer.visible = false
	drawer.mouse_exited.connect(_maybe_close)
	add_child(drawer)

	deck.mouse_filter = Control.MOUSE_FILTER_IGNORE
	deck.position = Vector2(_tucked_x(), PILE_Y)
	add_child(deck)
	for step in EDGE_STEPS:
		var edge := PileView.new()
		edge.setup("", PILE_COLOUR.darkened(0.25))
		edge.set_count(0)
		edge.count_label.text = ""
		deck.add_child(edge)
		edge.size = PILE_SIZE
		edge.position = Vector2(step, 0)
	pile.setup("Deck", PILE_COLOUR)
	pile.set_count(RunState.deck.size())
	deck.add_child(pile)
	pile.size = PILE_SIZE
	_show_words(false, 0.0)
	pile.make_clickable()
	pile.mouse_entered.connect(_on_hover)
	pile.mouse_exited.connect(_maybe_close)
	pile.clicked.connect(_on_click)

func _tucked_x() -> float:
	return PEEK - PILE_SIZE.x

## The count and "Deck" only show when it's slid out (tucked away, a sliver of them looks broken).
func _show_words(on: bool, time: float = SLIDE_TIME) -> void:
	for label in [pile.count_label, pile.title_label]:
		var tw := create_tween()
		tw.tween_property(label, "modulate:a", 1.0 if on else 0.0, SettingsState.t(time))

## Out: slide, THEN the words fade in. Back in: the words go at once, THEN it slides. So no part
## of the writing is ever seen at the screen edge, not even mid-slide.
func _slide_deck(out: bool) -> void:
	if out:
		var tw := _slide(deck, Vector2(OUT_X, PILE_Y))
		tw.finished.connect(func():
			if deck.position.x == OUT_X:
				_show_words(true, 0.12))
	else:
		_show_words(false, 0.0)
		_slide(deck, Vector2(_tucked_x(), PILE_Y))

func _on_hover() -> void:
	if not _flying and not _open:
		_show_drawer()

func _on_click() -> void:
	if _flying:
		return
	if _pinned:
		_close()
		return
	if not _open:
		_show_drawer()
	_pinned = true
	_catcher.visible = true

func _show_drawer() -> void:
	_open = true
	for child in drawer.get_children():
		drawer.remove_child(child)
		child.queue_free()
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 12)
	drawer.add_child(page)
	page.add_child(DeckView._label("YOUR DECK", 28, DeckView.WHITE))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	scroll.add_child(DeckView.grouped(RunState.deck, CARD_FACTOR))
	drawer.visible = true
	_slide_deck(true)
	_slide(drawer, DRAWER_RECT.position)

func _maybe_close() -> void:
	await get_tree().create_timer(CLOSE_DELAY).timeout
	if _pinned or not _open or _flying:
		return
	var mouse := get_global_mouse_position()
	if pile.get_global_rect().has_point(mouse) or drawer.get_global_rect().has_point(mouse):
		return
	_close()

func _close() -> void:
	_open = false
	_pinned = false
	_catcher.visible = false
	_slide_deck(false)
	var tw := _slide(drawer, Vector2(-DRAWER_RECT.size.x, DRAWER_RECT.position.y))
	tw.finished.connect(func():
		if not _open:
			drawer.visible = false)

func _unhandled_input(event: InputEvent) -> void:
	if _open and event.is_action_pressed("ui_cancel"):   ## Esc closes this, not the pause menu
		get_viewport().set_input_as_handled()
		_close()

func _slide(node: Control, to: Vector2) -> Tween:
	var tw := create_tween()
	tw.tween_property(node, "position", to, SettingsState.t(SLIDE_TIME)) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return tw

## The card you just picked (`from`, already added to RunState.deck) flies to the deck: the deck
## slides out, each copy lands and the count ticks up, then it tucks away again. Nothing else can
## be clicked meanwhile. Await it: it finishes when the deck is tucked away again.
func fly_into(from: Control, card: ActionCard) -> void:
	_flying = true
	if _open:
		_close()
	var copies := card.copies_when_added
	var before := RunState.deck.size() - copies
	pile.set_count(before)
	var blocker := Control.new()
	blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(blocker)
	blocker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_slide_deck(true)
	var start := from.global_position
	var start_scale: Vector2 = from.get_global_transform().get_scale()
	from.modulate.a = 0.0                     ## the card on screen becomes the first flyer
	var end := Vector2(OUT_X, PILE_Y) + PILE_SIZE / 2.0 - from.size * FLY_END_SCALE / 2.0
	for i in copies:
		var flyer = DeckView.CARD_UI.instantiate()
		flyer.setup(card, from.size.x / DeckView.CARD_SCRIPT.BASE_SIZE.x)
		flyer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		flyer.z_index = 10
		add_child(flyer)
		flyer.global_position = start
		flyer.scale = start_scale
		var tw := flyer.create_tween()
		tw.tween_interval(SettingsState.t(SLIDE_TIME + FLY_GAP * i))
		tw.set_parallel(true)
		tw.tween_property(flyer, "global_position", end, SettingsState.t(FLY_TIME)) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(flyer, "scale", Vector2.ONE * FLY_END_SCALE, SettingsState.t(FLY_TIME))
		tw.set_parallel(false)
		var landed := before + i + 1             ## the count once this copy lands
		tw.tween_callback(func():
			pile.set_count(landed)
			pile.pulse()
			flyer.queue_free())
	var landed_all := SettingsState.t(SLIDE_TIME + FLY_GAP * (copies - 1) + FLY_TIME + 0.35)
	await get_tree().create_timer(landed_all).timeout
	_slide_deck(false)
	await get_tree().create_timer(SettingsState.t(SLIDE_TIME)).timeout
	blocker.queue_free()
	_flying = false
