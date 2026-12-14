class_name YourBoxRules
extends RefCounted
## THEY ATTACK IN YOUR BOX: their moves, your blocks, tackles and lunges, and their shot.
## Part of the match rules, in its own file to keep match_rules.gd short. Every function is
## given the match as m: m.quality is their chance, m.their_moves their plan, and so on.
## The match's numbers all live in MatchRules; this file holds the rules and dials for this box.

const THEIR_CHANCE_DECK := [20, 30, 30, 40, 40, 50]   ## was 30-70: with their moves on top, too many went over 70 (always a goal)
const OUR_KEEPER_DECK := [20, 30, 30, 40, 40, 50, 50, 60, 70]
const MIN_THEIR_CHANCE := 10   ## you can never block a chance down to nothing (was 30)

## They pass / dribble / cross until the chance is good enough for them, then shoot. You always see
## the next move. Block is safe but only lowers the chance; a challenge can end the attack, but if
## it fails you're beaten. Their attack rating sets their style: weak attacks shoot early and lose
## the ball more; strong attacks are patient and keep it.
const THEIR_MOVE_GAINS := {"pass": 15, "dribble": 20, "cross": 25}   ## × their attack rating
const THEIR_MAX_MOVES := 3   ## the most moves they make before shooting anyway
## They shoot once their chance reaches this (their next move shows "SHOT"). Block it back below
## and they have to build again...
const THEIR_SHOOT_AT := 60
## ...moved by their attack rating: + (rating − 1) × this. 50 → Very Low 50, Medium 60, Very High 70.
const THEIR_SHOOT_AT_STRETCH := 50.0
## Risk (%) that each of their moves goes wrong and you win the ball (yours in their box: BOX_RISK)...
const THEIR_MOVE_RISK := {"pass": 5, "dribble": 10, "cross": 15}
## ...times 1 − (rating − 1) × this. 3.0 → Very Low ×1.6, Medium ×1.0, Very High ×0.4.
const THEIR_RISK_STRETCH := 3.0
const TACKLE_BOX_BASE := 0       ## Tackle: success % = (this + the card's power) ÷ their strength (was 20)
const LUNGE_CHANCE := 15         ## a desperate lunge (the Lunge button): success % ÷ their strength (was 25)
## "Their strength" in your box = their attack rating × the league level, so challenges get harder as
## the run goes on (like their keeper in their box). 0 = ignore the level, 1 = full.
const TACKLE_LEVEL_STRETCH := 1.0
const LUNGE_COST := 1            ## energy for a lunge; it also throws a RANDOM non-defending card away
const TACKLE_REPEAT := 15        ## −this % for every challenge already tried in this attack
const TACKLE_FOUL_SHARE := 30    ## % of failed tackles that are fouls (a penalty) (was 25)
const LUNGE_FOUL_SHARE := 40     ## % of failed lunges that are fouls
const BEATEN_BONUS := 10         ## failed challenge: their next move happens straight away, +this
const TRACK_BACK_BOX_SCALE := 0.5  ## Track Back in your box lowers the chance by half its power
## Swarm wins the ball outright, but only with this many other defending cards in your hand,
## or this many of the players on the pitch in defence (the bench doesn't count; a sub on does).
const SWARM_NEEDS := 2

# ---------- Questions ----------

## Their next move in your box ({} if they're not in your box).
static func next_move(m: MatchRules) -> Dictionary:
	return move_at(m, m.quality)

## What their next move would be if the chance were q: the shot once q reaches their_shoot_at(),
## otherwise the next move in their plan. (The answer rows ask "what if I block it to 40?")
static func move_at(m: MatchRules, q: int) -> Dictionary:
	if not m.in_our_box() or m.their_moves.is_empty():
		return {}
	if q >= their_shoot_at(m):
		return {"kind": "shot", "gain": 0}
	return m.their_moves[0]

