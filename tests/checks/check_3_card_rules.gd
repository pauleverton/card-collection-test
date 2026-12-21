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
	## Paul, 21 Dec: only when you lose possession. Their goal kick and a boss's kick-off aren't.
	var ls := card("cards_to_buy/long_shot")
	var missed := false
	for i in 50:
		m = fresh(3, true, 10)
		DeckState.hand = [ls, gp]
		var evs := m.play(ls)
		if evs.any(func(e): return e["type"] == "long_shot_miss"):
			missed = true
			ok(not m.has_ball and not m.just_lost_ball, "no Gegenpress window after their goal kick (your long shot missed)")
			break
	ok(missed, "a long shot missed within 50 tries")
	var kicks := EffectRules.new()
	kicks.they_take_every_kick_off = true
	m = fresh(2, false, 5)
	m.boss = kicks
	DeckState.hand = [gp, sp]
	m._concede([])
	ok(not m.has_ball and not m.can_play_here(gp), "not after a boss takes the kick-off")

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

func test_intercept() -> void:
	var ic := card("cards_to_buy/intercept")
	if not ok(ic.effect(WinBall) != null and ic.conditions.any(func(c): return c is TheyJustArrived),
			"Intercept has WinBall and TheyJustArrived"):
		return
	var tk := card("starting_cards/tackle")
	var sp := card("starting_cards/short_pass")
	## They move from midfield into your half: Intercept wins it there.
	var m := fresh(2, false, 5)
	DeckState.hand = [ic, tk]
	DeckState.draw_pile = [sp, sp, sp, sp]      ## something to attack with, or it's cleared
	ok(not m.can_play_here(ic), "not before they've moved in")
	m.let_them_through()
	ok(m.zone == 1 and m.can_play_here(ic), "playable as they move into your half")
	m.play(ic)
	ok(m.has_ball and m.zone == 1, "won it in your half")
	## Once you've done something in the zone, it's too late.
	m = fresh(2, false, 5)
	DeckState.hand = [ic, tk]
	m.let_them_through()
	m.play(tk)
	ok(m.has_ball or not m.can_play_here(ic), "not after another card in that zone")
	## Into your box: same.
	m = fresh(1, false, 5)
	DeckState.hand = [ic, tk]
	DeckState.draw_pile = [sp, sp, sp, sp]
	m.let_them_through()
	ok(m.zone == 0 and m.can_play_here(ic), "playable as they move into your box")
	m.play(ic)
	ok(m.has_ball, "won it in your box")
	## Not where they won it off you, and not in midfield (Play Zones).
	m = fresh(1, false, 5)
	m._start_their_possession([], true)
	DeckState.hand = [ic, tk]
	ok(not m.can_play_here(ic), "not where they won the ball off you")
	m = fresh(3, false, 5)
	DeckState.hand = [ic, tk]
	m.let_them_through()
	ok(m.zone == 2 and not m.can_play_here(ic), "not in midfield")

func test_last_ditch_tackle() -> void:
	var ld := card("cards_to_buy/last_ditch_tackle")
	var throw := ld.effect(ThrowAwayCards) as ThrowAwayCards
	if not ok(throw != null and ld.effect(WinBall) != null, "Last ditch tackle has ThrowAwayCards and WinBall"):
		return
	var sp := card("starting_cards/short_pass")
	var bl := card("starting_cards/block")
	var tk := card("starting_cards/tackle")
	## One card short of what it throws away: can't be played.
	var m := fresh(0, false, 5)
	m._start_their_possession([], true)
	var hand := [ld, bl]
	for i in throw.count - 1:
		hand.append(sp)
	DeckState.hand = hand
	ok(not m.can_play_here(ld), "needs %d %s cards (has %d)" % [throw.count, throw.throw_away_cards_used_when, throw.count - 1])
	ok(m.why_not_here(ld) != "", "and says why")
	## Enough of them, plus one spare: exactly Count go, the defending card stays.
	m = fresh(0, false, 5)
	m._start_their_possession([], true)
	DeckState.draw_pile = [tk, tk, tk, tk]
	hand = [ld, bl]
	for i in throw.count + 1:
		hand.append(sp)
	DeckState.hand = hand
	ok(m.can_play_here(ld), "playable with %d %s cards" % [throw.count + 1, throw.throw_away_cards_used_when])
	var events := m.play(ld)
	var gone := DeckState.discard_pile.filter(func(c): return c == sp).size()
	ok(gone == throw.count, "%d thrown away (%d)" % [throw.count, gone])
	ok(DeckState.hand.has(bl), "the defending card is kept")
	ok(m.has_ball, "won the ball")
	ok(events.any(func(e): return e["type"] == "thrown_away"), "commentary event")

