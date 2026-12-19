## What the cards DO, one test per card / effect. Numbers come from the card files (so tuning a
## cost or a count doesn't break a test): only a change in behaviour does.
extends "res://tests/test_case.gd"

func test_zero_energy() -> void:
	var m := fresh(2, true, 0)
	var retain := card("starting_cards/retain_possession")
	var sp := card("starting_cards/short_pass")
	DeckState.hand = [retain, sp]
	ok(not m.can_afford(retain), "at 0 energy even a 0-cost card can't be played")
	DeckState.free_cards.append(sp)
	ok(m.can_afford(sp), "...except attacking with the card One-Two made free")
	m.has_ball = false
	ok(not m.can_afford(sp), "defending at 0: nothing, free or not")

func test_retain() -> void:
	var retain := card("starting_cards/retain_possession")
	var gain := retain.effect(GainEnergy) as GainEnergy
	var draw := retain.effect(DrawCards) as DrawCards
	if not ok(gain != null and draw != null, "Retain has GainEnergy and DrawCards"):
		return
	var m := fresh(2, true, 3, true)
	var sp := card("starting_cards/short_pass")
	DeckState.hand = [retain]
	DeckState.draw_pile = [sp, sp, sp, sp, sp]
	var events := m.play(retain)
	ok(m.energy == 3 - retain.energy_cost + gain.amount, "energy 3 - %d + %d" % [retain.energy_cost, gain.amount])
	ok(DeckState.hand.size() == draw.count, "drew %d" % draw.count)
	var line := events.filter(func(e): return e["type"] == "boost")
	ok(line.size() == 1, "one commentary line for energy and draws")

func test_dribble_draws() -> void:
	var dr := card("starting_cards/dribble")
	var draw := dr.effect(DrawCards) as DrawCards
	if not ok(draw != null, "Dribble has DrawCards"):
		return
	var m := fresh(2, true, 5, true)
	var sp := card("starting_cards/short_pass")
	DeckState.hand = [dr, sp]
	DeckState.draw_pile = [sp, sp, sp]
	m.play(dr)
	ok(DeckState.hand.size() == 1 + draw.count, "Dribble draws %d" % draw.count)

func test_one_two_free_card() -> void:
	var ot := card("cards_to_buy/one_two")
	var draw := ot.effect(DrawCards) as DrawCards
	if not ok(draw != null and draw.free_until_played, "One-Two has DrawCards, Free Until Played"):
		return
	var m := fresh(2, true, 5, true)
	var tk := card("starting_cards/tackle")
	var sp := card("starting_cards/short_pass")
	DeckState.hand = [ot, sp]
	DeckState.draw_pile = [tk]
	m.play(ot)
	ok(DeckState.hand.has(tk) and DeckState.free_cards.has(tk), "drew a card that's free")
	ok(m.cost_of(tk) == 0, "free card costs 0")

func test_needs_players() -> void:
	for path in ["2nd upgrades/swarm", "starting_card_upgrades/double_up"]:
		var c := card(path)
		var needs: NeedsPlayers = null
		for cond in c.conditions:
			if cond is NeedsPlayers:
				needs = cond
		if not ok(needs != null, "%s has NeedsPlayers" % c.display_name):
			continue
		var m := fresh(0, false)
		RunState.picked = []                       ## nobody on the pitch: only cards can count
		var type := c.card_type if needs.card_type == "same" else needs.card_type
		var other := card("starting_cards/tackle") if type == "defending" else card("starting_cards/short_pass")
		DeckState.hand = [c]
		ok(not m.conditions_met(c), "%s: not met with nothing else" % c.display_name)
		ok(m.why_not_here(c) != "" or c.play_zones & 1 == 0, "%s says why" % c.display_name)
		for i in needs.count:
			DeckState.hand.append(other)
		ok(m.conditions_met(c), "%s: met with %d other %s cards" % [c.display_name, needs.count, type])