## The chance they're happy to shoot from: better attacks are more patient.
static func their_shoot_at(m: MatchRules) -> int:
	return THEIR_SHOOT_AT + roundi((m.their_attack - 1.0) * THEIR_SHOOT_AT_STRETCH)

## % chance their pass / dribble / cross goes wrong and you win the ball: better attacks lose it less.
static func their_move_risk(m: MatchRules, kind: String) -> int:
	if not THEIR_MOVE_RISK.has(kind):
		return 0
	var factor := 1.0 - (m.their_attack - 1.0) * THEIR_RISK_STRETCH
	return clampi(roundi(THEIR_MOVE_RISK[kind] * factor), 0, 100)

## How hard their attackers are to tackle in your box: their attack rating × the league level.
static func _box_strength(m: MatchRules) -> float:
	return m.their_attack * (1.0 + (m.level - 1.0) * TACKLE_LEVEL_STRETCH)

## % chance a Tackle card wins the ball in your box.
static func tackle_chance(m: MatchRules, card: ActionCard) -> int:
	return clampi(roundi((TACKLE_BOX_BASE + m.power_of(card)) / _box_strength(m)) - TACKLE_REPEAT * m.tackles_tried, 5, 90)

## % chance a desperate lunge (the Lunge button) wins the ball in your box.
static func lunge_chance(m: MatchRules) -> int:
	return clampi(roundi(LUNGE_CHANCE / _box_strength(m)) - TACKLE_REPEAT * m.tackles_tried, 5, 90)

## % chance a lunge ends in a foul (a penalty to them): the failures, times LUNGE_FOUL_SHARE.
static func lunge_foul_chance(m: MatchRules) -> int:
	return roundi((100 - lunge_chance(m)) * LUNGE_FOUL_SHARE / 100.0)

## True if this card could be thrown away by a lunge (anything that isn't a defending card).
static func is_lunge(m: MatchRules, card: ActionCard) -> bool:
	return m.in_our_box() and card.tag not in ["block", "tackle", "track_back", "lump_clear", "retain", "overlap", "swarm"]

## Can Swarm be played? SWARM_NEEDS other defending cards in your hand (Swarm itself doesn't
## count), or SWARM_NEEDS players in defence on the pitch right now (a boss's victims don't count).
static func swarm_ready() -> bool:
	var defending_cards := DeckState.hand.filter(func(c): return c.card_type == "defending").size() - 1
	var defenders := RunState.active_players().filter(func(p): return p.line() == "defence").size()
	return defending_cards >= SWARM_NEEDS or defenders >= SWARM_NEEDS

## Can you lunge now? (In your box, someone back, the energy, and a card to throw away.)
static func can_lunge(m: MatchRules) -> bool:
	return m.in_our_box() and not m.match_over and not m.nobody_back() and m.energy >= LUNGE_COST \
			and DeckState.hand.any(func(c): return is_lunge(m, c))

## % chance their shot goes in from the chance they have now...
static func their_goal_odds(m: MatchRules) -> int:
	return m._odds_to_beat(their_shot_chance(m, m.quality), m.our_keeper_pile, OUR_KEEPER_DECK)

## ...and from any chance (your box view shows "after their cross: 50 · 56%").
static func their_goal_odds_at(m: MatchRules, q: int) -> int:
	return m._odds_to_beat(their_shot_chance(m, q), m.our_keeper_pile, OUR_KEEPER_DECK)

## Their chance as it counts when they actually shoot (bosses and your staff can change it).
## include_staff = false leaves your staff out: used to see whether they made the save.
static func their_shot_chance(m: MatchRules, q: int, include_staff: bool = true) -> int:
	var mult := 1.0
	var bonus := 0
	for e in StackingRules.active_effects(m):
		if not include_staff and e != m.boss:
			continue
		mult *= e.their_shot_multiplier(m)
		bonus += e.their_shot_bonus(m)
	return maxi(0, roundi(q * mult) + bonus)

