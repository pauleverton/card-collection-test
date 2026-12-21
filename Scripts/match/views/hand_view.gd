extends Control

signal card_played(card: ActionCard)
## The card under the mouse, or null when the mouse leaves the hand (the box view previews it).
signal card_hovered(card: ActionCard)
## A newly drawn card has just left the draw pile (the match screen counts the pile down).
signal card_left_pile
## Picking cards to swap (Square ball): how many are picked now. The match screen updates its button.
signal pick_changed(count: int)
## The swap card itself was clicked again while picking: the player has changed their mind.
signal pick_cancelled

const CARD_UI = preload("res://Scenes/action_card_view.tscn")
const CARD_SIZE := Vector2(180, 250)
const MAX_SPACING := 180.0     ## distance between cards when there's plenty of room
const FAN_MAX_ANGLE := 12.0    ## tilt of the outermost cards, in degrees
const FAN_MAX_DROP := 45.0     ## how much lower the outermost cards sit
const FULL_FAN_CARDS := 7      ## hands smaller than this curve a bit less
const HOVER_LIFT := 70.0
const HOVER_SCALE := 1.15
const MAX_HAND_WIDTH := 1000.0  ## the fan never spreads wider than this
## Cards flying between the hand and the piles.
const PILE_SCALE := 0.3        ## how small a card is while it sits on a pile
const DEAL_TIME := 0.3         ## one card flying from the draw pile into the hand
const DEAL_GAP := 0.1          ## gap between cards when several are drawn together
const DISCARD_TIME := 0.3      ## a played card flying to the discard pile
const SLIDE_TIME := 0.2        ## the cards left in the hand sliding into their new places
## Sorting the hand by type, left to right, like moving up the pitch: keeper, defence,
## move, attacking, skills, utility. An unknown type goes last.
const TYPE_ORDER := ["goalkeeper", "defending", "move", "attacking", "skills", "utility"]

## Centre of the draw pile on screen. The match screen sets this before calling refresh().
var draw_from := Vector2.ZERO
## Centre of the discard pile on screen: cards taken back from it (Tactical Foul) fly in from here.
var recall_from := Vector2.ZERO
## The tile clicked last, so send_to_discard() knows which one to fly away.
var _clicked: Control = null
## Newly drawn cards still sitting on the draw pile, waiting for their turn to fly in.
var dealing := 0
## Picking cards to swap (Square ball): the swap card's tile, the tiles picked so far, the most allowed.
## While _pick_card is set, clicking a card picks or unpicks it instead of playing it.
const PICK_LIFT := 40.0        ## a picked card sits this much higher than the rest
var _pick_card: Control = null
var _picked: Array = []
var _pick_max := 0

func _ready() -> void:
	resized.connect(_layout)   ## re-arrange if the window size changes

## Rebuild the hand from DeckState, SORTED for the eye (SettingsState.hand_sort: by type or by
## cost). Only the screen is sorted: DeckState.hand keeps the order cards arrived in, which is
## how we know which ones are new (they're on the end of it). Cards already in the hand slide
## from where they were to their sorted place; new ones fly in from the draw pile (or the
## discard pile: Tactical Foul, Keep ball) in the order they were dealt.
## Returns how long that takes, so the match screen can wait for it.
## hold_back: leave the last N new cards on the draw pile for now (the 2 drawn when they win the
## ball): they fly in at the next refresh. Used to show a card's own draw before the ball is lost.
func refresh(hold_back: int = 0) -> float:
	_clicked = null
	var old := []                ## [card, position, rotation] of each tile on screen now
	for child in get_children():
		old.append([child.card, child.position, child.rotation_degrees])
		remove_child(child)
		child.queue_free()
	var recalled := DeckState.take_recalled()
	var new_count := mini(DeckState.take_new_draws() + recalled, DeckState.hand.size())
	recalled = mini(recalled, new_count)
	var first_new := DeckState.hand.size() - new_count   ## new cards: the end of DeckState.hand
	hold_back = clampi(hold_back, 0, new_count - recalled)
	DeckState.drawn_since_shown += hold_back             ## still to fly in next time
	var shown := DeckState.hand.size() - hold_back
	var free := DeckState.free_cards.duplicate()   ## each free card marks one tile (copies: the first)
	var entries := []
	for i in shown:
		var card: ActionCard = DeckState.hand[i]
		var is_free := free.has(card)
		if is_free:
			free.erase(card)
		entries.append({"card": card, "i": i, "new": i >= first_new,
				"from_discard": i >= first_new and i < first_new + recalled, "free": is_free})
	entries.sort_custom(_sorts_before)
	for e in entries:
		var ui = CARD_UI.instantiate()
		ui.setup(e["card"], 1.0, true)       ## true: show where it can be played
		ui.card_clicked.connect(_on_card_clicked.bind(ui))
		ui.mouse_entered.connect(_on_hover.bind(ui, true))
		ui.mouse_exited.connect(_on_hover.bind(ui, false))
		add_child(ui)
		if e["free"]:
			ui.show_free()
		e["ui"] = ui
	_layout()
	## The old cards slide from where they were. Only if the numbers match: after a redeal every
	## card is new, so they all fly in instead. Copies of a card are interchangeable.
	if old.size() == first_new:
		var used := []
		for e in entries:
			if e["new"]:
				continue
			for k in old.size():
				if not used.has(k) and old[k][0] == e["card"]:
					used.append(k)
					_slide_from(e["ui"], old[k][1], old[k][2])
					break
	var arriving := entries.filter(func(e): return e["new"])
	arriving.sort_custom(func(a, b): return a["i"] < b["i"])    ## in the order they were dealt
	return _deal_in(arriving)