## Paul, 21 Dec: a utility card that only helps if you play another card after it (Keep ball,
## Draw a foul) is greyed out when attacking with nothing to follow it, so you keep it instead
## of wasting it. Cards that do something on their own (Retain draws, Time wasting) stay playable.
func test_utility_needs_a_next_card() -> void:
	var kb := card("cards_to_buy/keep_ball")
	var df := card("cards_to_buy/draw_foul")
	var tw := card("cards_to_buy/time_wasting")
	var rt := card("starting_cards/retain_possession")
	var sp := card("starting_cards/short_pass")
	var tb := card("starting_cards/through_ball")
	var m := fresh(2, true, 5, true)
	DeckState.hand = [kb]
	ok(not m.can_play_here(kb), "Keep ball alone: greyed out")
	ok(m.why_not_here(kb) != "", "and says why")
	DeckState.hand = [kb, kb]
	ok(not m.can_play_here(kb), "two Keep balls only: still greyed out")
	DeckState.hand = [kb, sp]
	ok(m.can_play_here(kb), "Keep ball with a Short pass to follow: playable")
	m.energy = m.cost_of(kb)
	ok(not m.can_play_here(kb), "but not with only its own cost in energy (nothing left for the pass)")
	## Draw a foul's energy counts: it can pay for the card after it.
	var gain := 0
	for e in df.effects:
		gain += e.energy_given()
	m.energy = maxi(1, tb.energy_cost - gain + m.cost_of(df))   ## not enough for it without the gain
	DeckState.hand = [df, tb]
	ok(m.energy - m.cost_of(df) < tb.energy_cost and m.can_play_here(df),
			"Draw a foul's +%d pays for %s (energy %d)" % [gain, tb.display_name, m.energy])
	DeckState.hand = [df]
	m.energy = 5
	ok(not m.can_play_here(df), "Draw a foul alone: greyed out")
	DeckState.hand = [tw]
	ok(m.can_play_here(tw), "Time wasting alone: playable (the time is the point)")
	DeckState.hand = [rt]
	DeckState.draw_pile = [sp, sp, sp]
	ok(m.can_play_here(rt), "Retain alone: playable (its draw might find a move)")
	## The pass falls short and only Keep ball is left: you lose the ball but keep the card.
	m = fresh(2, true, 5, true)
	DeckState.hand = [sp, kb]
	m.play(sp)
	ok(not m.has_ball and DeckState.hand.has(kb), "lose the ball with Keep ball still in your hand")

## When you lose the ball after a card, the rules say what you were left with: the energy, and
## how many cards that card drew (the match screen shows them before the ball goes).
func test_turnover_reports_what_you_were_left_with() -> void:
	var retain := card("starting_cards/retain_possession")
	var gain := retain.effect(GainEnergy) as GainEnergy
	var draw := retain.effect(DrawCards) as DrawCards
	var sw := card("cards_to_buy/switch")
	var sp := card("starting_cards/short_pass")
	var tk := card("starting_cards/tackle")
	if not ok(gain != null and draw != null, "Retain has GainEnergy and DrawCards"):
		return
	## Retain as your last card, drawing only Tackles: nothing to play, so you lose it.
	var m := fresh(2, true, retain.energy_cost + 1, true)    ## (at 0 energy nothing can be played)
	DeckState.hand = [retain]
	DeckState.draw_pile = [tk, tk, tk, tk, tk]
	var lost := m.play(retain).filter(func(e): return e["type"] == "turnover")
	if ok(lost.size() == 1, "Retain then nothing playable: lost the ball"):
		var left := mini(1 + gain.amount, StackingRules.max_energy(m))
		ok(lost[0]["drew"] == draw.count, "turnover says Retain drew %d (said %d)" % [draw.count, lost[0]["drew"]])
		ok(lost[0]["energy_left"] == left, "turnover says %d energy left (said %d)" % [left, lost[0]["energy_left"]])
	## A boss caps your energy: the turnover reports the capped number.
	var cap := EffectRules.new()
	cap.max_energy_limit = 1
	m = fresh(2, true, retain.energy_cost + 1, true)
	m.boss = cap
	DeckState.hand = [retain]
	DeckState.draw_pile = [tk, tk, tk, tk, tk]
	lost = m.play(retain).filter(func(e): return e["type"] == "turnover")
	if ok(lost.size() == 1, "Retain under an energy cap of 1: lost the ball"):
		ok(lost[0]["energy_left"] == 1, "turnover says 1 energy left under the cap (said %d)" % lost[0]["energy_left"])
	## Lost at the clock step (an ability switches your last card off as the minutes tick on):
	## still reports Retain's draw.
	var ban := EffectRules.new()
	ban.banned_tag = sp.tag
	m = fresh(2, true, 5, true)
	ban.active_from_minute = m.minute + 1
	var manager := StaffCard.new()        ## a made-up manager whose ban starts at the next minute
	manager.role = "management"
	manager.abilities = [ban]
	RunState.squad.append(manager)
	DeckState.hand = [retain, sp]
	DeckState.draw_pile = [tk, tk, tk, tk, tk]
	var evs := m.play(retain)
	var tick := evs.find_custom(func(e): return e["type"] == "clock")
	lost = evs.filter(func(e): return e["type"] == "turnover")
	if ok(lost.size() == 1 and evs.find(lost[0]) > tick, "Short pass switched off at the clock: lost the ball then"):
		ok(lost[0]["drew"] == draw.count, "turnover at the clock says Retain drew %d (said %d)" % [draw.count, lost[0]["drew"]])
	RunState.squad.erase(manager)
	## Switch it up: the new hand counts as its draw.
	m = fresh(2, true, maxi(sw.energy_cost, 1), true)
	DeckState.hand = [sw, tk]
	DeckState.draw_pile = [tk, tk, tk, tk, tk]
	lost = m.play(sw).filter(func(e): return e["type"] == "turnover")
	if ok(lost.size() == 1, "Switch it up into a hand of Tackles: lost the ball"):
		ok(lost[0]["drew"] == 2, "turnover says Switch drew 2 (said %d)" % lost[0]["drew"])
	## A pass that falls short draws nothing.
	m = fresh(2, true, sp.energy_cost, true)
	DeckState.hand = [sp]
	DeckState.draw_pile = [tk, tk, tk, tk]
	lost = m.play(sp).filter(func(e): return e["type"] == "turnover")
	if ok(lost.size() == 1, "short pass with your last energy: lost the ball"):
		ok(lost[0]["drew"] == 0 and lost[0]["energy_left"] == 0, "turnover says 0 drawn, 0 energy left")
