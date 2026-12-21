## The real match screen: the hand sorts, new cards land in their place, Square ball's picking,
## Gegenpress's green numbers. Animations run at full speed (instant) here.
extends "res://tests/test_case.gd"

var screen: Node
var m: MatchRules

func _open(zone: int, has_ball: bool, hand: Array, draw := [], discard := []) -> void:
	SettingsState.anim_time = 0.0
	seed(1234)
	RunState.new_run()
	LeagueState.start_season()
	RunState.picked = RunState.squad.slice(0, 3)
	screen = load("res://Scenes/match_screen.tscn").instantiate()
	add_child(screen)
	await _wait(0.3)
	m = screen.pitch
	m.has_ball = has_ball
	m.zone = zone
	m.energy = 10
	m.strength = 1000000                 ## nothing breaks through: the ball stays put
	if has_ball:
		m._flip_press()
	else:
		m._flip_attack()
	DeckState.hand = hand.duplicate()
	DeckState.draw_pile = draw.duplicate()
	DeckState.discard_pile = discard.duplicate()
	DeckState.free_cards.clear()
	DeckState.drawn_since_shown = 0
	DeckState.recalled_since_shown = 0
	screen.busy = false
	await screen.refresh_all()
	await _wait(0.1)

func _close() -> void:
	screen.queue_free()
	await _wait(0.05)

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func _tiles() -> Array:
	return screen.hand.get_children()

func _shown() -> Array:
	return _tiles().map(func(t): return t.card.display_name)

func _click(c: ActionCard) -> void:
	for t in _tiles():
		if t.card == c:
			t.pressed.emit()
			return

## Paul's order (19 Dec), written out here on purpose: the test must not read the game's own
## constant, or a wrong order would be checked against itself. Change both together.
const TYPE_ORDER := ["goalkeeper", "defending", "move", "attacking", "skills", "utility"]

## The hand on screen is in the chosen order: by type (keeper, defence, move, attacking, skills,
## utility, then A-Z) or by cost (dearest first, then A-Z).
func _in_order(sort: String) -> bool:
	var tiles := _tiles()
	for i in tiles.size() - 1:
		var a: ActionCard = tiles[i].card
		var b: ActionCard = tiles[i + 1].card
		var ka := [TYPE_ORDER.find(a.card_type), a.display_name.to_lower()]
		var kb := [TYPE_ORDER.find(b.card_type), b.display_name.to_lower()]
		if sort == "cost":
			ka = [-a.energy_cost, a.display_name.to_lower()]
			kb = [-b.energy_cost, b.display_name.to_lower()]
		if ka[0] > kb[0] or (ka[0] == kb[0] and ka[1] > kb[1]):
			return false
	return true

func test_hand_sorting() -> void:
	var tk := card("starting_cards/tackle")
	var sp := card("starting_cards/short_pass")
	var dr := card("starting_cards/dribble")
	var th := card("starting_cards/through_ball")
	var bl := card("starting_cards/block")
	var rt := card("starting_cards/retain_possession")
	var sh := card("starting_cards/shoot")
	SettingsState.hand_sort = "type"
	await _open(1, true, [sh, tk, rt, sp, bl, dr, th], [tk, sh, bl])
	ok(_in_order("type"), "sorted by type: %s" % ", ".join(_shown()))
	ok(DeckState.hand[0] == sh, "only the screen is sorted (the game's hand keeps arrival order)")
	_click(rt)
	await _wait(0.3)
	ok(_tiles().size() == DeckState.hand.size() and _in_order("type"), "new cards land in their place: %s" % ", ".join(_shown()))
	SettingsState.hand_sort = "cost"
	await screen.refresh_all()
	ok(_in_order("cost"), "sorted by cost: %s" % ", ".join(_shown()))
	await _close()

func test_cards_from_the_discard_pile() -> void:
	var tf := card("cards_to_buy/tactical_foul")
	var tk := card("starting_cards/tackle")
	var bl := card("starting_cards/block")
	await _open(2, false, [tf], [], [bl, tk])
	var drawn_before: int = DeckState.draw_pile.size()
	_click(tf)
	await _wait(0.3)
	ok(_tiles().size() == DeckState.hand.size() and DeckState.hand.has(tk), "Tactical Foul's cards are in the hand: %s" % ", ".join(_shown()))
	ok(DeckState.draw_pile.size() == drawn_before and screen.hand.dealing == 0, "they came from the discard pile, not the draw pile")
	await _close()

func test_square_ball_picking() -> void:
	var sq := card("cards_to_buy/square_ball")
	var tk := card("starting_cards/tackle")
	var sp := card("starting_cards/short_pass")
	var dr := card("starting_cards/dribble")
	await _open(2, true, [sq, tk, sp], [dr, dr, dr])
	_click(sq)
	await _wait(0.1)
	ok(screen.busy and screen.swap_button.visible, "clicking it opens picking (Swap button shown, nothing else can be done)")
	_click(tk)
	await _wait(0.05)
	ok(screen.swap_button.text.contains("1"), "picking a card updates the button: %s" % screen.swap_button.text.replace("\n", " "))
	var energy := m.energy
	screen.cancel_pick_button.pressed.emit()
	await _wait(0.1)
	ok(not screen.busy and m.energy == energy and DeckState.hand.has(sq), "Cancel: nothing spent, Square ball still in hand")
	_click(sq)
	await _wait(0.05)
	_click(tk)
	await _wait(0.05)
	screen.swap_button.pressed.emit()
	await _wait(0.3)
	ok(not screen.busy and not DeckState.hand.has(tk) and DeckState.discard_pile.has(tk), "Swap: the picked card went, a new one came")
	ok(_tiles().size() == DeckState.hand.size(), "the screen shows the new hand")
	await _close()