## Your staff who make their shots worse right now (The Cat...).
static func shot_helpers(m: MatchRules) -> Array:
	return StackingRules.staff_where(m, func(a): return a.their_shot_bonus(m) < 0 \
			or a.their_shot_multiplier(m) < 1.0)

# ---------- What happens ----------

## They're in your box: draw their starting chance and plan their attack.
static func set_their_chance(m: MatchRules) -> void:
	m.attack_number += 1
	m.quality = m._draw_from(m.their_chance_pile, THEIR_CHANCE_DECK)
	plan_attack(m)

## Their attack in your box: up to THEIR_MAX_MOVES moves, then a shot (they shoot sooner once the
## chance reaches their_shoot_at()). Nobody back: straight to the shot.
static func plan_attack(m: MatchRules) -> void:
	m.their_moves.clear()
	m.tackles_tried = 0
	if not m.nobody_back():
		for i in THEIR_MAX_MOVES:
			var kind: String = THEIR_MOVE_GAINS.keys().pick_random()
			m.their_moves.append({"kind": kind, "gain": roundi(THEIR_MOVE_GAINS[kind] * m.their_attack)})
	m.their_moves.append({"kind": "shot", "gain": 0})

static func defend_in_box(m: MatchRules, card: ActionCard, events: Array) -> void:
	match card.tag:
		"block", "track_back":
			var power := m.power_of(card)
			if card.tag == "track_back":
				power = roundi(power * TRACK_BACK_BOX_SCALE)
			m.next_bonus = 0
			m.quality = max(MIN_THEIR_CHANCE, m.quality - power)
			events.append({"type": "blocked", "card": card.display_name, "quality": m.quality})
		"tackle":
			box_challenge(m, card, tackle_chance(m, card), TACKLE_FOUL_SHARE, false, events)
		"swarm":
			m.next_bonus = 0
			events.append({"type": "swarmed", "card": card.display_name})
			m._win_ball(events,true)

## A tackle or a lunge in your box: win the ball, or be beaten (sometimes a foul: penalty).
static func box_challenge(m: MatchRules, card: ActionCard, chance: int, foul_share: int, is_lunge_challenge: bool, events: Array) -> void:
	m.next_bonus = 0
	m.tackles_tried += 1
	events.append({"type": "challenge", "card": card.display_name, "chance": chance, "lunge": is_lunge_challenge})
	if randi_range(1, 100) <= chance:
		events.append({"type": "challenge_won"})
		m._win_ball(events, true)
		return
	if randi_range(1, 100) <= foul_share:
		events.append({"type": "foul"})
		PenaltyRules.their_penalty(m, events)
		return
	m.quality += BEATEN_BONUS
	events.append({"type": "beaten", "bonus": BEATEN_BONUS})
	their_move(m, events)

## They make their next move in your box: a pass / dribble / cross raises the chance (or goes
## wrong, and it's your ball), or they shoot.
static func their_move(m: MatchRules, events: Array) -> void:
	if m.their_moves.is_empty():
		plan_attack(m)   ## safety net: never stuck without a plan
	var move := next_move(m)
	m.their_moves.pop_front()
	if move["kind"] == "shot":
		their_shot(m, events)
		return
	if randi_range(1, 100) <= their_move_risk(m, move["kind"]):
		events.append({"type": "their_move_lost", "kind": move["kind"]})
		m._win_ball(events)
		return
	m.quality += move["gain"]
	events.append({"type": "their_move", "kind": move["kind"], "gain": move["gain"], "quality": m.quality})

static func their_shot(m: MatchRules, events: Array) -> void:
	var save: int = m._draw_from(m.our_keeper_pile, OUR_KEEPER_DECK)
	events.append({"type": "their_shot", "quality": m.quality, "save": save})
	if their_shot_chance(m, m.quality) > save:
		m._concede(events)
	else:
		## Saved. Would it have gone in without your staff? Then they made the difference.
		var helped := their_shot_chance(m, m.quality, false) > save
		events.append({"type": "our_save", "helpers": shot_helpers(m) if helped else []})
		m._win_ball(events)