## The order cards sit in your hand. By type: TYPE_ORDER, then A–Z. By cost: cheapest first
## (a free card counts as 0), then A–Z. Copies keep the order they arrived in.
func _sorts_before(a: Dictionary, b: Dictionary) -> bool:
	var ka := _sort_key(a)
	var kb := _sort_key(b)
	if ka != kb:
		return ka < kb
	return a["i"] < b["i"]

func _sort_key(e: Dictionary) -> String:
	var card: ActionCard = e["card"]
	var type := TYPE_ORDER.find(card.card_type)
	if type < 0:
		type = TYPE_ORDER.size()                     ## an unknown type goes last
	var cost := 0 if e["free"] else card.energy_cost
	if SettingsState.hand_sort == "cost":
		return "%02d|%s|%02d" % [99 - cost, card.display_name.to_lower(), type]   ## 99 - cost: dearest first
	return "%02d|%s|%02d" % [type, card.display_name.to_lower(), cost]

## Stop a tile's slide to its place in the hand, if one is still running (only one at a time).
func _stop_slide(ui: Control) -> void:
	if not ui.has_meta("slide"):
		return
	var slide: Tween = ui.get_meta("slide")
	if slide.is_valid():
		slide.kill()

## Start a tile where it used to be, and slide it to its new (sorted) place.
func _slide_from(ui: Control, old_pos: Vector2, old_rot: float) -> void:
	var new_pos := ui.position
	var new_rot := ui.rotation_degrees
	ui.position = old_pos
	ui.rotation_degrees = old_rot
	_stop_slide(ui)
	var tw := ui.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(ui, "position", new_pos, SettingsState.t(SLIDE_TIME))
	tw.tween_property(ui, "rotation_degrees", new_rot, SettingsState.t(SLIDE_TIME))
	ui.set_meta("slide", tw)
		
func _on_card_clicked(card: ActionCard, ui: Control) -> void:
	if _pick_card != null:
		_toggle_pick(ui)
		return
	_clicked = ui
	card_played.emit(card)

# ---------- Picking cards to swap (Square ball) ----------

## The swap card was clicked: it stays up, and every other card can be picked (up to `most`).
func start_pick(card: ActionCard, most: int) -> void:
	_pick_card = _clicked
	_pick_max = most
	_picked.clear()
	if _pick_card == null:
		for ui in get_children():
			if ui.card == card:
				_pick_card = ui
				break
	for ui in get_children():
		ui.set_play_state("normal")        ## any card can be picked, playable or not
	_pick_card.highlight(true)
	_rest_at(_pick_card, -HOVER_LIFT)

## Click a card: pick it (it lifts, gold edge) or unpick it. Clicking the swap card cancels.
func _toggle_pick(ui: Control) -> void:
	if ui == _pick_card:
		pick_cancelled.emit()
		return
	if _picked.has(ui):
		_picked.erase(ui)
		ui.highlight(false)
		_rest_at(ui, 0.0)
	elif _picked.size() < _pick_max:
		_picked.append(ui)
		ui.highlight(true)
		_rest_at(ui, -PICK_LIFT)
	pick_changed.emit(_picked.size())

