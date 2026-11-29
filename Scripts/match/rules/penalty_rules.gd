class_name PenaltyRules
extends RefCounted
## PENALTIES, both ways. Part of the match rules, in its own file to keep match_rules.gd short.
## Every function is given the match as m. Penalties don't use the keeper decks or the league
## level: real-life odds instead.

const PEN_SAVE := 11              ## % saved by a Medium keeper
const PEN_MISS := 4               ## % wide or over (the rest go in: 85% against a Medium keeper)
const PEN_SAVE_PER_STEP := 2      ## each step of THEIR keeper's rating moves the save % by this (Very High: 15%)

# ---------- Questions ----------

## Your penalty's odds in %: {"score", "save", "miss"}. Their keeper's rating moves the save %.
static func your_penalty_odds(m: MatchRules) -> Dictionary:
	var steps := roundi((m.their_keeper - 1.0) / OpponentTeam.RATING_SPREAD)
	return _penalty_odds(PEN_SAVE + steps * PEN_SAVE_PER_STEP)

## Their penalty's odds against your keeper. Abilities set and add to the save %, then luck
## multiplies it (last, so Penalty King 25 + Penalty Coach 10, ×2 luck = 70).
static func their_penalty_odds(m: MatchRules, include_staff_luck: bool = true) -> Dictionary:
	var save := roundi((penalty_save_base(m) + penalty_save_bonus(m)) * StackingRules.luck(m, include_staff_luck))
	return _penalty_odds(save)

static func _penalty_odds(save: int) -> Dictionary:
	save = clampi(save, 0, 100 - PEN_MISS)
	return {"score": 100 - save - PEN_MISS, "save": save, "miss": PEN_MISS}

## YOUR keeper's save % on their penalties before bonuses: PEN_SAVE, unless an ability sets
## its own (a penalty-saving keeper). The highest one counts.
static func penalty_save_base(m: MatchRules) -> int:
	var base := PEN_SAVE
	for a in StackingRules.active_effects(m):
		base = maxi(base, a.penalty_save_percent(m))
	return base

## Extra % saves for YOUR keeper on their penalties, from abilities, added on top.
static func penalty_save_bonus(m: MatchRules) -> int:
	var total := 0
	for a in StackingRules.active_effects(m):
		total += a.penalty_save_bonus(m)
	return total

## Your staff whose abilities are helping your keeper with their penalties right now
## (so the screen can make their tiles react to a save).
static func penalty_helpers(m: MatchRules) -> Array:
	var list: Array = []
	for s in RunState.active_squad():
		if s.ability == null or not s.ability.is_active(m):
			continue
		if s.ability.penalty_save_percent(m) > PEN_SAVE or s.ability.penalty_save_bonus(m) > 0:
			list.append(s)
	return list

# ---------- What happens ----------

## One penalty: "goal", "saved", "wide" or "over".
static func roll_penalty(odds: Dictionary, roll: int = 0) -> String:
	if roll == 0:
		roll = randi_range(1, 100)      ## (their penalty passes its own roll, to check for luck)
	if roll <= odds["miss"]:
		return "wide" if randf() < 0.5 else "over"
	if roll <= odds["miss"] + odds["save"]:
		return "saved"
	return "goal"

## Their penalty in your box (after a foul). Scored: kick-off to you. Otherwise: your ball.
## (Your penalty is MatchRules.take_penalty(): the penalty button.)
static func their_penalty(m: MatchRules, events: Array) -> void:
	var odds := their_penalty_odds(m)
	var roll := randi_range(1, 100)
	var result := roll_penalty(odds, roll)
	events.append({"type": "penalty_kick", "ours": false, "result": result, "score": odds["score"]})
	## Saved, but it would have gone in without your staff's luck?
	if result == "saved" and roll > PEN_MISS + their_penalty_odds(m, false)["save"]:
		events.append({"type": "lucky", "helpers": StackingRules.luck_helpers(m, null)})
	if result == "goal":
		m._concede(events)
	else:
		m._win_ball(events)
