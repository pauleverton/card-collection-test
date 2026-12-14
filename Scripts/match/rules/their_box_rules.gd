class_name TheirBoxRules
extends RefCounted
## YOU ATTACKING IN THEIR BOX: the risk of losing the ball, your shots, their keeper, rebounds.
## Part of the match rules, in its own file to keep match_rules.gd short. Every function is
## given the match as m: m.quality is the chance in the box, m.energy your energy, and so on.
## The match's numbers all live in MatchRules; this file holds the rules and dials for this box.

## Push your luck: every card you play in the box raises the chance but risks losing
## the ball. Only Shoot (the button or the card) can score.
const BOX_ENERGY := 3   ## the least energy you have on entering the box (you keep more if you have it)
const SHOT_COST := 1
## How much of a card's power goes into the chance in the box (1.0 = full power).
const BOX_GAIN_SCALE := 0.5
## Risk (%) of losing the ball with the FIRST card you play in the box...
const BOX_RISK := {"pass": 20, "dribble": 15, "cross": 25}
## ...plus this much for every card already played in this attack (defenders get back).
const BOX_RISK_STEP := 15
## Of the times you LOSE the ball in their box, this % are fouls instead: a penalty for you.
## Dribbles get fouled most. Tags not listed never win a penalty.
const BOX_FOUL_SHARE := {"pass": 10, "dribble": 35, "cross": 15}
## How much their defence rating moves the box risk. 1 + (rating − 1) × this:
## 2.0 → Very Low ×0.6, Medium ×1.0, Very High ×1.4. 0 = same against everyone.
const BOX_RISK_STRETCH := 2.0
const KEEPER_DECK := [20, 30, 30, 40, 40, 50, 50, 60, 70]
const BASIC_SHOT_ROLL_MAX := 40   ## every shot (button or card) adds a random 0 to this...
const BASIC_SHOT_ROLL_STEP := 10  ## ...in steps of this (0, 10, 20, 30, 40)
## When the keeper saves, this % of the time the ball falls for ONE more shot.
const REBOUND_CHANCE := 25
## The chance a rebound shot starts from.
const REBOUND_QUALITY := 30
## Their keeper gets better with the league level (strength ÷ BASE_STRENGTH) and their
## keeper rating, stretched like the box risk: 1 + (rating − 1) × this.
## 1.5 → Very Low ×0.7, Medium ×1.0, Very High ×1.3. 0 = keeper rating ignored.
const KEEPER_STRETCH := 1.5

## Cards that play like another kind of card in the box (same gain, risk and foul chance).
## Nutmeg is a free Dribble; One-Two is a pass (then draws a free card: MatchRules.play).
const PLAYS_AS := {"nutmeg": "dribble", "one_two": "pass"}

# ---------- Questions ----------

## The kind of card this tag counts as in the box (its own tag unless it's in PLAYS_AS).
static func box_tag(tag: String) -> String:
	return PLAYS_AS.get(tag, tag)

## Risk (%) of losing the ball if you play a card with this tag in their box now,
## scaled by their defence rating (see BOX_RISK_STRETCH).
static func box_risk(m: MatchRules, tag: String) -> int:
	tag = box_tag(tag)
	if not BOX_RISK.has(tag):
		return 0
	var factor := 1.0 + (m.their_defence - 1.0) * BOX_RISK_STRETCH
	return clampi(roundi((BOX_RISK[tag] + BOX_RISK_STEP * m.box_cards_played) * factor), 0, 100)

## Of box_risk(tag): the % chance it ends in a penalty for you (a foul) rather than losing it.
static func box_penalty_chance(m: MatchRules, tag: String) -> int:
	return roundi(box_risk(m, tag) * BOX_FOUL_SHARE.get(box_tag(tag), 0) / 100.0)

## Percentage chance YOUR shot of this quality beats their keeper.
static func goal_odds(m: MatchRules, shot_quality: int) -> int:
	if StackingRules.box_shot_always_scores(m):
		return 100
	var saves: Array = m.keeper_pile if not m.keeper_pile.is_empty() else KEEPER_DECK
	var beaten := 0
	for s in saves:
		if shot_quality > keeper_save(m, s):
			beaten += 1
	return roundi(100.0 * beaten / saves.size())