## The cards picked so far (for MatchRules.play).
func picked_cards() -> Array:
	return _picked.map(func(ui): return ui.card)

## Done picking (swapped or cancelled): everything back down. swapped = the picked cards are about
## to be played, so the swap card becomes the clicked one and flies to the discard pile.
func end_pick(swapped: bool) -> Array:
	var tiles := _picked.duplicate()
	for ui in get_children():
		ui.highlight(false)
		if not swapped or not tiles.has(ui):
			_rest_at(ui, 0.0)
	_clicked = _pick_card if swapped else null
	_pick_card = null
	_picked.clear()
	return tiles

## Raise (negative) or lower a tile from its place in the fan, and keep it there after hovering.
func _rest_at(ui: Control, lift: float) -> void:
	ui.set_meta("pick_lift", lift)
	_stop_slide(ui)
	var tw := ui.create_tween()
	tw.tween_property(ui, "position:y", ui.get_meta("rest_y") + lift, 0.1)
	ui.set_meta("slide", tw)

## Fly a particular tile to the discard pile (a card Square ball swaps out).
func send_tile_to_discard(ui: Control, target: Vector2) -> float:
	_clicked = ui
	return send_to_discard(target)

## Fly the new tiles in, one after another: from the draw pile, or from the discard pile for
## cards taken back from it (they don't count down the draw pile).
func _deal_in(arriving: Array) -> float:
	dealing = arriving.filter(func(e): return not e["from_discard"]).size()
	var total := 0.0
	for k in arriving.size():
		var ui: Control = arriving[k]["ui"]
		var from_discard: bool = arriving[k]["from_discard"]
		var rest_pos := ui.position
		var rest_rot := ui.rotation_degrees
		var delay := SettingsState.t(DEAL_GAP) * k
		var time := SettingsState.t(DEAL_TIME)
		## Start small, on top of the draw pile (or the discard pile).
		ui.position = _pos_centred_on(recall_from if from_discard else draw_from, PILE_SCALE, self)
		ui.rotation_degrees = 0.0
		ui.scale = Vector2.ONE * PILE_SCALE
		ui.mouse_filter = Control.MOUSE_FILTER_IGNORE    ## no hover while it's flying
		var tw := ui.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(ui, "position", rest_pos, time).set_delay(delay)
		tw.tween_property(ui, "rotation_degrees", rest_rot, time).set_delay(delay)
		tw.tween_property(ui, "scale", Vector2.ONE, time).set_delay(delay)
		if not from_discard:
			tw.tween_callback(_left_pile).set_delay(delay)   ## as it sets off, the pile count drops
		tw.chain().tween_callback(ui.set_mouse_filter.bind(Control.MOUSE_FILTER_STOP))
		total = delay + time
	return total

## One more card has left the draw pile.
func _left_pile() -> void:
	dealing = maxi(dealing - 1, 0)
	card_left_pile.emit()

## Fly a particular card to the discard pile (a random card thrown away by a lunge).
func send_card_to_discard(card: ActionCard, target: Vector2) -> float:
	for ui in get_children():
		if ui.card == card:
			_clicked = ui
			break
	return send_to_discard(target)

## Fly the card that was just clicked to the discard pile, then remove it.
## Returns how long it takes.
func send_to_discard(target: Vector2) -> float:
	var ui := _clicked
	_clicked = null
	if ui == null or not is_instance_valid(ui):
		return 0.0
	## A slide still running would keep moving it in the hand's terms once it's left the hand
	## (it jumped when several cards left at once: Square ball, Last ditch tackle). Stop it.
	_stop_slide(ui)
	## Move it out of the hand (keeping where it is on screen) so the rest can close the gap.
	var screen: Control = get_parent()
	ui.reparent(screen)
	ui.z_index = 200
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layout(true)
	var time := SettingsState.t(DISCARD_TIME)
	var tw := ui.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(ui, "position", _pos_centred_on(target, PILE_SCALE, screen), time)
	tw.tween_property(ui, "rotation_degrees", 0.0, time)
	tw.tween_property(ui, "scale", Vector2.ONE * PILE_SCALE, time)
	tw.chain().tween_callback(ui.queue_free)
	return time
	
