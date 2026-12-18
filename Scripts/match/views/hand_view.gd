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

## Rebuild the hand from DeckState. Newly drawn cards fly in from the draw pile.
## Returns how long that takes, so the match screen can wait for it.
func refresh() -> float:
	_clicked = null
	var old_places := []         ## where the cards already in the hand sit now: they slide from here
	for child in get_children():
		old_places.append([child.position, child.rotation_degrees])
		remove_child(child)
		child.queue_free()
	var free := DeckState.free_cards.duplicate()   ## each free card marks one tile (copies: the first)
	for card in DeckState.hand:
		var ui = CARD_UI.instantiate()
		ui.setup(card, 1.0, true)            ## true: show where it can be played
		ui.card_clicked.connect(_on_card_clicked.bind(ui))
		ui.mouse_entered.connect(_on_hover.bind(ui, true))
		ui.mouse_exited.connect(_on_hover.bind(ui, false))
		add_child(ui)
		if free.has(card):
			free.erase(card)
			ui.show_free()
	_layout()
	var recalled := DeckState.take_recalled()
	var new_count := DeckState.take_new_draws() + recalled
	## The old cards are the first ones in the hand (new ones go on the end). Only slide them if
	## the numbers match: after a redeal every card is new, so they all fly in instead.
	if old_places.size() == get_child_count() - new_count:
		_slide_from(old_places)
	return _deal_in(new_count, recalled)

## Start each of the first cards where it used to be, and slide it to its new place.
func _slide_from(old_places: Array) -> void:
	for i in old_places.size():
		var ui: Control = get_child(i)
		var new_pos := ui.position
		var new_rot := ui.rotation_degrees
		ui.position = old_places[i][0]
		ui.rotation_degrees = old_places[i][1]
		var tw := ui.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(ui, "position", new_pos, SettingsState.t(SLIDE_TIME))
		tw.tween_property(ui, "rotation_degrees", new_rot, SettingsState.t(SLIDE_TIME))
		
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
	var tw := ui.create_tween()
	tw.tween_property(ui, "position:y", ui.get_meta("rest_y") + lift, 0.1)

## Fly a particular tile to the discard pile (a card Square ball swaps out).
func send_tile_to_discard(ui: Control, target: Vector2) -> float:
	_clicked = ui
	return send_to_discard(target)

## New cards are always at the END of the hand, so the last `count` tiles are the new ones.
## (Two Short Passes are the same Resource, so we can't tell them apart any other way.)
## The first `recalled` of them came back from the discard pile (taken before any draw), so they
## fly in from there and don't count down the draw pile.
func _deal_in(count: int, recalled: int = 0) -> float:
	var cards := get_children()
	count = min(count, cards.size())
	recalled = mini(recalled, count)
	dealing = count - recalled
	var total := 0.0
	for i in count:
		var ui: Control = cards[cards.size() - count + i]
		var from_discard := i < recalled
		var rest_pos := ui.position
		var rest_rot := ui.rotation_degrees
		var delay := SettingsState.t(DEAL_GAP) * i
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
			var tw := ui.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(ui, "position", place, SettingsState.t(SLIDE_TIME))
			tw.tween_property(ui, "rotation_degrees", angle, SettingsState.t(SLIDE_TIME))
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