## A keeper card scaled to this opponent (KEEPER_DECK is the first match of a run, Medium keeper).
static func keeper_save(m: MatchRules, card: int) -> int:
	return roundi(card * m.keeper_scale)

## The random part of every shot (Shoot button and Shoot card). Doesn't scale with the league.
static func shot_roll() -> int:
	return randi_range(0, BASIC_SHOT_ROLL_MAX / BASIC_SHOT_ROLL_STEP) * BASIC_SHOT_ROLL_STEP

## Average chance of scoring with the Shoot button from a chance of q, across every roll.
static func basic_shot_odds_at(m: MatchRules, q: int) -> int:
	var total := 0
	for roll in range(0, BASIC_SHOT_ROLL_MAX + 1, BASIC_SHOT_ROLL_STEP):
		total += goal_odds(m, q + roll)
	return roundi(float(total) / (BASIC_SHOT_ROLL_MAX / BASIC_SHOT_ROLL_STEP + 1))

## What this card adds to your chance in the box (its full power × BOX_GAIN_SCALE).
static func box_gain(m: MatchRules, card: ActionCard) -> int:
	return roundi(m.power_of(card) * BOX_GAIN_SCALE)

## Chance (%) of a rebound after a save: abilities (Rebound King) add to it, then luck multiplies.
static func rebound_chance(m: MatchRules, include_staff_luck: bool = true) -> int:
	var total := REBOUND_CHANCE
	for a in StackingRules.active_effects(m):
		total += a.rebound_bonus(m)
	return clampi(roundi(total * StackingRules.luck(m, include_staff_luck)), 0, 100)

# ---------- What happens ----------

static func enter_box(m: MatchRules, start_quality: int, events: Array) -> void:
	m.energy = maxi(m.energy, BOX_ENERGY)   ## never lose energy entering the box; at least BOX_ENERGY
	m.quality = start_quality
	m.box_cards_played = 0
	m.rebound = false
	m.penalty = false
	events.append({"type": "in_the_box", "quality": m.quality})

static func play_in_box(m: MatchRules, card: ActionCard, events: Array) -> void:
	match box_tag(card.tag):
		"pass", "dribble", "cross":
			var risk := box_risk(m, card.tag)
			var gain := box_gain(m, card)    ## worked out before next_bonus is used up
			m.next_bonus = 0
			m.box_cards_played += 1
			if randi_range(1, 100) <= risk:
				if randi_range(1, 100) <= BOX_FOUL_SHARE.get(box_tag(card.tag), 0):
					## Brought down: a penalty, taken with the penalty button (take_penalty).
					m.penalty = true
					events.append({"type": "box_fouled", "card": card.display_name})
					return
				events.append({"type": "box_lost", "card": card.display_name, "risk": risk})
				m._turnover(events)
				return
			m.quality += gain
			events.append({"type": "quality", "card": card.display_name, "gain": gain, "quality": m.quality})
		"shot":
			var roll := shot_roll()               ## the same random strike as the button...
			m.quality += m.power_of(card) + roll  ## ...plus the card's power on top
			m.next_bonus = 0
			events.append({"type": "basic_shot", "roll": roll, "quality": m.quality})
			shoot(m, events)
		_:
			events.append({"type": "wrong_phase", "card": card.display_name})

static func shoot(m: MatchRules, events: Array) -> void:
	m.rebound = false
	m.penalty = false
	if StackingRules.box_shot_always_scores(m):
		events.append({"type": "sure_goal"})
		m._score_goal(events)
		return
	var save: int = keeper_save(m, m._draw_from(m.keeper_pile, KEEPER_DECK))
	events.append({"type": "shot", "quality": m.quality, "save": save})
	if m.quality > save:
		m._score_goal(events)
	else:
		var roll := randi_range(1, 100)
		if roll <= rebound_chance(m):
			m.rebound = true
			m.quality = REBOUND_QUALITY
			m.energy = maxi(m.energy, SHOT_COST)   ## always enough energy for the rebound shot
			events.append({"type": "rebound", "quality": m.quality})
			if roll > rebound_chance(m, false):
				events.append({"type": "lucky", "helpers": StackingRules.luck_helpers(m, null)})   ## only thanks to luck
		else:
			events.append({"type": "saved"})
			m._turnover(events)