func test_tactical_foul() -> void:
	var tf := card("cards_to_buy/tactical_foul")
	var take := tf.effect(TakeFromDiscard) as TakeFromDiscard
	if not ok(take != null, "Tactical Foul has TakeFromDiscard"):
		return
	var sp := card("starting_cards/short_pass")
	var sh := card("starting_cards/shoot")
	var tk := card("starting_cards/tackle")
	var bl := card("starting_cards/block")
	var m := fresh(2, false, 5)
	DeckState.hand = [tf]
	ok(not m.can_play_here(tf), "greyed out with an empty discard pile")
	ok(m.why_not_here(tf) != "", "says why")
	DeckState.discard_pile = [bl, sp, tk, sh]          ## newest last
	ok(m.can_play_here(tf), "playable once there's something to take back")
	m.play(tf)
	var want := [bl, sp, tk, sh].slice(4 - take.count) if take.card_type == "any" else []
	if take.card_type == "any":
		ok(DeckState.hand.size() == take.count and want.all(func(c): return DeckState.hand.has(c)), "took the newest %d: %s" % [take.count, names(DeckState.hand)])
	ok(DeckState.discard_pile.has(tf) and not DeckState.hand.has(tf), "never takes itself back")
	ok(DeckState.recalled_since_shown == DeckState.hand.size(), "they fly in from the discard pile")
	var plus := tf.upgrades_to
	if plus != null and plus.effect(TakeFromDiscard) != null:
		var ptake := plus.effect(TakeFromDiscard) as TakeFromDiscard
		m = fresh(2, false, 5)
		DeckState.hand = [plus]
		DeckState.discard_pile = [tk, sp, bl, sh, sp]
		m.play(plus)
		ok(DeckState.hand.all(func(c): return ptake.card_type == "any" or c.card_type == ptake.card_type),
				"%s takes only %s cards: %s" % [plus.display_name, ptake.card_type, names(DeckState.hand)])

func test_square_ball() -> void:
	var sq := card("cards_to_buy/square_ball")
	var swap := sq.effect(SwapCards) as SwapCards
	if not ok(swap != null, "Square ball has SwapCards"):
		return
	var sp := card("starting_cards/short_pass")
	var tk := card("starting_cards/tackle")
	var bl := card("starting_cards/block")
	var dr := card("starting_cards/dribble")
	var m := fresh(2, true, 5, true)
	DeckState.hand = [sq]
	ok(not m.can_play_here(sq), "greyed out when it's your only card")
	DeckState.hand = [sq, tk, bl, sp]
	DeckState.draw_pile = [dr, dr, dr, dr]
	var picks := [tk, bl, sp].slice(0, swap.up_to + 1)       ## one more than allowed
	m.play(sq, picks)
	ok(DeckState.hand.size() == 3 and DeckState.discard_pile.size() == swap.up_to + 1, "swapped %d (an extra pick is ignored)" % swap.up_to)
	m = fresh(2, true, 5, true)
	DeckState.hand = [sq, sp, dr]
	m.play(sq, [])
	ok(DeckState.hand == [sp, dr], "picking none keeps the hand")

func test_check_back() -> void:
	var cb := card("cards_to_buy/check_back")
	var back := cb.effect(GoBack) as GoBack
	if not ok(back != null, "Check back has GoBack"):
		return
	var gain := cb.effect(GainEnergy) as GainEnergy
	var draw := cb.effect(DrawCards) as DrawCards
	var sp := card("starting_cards/short_pass")
	var m := fresh(3, true, 5, true)
	m.build = 20
	DeckState.hand = [cb, sp]
	DeckState.draw_pile = [sp, sp, sp, sp, sp]
	m.play(cb)
	ok(m.zone == 3 - back.zones, "back %d zone(s)" % back.zones)
	ok(m.build == 0, "build-up starts empty")
	if gain != null:
		ok(m.energy == 5 - cb.energy_cost + gain.amount, "energy 5 - %d + %d" % [cb.energy_cost, gain.amount])
	if draw != null:
		ok(DeckState.hand.size() == 1 + draw.count, "drew %d" % draw.count)
	m = fresh(0, true, 5)
	DeckState.hand = [cb, sp]
	ok(not m.can_play_here(cb), "can't go back from your own box")
	m = fresh(2, false, 5)
	DeckState.hand = [cb]
	ok(not m.can_play_here(cb), "not while defending (no free energy and cards)")

