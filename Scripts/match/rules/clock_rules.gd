class_name ClockRules
extends RefCounted
## THE CLOCK: minutes per action, stoppage time and full time. Part of the match rules, in its
## own file to keep match_rules.gd short. Every function is given the match as m.
## (MATCH_LENGTH stays in MatchRules: the scoreboard and the commentary use it too.)

const MINUTES_PER_ACTION := 3
## Each substitution adds this much added time at the end of the match (normal play, for both teams).
const SUB_ADDED_TIME := 3
## STOPPAGE TIME: if you have the ball at full time and can shoot (in their box, or a Long Shot in
## their half), you get one last shot. A rebound from it, or a penalty you'd just won, is still
## played, but the whistle always goes by full time + STOPPAGE_MAX (96' with no subs).
## Full time = MATCH_LENGTH + added time for subs (m.full_time()).
## The same for them: if they're in your box at full time, their attack is cut to just the shot,
## you get ONE action to stop it, then they shoot.
const STOPPAGE_MAX := 6

## Minutes each action takes: normal (or a boss's), times every multiplier (Time Twister).
static func minutes_per_action(m: MatchRules) -> int:
	var minutes := MINUTES_PER_ACTION
	var mult := 1.0
	for e in StackingRules.active_effects(m):
		if e.minutes_per_action(m) > 0:
			minutes = e.minutes_per_action(m)
		mult *= e.minutes_multiplier(m)
	return maxi(1, roundi(minutes * mult))

## Every action uses up time. At full time, the match is over. `drew`: cards the card just played
## drew (from MatchRules.play()), passed on if you then lose the ball.
static func tick_clock(m: MatchRules, events: Array, drew := 0) -> void:
	m.minute += minutes_per_action(m) + m._extra_minutes
	m._extra_minutes = 0
	events.append({"type": "clock", "minute": m.minute})   ## the clock moves on: what follows happens at the new minute
	StackingRules.announce_abilities(m, events)
	if m.minute >= m.full_time() and m.stoppage and m.in_our_box():
		YourBoxRules.their_move(m, events)    ## their last shot: you've had your one action to stop it
	if m.minute >= m.full_time():
		if _play_on(m):
			if not m.stoppage:
				m.stoppage = true
				events.append({"type": "stoppage", "theirs": not m.has_ball})
				if not m.has_ball:
					m.their_moves = [{"kind": "shot", "gain": 0}]   ## no time to build: straight to the shot
			return             ## play on: the last shot (or its rebound, or a penalty)
		m.minute = mini(m.minute, m.full_time() + STOPPAGE_MAX) if m.stoppage else m.full_time()
		m.match_over = true
		events.append({"type": "full_time"})
		return
	m._recheck_press(events)   ## an ability may have just changed the press you're facing
	m._check_out_of_energy(events, drew)   ## ...or switched your cards off (Park the Bus): nothing playable = lose it

## Full time has come: does play go on? Only for one last shot (see STOPPAGE_MAX).
static func _play_on(m: MatchRules) -> bool:
	if m.minute >= m.full_time() + STOPPAGE_MAX:
		return false
	if not m.has_ball:
		return m.in_our_box() and not m.stoppage   ## their last shot, if they're in your box
	if m.penalty or m.rebound:
		return true                  ## a penalty or a rebound is always played
	if m.stoppage:
		return false                 ## you've had your last shot
	if m.in_their_box():
		return m.energy >= TheirBoxRules.SHOT_COST   ## the Shoot button
	return DeckState.hand.any(func(c): return c.tag == "long_shot" \
			and m.cost_of(c) <= m.energy and m.can_play_here(c))