## Fly every card in the hand back to the draw pile (the kick-off redeal).
## The tiles are cleared away by the next refresh(). Returns how long it takes.
func return_all_to(target: Vector2) -> float:
	var time := SettingsState.t(DISCARD_TIME)
	for child in get_children():
		var ui := child as Control
		ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tw := ui.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.tween_property(ui, "position", _pos_centred_on(target, PILE_SCALE, self), time)
		tw.tween_property(ui, "rotation_degrees", 0.0, time)
		tw.tween_property(ui, "scale", Vector2.ONE * PILE_SCALE, time)
	return time

## Where a tile must sit (inside `parent`) so that, shrunk to `s`, its middle is on `point`.
## Needed because the tiles pivot at the bottom-centre, like a held card.
func _pos_centred_on(point: Vector2, s: float, parent: Control) -> Vector2:
	var pivot := Vector2(CARD_SIZE.x / 2.0, CARD_SIZE.y)
	return point - parent.global_position - pivot + Vector2(0, CARD_SIZE.y * s / 2.0)

## Place every card: spread out if there's room, overlapping if not, in a gentle fan.
## slide = true: glide there (closing the gap after a card is played) instead of jumping.
func _layout(slide: bool = false) -> void:
	var cards := get_children()
	var n := cards.size()
	if n == 0:
		return
	var usable_width: float = min(size.x, MAX_HAND_WIDTH)
	var spacing := MAX_SPACING
	if n > 1:
		spacing = min(MAX_SPACING, (usable_width - CARD_SIZE.x) / (n - 1))
	var total_width := spacing * (n - 1) + CARD_SIZE.x
	var start_x := (size.x - total_width) / 2.0
	var middle := (n - 1) / 2.0
	## Small hands curve less, so 2 or 3 cards don't look oddly splayed.
	var spread: float = min(n, FULL_FAN_CARDS) / float(FULL_FAN_CARDS)
	for i in n:
		var ui: Control = cards[i]
		var t := 0.0                       ## -1 = far left, 0 = centre, +1 = far right
		if n > 1:
			t = (i - middle) / middle
		ui.size = CARD_SIZE
		ui.pivot_offset = Vector2(CARD_SIZE.x / 2.0, CARD_SIZE.y)   ## pivot at the bottom, like a held card
		var place := Vector2(start_x + i * spacing, t * t * FAN_MAX_DROP * spread)
		var angle := t * FAN_MAX_ANGLE * spread
		if slide:
			_stop_slide(ui)
			var tw := ui.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(ui, "position", place, SettingsState.t(SLIDE_TIME))
			tw.tween_property(ui, "rotation_degrees", angle, SettingsState.t(SLIDE_TIME))
			ui.set_meta("slide", tw)
		else:
			ui.position = place
			ui.rotation_degrees = angle		
		ui.scale = Vector2.ONE
		ui.z_index = i
		ui.set_meta("rest_y", place.y)
		ui.set_meta("rest_rotation",angle)
		ui.set_meta("rest_z", i)
		ui.set_meta("pick_lift", 0.0)

## Hovering lifts, straightens and enlarges a card, and brings it to the front.
func _on_hover(ui: Control, hovering: bool) -> void:
	if ui.get_parent() != self:
		card_hovered.emit(null)
		return      ## it's flying to the discard pile, or being removed: leave it alone
	card_hovered.emit(ui.card if hovering else null)
	var tween := create_tween().set_parallel(true)
	if hovering:
		ui.z_index = 100
		tween.tween_property(ui, "position:y", ui.get_meta("rest_y") - HOVER_LIFT, 0.1)
		tween.tween_property(ui, "rotation_degrees", 0.0, 0.1)
		tween.tween_property(ui, "scale", Vector2.ONE * HOVER_SCALE, 0.1)
	else:
		ui.z_index = ui.get_meta("rest_z")
		tween.tween_property(ui, "position:y", ui.get_meta("rest_y") + ui.get_meta("pick_lift", 0.0), 0.1)
		tween.tween_property(ui, "rotation_degrees", ui.get_meta("rest_rotation"), 0.1)
		tween.tween_property(ui, "scale", Vector2.ONE, 0.1)