func test_time_wasting() -> void:
	var tw := card("cards_to_buy/time_wasting")
	var longer := tw.effect(TakesLonger) as TakesLonger
	if not ok(longer != null, "Time wasting has TakesLonger"):
		return
	var sp := card("starting_cards/short_pass")
	var m := fresh(2, true, 5, true)
	DeckState.hand = [tw, sp]
	var per := ClockRules.minutes_per_action(m)
	var before := m.minute
	m.play(tw)
	ok(m.minute - before == roundi(per * longer.times), "used %d minutes (normal %d)" % [m.minute - before, per])
	ok(m.has_ball, "still your ball")

func test_gegenpress() -> void:
	var gp := card("cards_to_buy/gegenpress")
	var boost := gp.effect(BoostCards) as BoostCards
	if not ok(gp.effect(WinBall) != null and boost != null, "Gegenpress has WinBall and BoostCards"):
		return
	var sp := card("starting_cards/short_pass")
	var tk := card("starting_cards/tackle")
	## Lose the ball for real: a pass that falls short with your last energy.
	var m := fresh(2, true, sp.energy_cost, true)
	DeckState.hand = [sp]
	DeckState.draw_pile = [tk, tk, tk, tk]
	m.play(sp)
	ok(not m.has_ball and m.just_lost_ball, "losing the ball opens the window")
	DeckState.hand = [gp, sp]
	m.energy = 5
	ok(m.can_play_here(gp), "playable straight after losing it")
	var zone := m.zone
	m.play(gp)
	ok(m.has_ball and m.zone == zone, "won it back where it was")
	ok(m.possession_boost == boost.percent, "+%d%% on" % boost.percent)
	ok(m.power_of(sp) > sp.base_value, "cards play stronger (%d vs %d)" % [m.power_of(sp), sp.base_value])
	m._turnover([])
	ok(m.possession_boost == 0, "boost ends when you lose the ball")
	m = fresh(2, false, 5)
	m.just_lost_ball = true
	DeckState.hand = [gp, sp]
	m.let_them_through()
	ok(not m.can_play_here(gp), "not after letting them through")
	m = fresh(4, true, 5)
	DeckState.hand = [gp, sp]
	m._score_goal([])
	ok(not m.has_ball and not m.can_play_here(gp), "not at their kick-off")

func test_keep_ball() -> void:
	var kb := card("cards_to_buy/keep_ball")
	var back := kb.effect(ReturnCards) as ReturnCards
	if not ok(back != null, "Keep ball has ReturnCards"):
		return
	var sp := card("starting_cards/short_pass")
	var sh := card("starting_cards/shoot")
	var tk := card("starting_cards/tackle")
	var m := fresh(2, true, 20, true)
	DeckState.hand = [kb, sp, sh]
	DeckState.draw_pile = [tk, tk, tk, tk]
	m.play(kb)
	ok(m.keep_left == back.count, "%d %s cards will come back" % [back.count, back.card_type])
	var returned := 0
	for i in back.count + 1:
		if sp.card_type != back.card_type:
			break
		m.play(sp)
		if DeckState.hand.has(sp):
			returned += 1
	ok(returned == back.count, "%s came back %d times, then went to the discard pile" % [sp.display_name, returned])
	m = fresh(2, true, 20, true)
	DeckState.hand = [kb, sp, sp]
	m.play(kb)
	m._turnover([])
	ok(m.keep_left == 0, "ends when you lose the ball")