func test_gegenpress_numbers() -> void:
	var gp := card("cards_to_buy/gegenpress")
	var sp := card("starting_cards/short_pass")
	var tk := card("starting_cards/tackle")
	await _open(2, false, [gp, sp, tk], [sp, tk])
	m.just_lost_ball = true
	await screen.refresh_all()
	_click(gp)
	await _wait(0.3)
	for t in _tiles():
		if t.card == sp:
			ok(t._value_label.text != str(sp.base_value), "move card shows its boosted value (%s)" % t._value_label.text)
		if t.card == tk:
			ok(t._value_label.text == str(tk.base_value), "defending card doesn't (%s)" % t._value_label.text)
	await _close()

## Your box: Intercept and Last ditch tackle get an answer row ("Win the ball"), and playing
## Last ditch tackle takes its cards out of the hand on screen.
func test_ball_winners_in_your_box() -> void:
	var ic := card("cards_to_buy/intercept")
	var ld := card("cards_to_buy/last_ditch_tackle")
	var throw := ld.effect(ThrowAwayCards) as ThrowAwayCards
	var sp := card("starting_cards/short_pass")
	var bl := card("starting_cards/block")
	var hand := [ic, ld, bl]
	for i in throw.count:
		hand.append(sp)
	await _open(0, false, hand, [sp, sp, sp, sp])
	YourBoxRules.set_their_chance(m)
	m.they_just_arrived = true
	await screen.refresh_all()
	var rows: Dictionary = screen.our_box_view._row_for
	ok(rows.has(ic.display_name), "Intercept has a row in your box")
	ok(rows.has(ld.display_name), "Last ditch tackle has a row in your box")
	_click(ld)
	await get_tree().process_frame
	ok(_shown().count(sp.display_name) == 0, "the thrown cards leave the hand straight away (%s)" % ", ".join(_shown()))
	await _wait(0.5)
	ok(m.has_ball, "Last ditch tackle won the ball")
	ok(_shown().count(sp.display_name) == 2, "the thrown cards left the hand, 2 new ones drawn (%s)" % ", ".join(_shown()))
	await _close()

## Several cards leaving the hand at once (Last ditch tackle) fly straight from where they were
## to the discard pile. They used to jump up the screen first: a slide still running in the hand
## kept moving them after they'd left it. Needs real animation time to show, so it's slowed here.
func test_thrown_cards_fly_without_jumping() -> void:
	var ld := card("cards_to_buy/last_ditch_tackle")
	var sp := card("starting_cards/short_pass")
	var cr := card("starting_cards/cross")
	var sh := card("starting_cards/shoot")
	var bl := card("starting_cards/block")
	await _open(0, false, [ld, bl, sp, sh, cr], [sp, sp, sp, sp])
	YourBoxRules.set_their_chance(m)
	await screen.refresh_all()
	var start := {}
	for t in _tiles():
		start[t.card.display_name] = t.global_position.y
	SettingsState.anim_time = 1.0
	_click(ld)
	await _wait(0.12)
	var worst := 0.0
	for t in screen.hand.get_parent().get_children():
		if t.get("card") is ActionCard and start.has(t.card.display_name):
			worst = maxf(worst, start[t.card.display_name] - t.global_position.y)
	ok(worst < 30.0, "no card jumps up on its way to the discard pile (worst %d px up)" % worst)
	SettingsState.anim_time = 0.0
	await _wait(1.5)
	await _close()

## A card that draws, then nothing playable: its own draw lands (greyed, with the energy you were
## left with) BEFORE the cards for their possession arrive. Sampled frame by frame at real speed.
func test_own_draw_lands_before_the_ball_goes() -> void:
	var retain := card("starting_cards/retain_possession")
	var draw := retain.effect(DrawCards) as DrawCards
	var gain := retain.effect(GainEnergy) as GainEnergy
	var tk := card("starting_cards/tackle")
	if not ok(draw != null and gain != null, "Retain has DrawCards and GainEnergy"):
		return
	await _open(2, true, [retain], [tk, tk, tk, tk, tk, tk])
	m.energy = retain.energy_cost + 1
	await screen.refresh_all()
	var left := mini(1 + gain.amount, StackingRules.max_energy(m))
	SettingsState.anim_time = 1.0
	_click(retain)
	var seen_own := false        ## a frame with only Retain's own draw in hand, greyed, energy shown
	var own_first := true        ## never more than its own draw before that frame
	for i in 200:
		await get_tree().process_frame
		var n := _tiles().filter(func(t): return t.card == tk).size()
		if not seen_own and n > draw.count:
			own_first = false
		if n == draw.count and screen.energy_label.text == "Energy %d" % left:
			seen_own = true
		if seen_own and n > draw.count:
			break
	ok(own_first and seen_own, "Retain's %d drawn cards show first, with 'Energy %d'" % [draw.count, left])
	SettingsState.anim_time = 0.0
	await _wait(1.5)
	await _close()
