class_name StackingRules
extends RefCounted
## WHICH EFFECTS ARE ON, AND HOW THEY STACK: the boss (always on) plus your staff's active
## abilities. Multipliers multiply, bonuses add, limits take the lowest (like Balatro's jokers).
## Part of the match rules, in its own file to keep match_rules.gd short. Every function is
## given the match as m. A NEW KIND of effect: one question in ability.gd, a setting in
## effect_rules.gd, and a function here (or in the file for its part of the pitch) that asks it.

const BOSS_FOLDER := "res://Resources/boss_effects/"

## Every effect switched on right now: the boss (always on) plus your staff's active abilities.
## Checked live, so a goal or a zone change can switch one off mid-action.
static func active_effects(m: MatchRules) -> Array:
	var list: Array = []
	if m.boss != null and m.boss.is_active(m):
		list.append(m.boss)
	for s in RunState.active_squad():
		list.append_array(s.active_abilities(m))
	return list

## Your staff whose abilities pass this test right now (each one listed once).
static func staff_where(m: MatchRules, test: Callable) -> Array:
	return RunState.active_squad().filter(func(s): return s.active_abilities(m).any(test))

# ---------- Card boosts (players make cards better) ----------

## How many extra times this staff member's card boosts and coins count (management repeating
## the players). Never from himself.
static func repeats_of(m: MatchRules, staff: StaffCard) -> int:
	return _repeats_in(active_effects(m), m, staff)

## The same, from a list of effects already collected (saves collecting them again per person).
static func _repeats_in(effects: Array, m: MatchRules, staff: StaffCard) -> int:
	var total := 0
	for e in effects:
		total += e.repeats_of(m, staff)
	return total

## Everything added to this card's value right now (each repeat of a staff member counts again).
static func card_bonus(m: MatchRules, card: ActionCard) -> int:
	var total := 0
	if m.boss != null and m.boss.is_active(m):
		total += m.boss.card_bonus(m, card)
	var effects := active_effects(m)
	for s in RunState.active_squad():
		var times := 1 + _repeats_in(effects, m, s)
		for a in s.active_abilities(m):
			total += a.card_bonus(m, card) * times
	return total

## Every multiplier on this card's value, multiplied together.
static func card_multiplier(m: MatchRules, card: ActionCard) -> float:
	var total := 1.0
	if m.boss != null and m.boss.is_active(m):
		total *= m.boss.card_multiplier(m, card)
	var effects := active_effects(m)
	for s in RunState.active_squad():
		var times := 1 + _repeats_in(effects, m, s)
		for a in s.active_abilities(m):
			for i in times:
				total *= a.card_multiplier(m, card)
	return total

## Extra times this card counts (repeats just add up: they never repeat each other).
static func card_repeats(m: MatchRules, card: ActionCard) -> int:
	var total := 0
	for e in active_effects(m):
		total += e.card_repeats(m, card)
	return total

## How many of this card's repeats come from this staff member (for his "Again!" pops).
static func card_repeats_from(m: MatchRules, staff: StaffCard, card: ActionCard) -> int:
	var total := 0
	if RunState.active_squad().has(staff):
		for a in staff.active_abilities(m):
			total += a.card_repeats(m, card)
	return total

## What this staff member adds to this card, as his tile shows it: "+10", "×2", "+10 ×1.5"
## ("" = nothing). Includes any repeats of him by the management.
static func boost_label(m: MatchRules, staff: StaffCard, card: ActionCard) -> String:
	if not RunState.active_squad().has(staff):
		return ""
	var bonus := 0
	var mult := 1.0
	var times := 1 + repeats_of(m, staff)
	for a in staff.active_abilities(m):
		bonus += a.card_bonus(m, card) * times
		for i in times:
			mult *= a.card_multiplier(m, card)
	var parts: PackedStringArray = []
	if bonus != 0:
		parts.append("%+d" % bonus)
	if mult != 1.0:
		parts.append("×" + String.num(mult))
	return " ".join(parts)

## Names of everyone boosting or repeating this card right now (for the commentary).
static func card_helpers(m: MatchRules, card: ActionCard) -> PackedStringArray:
	var names: PackedStringArray = []
	for s in staff_where(m, func(a): return a.card_bonus(m, card) != 0 \
			or a.card_multiplier(m, card) != 1.0 or a.card_repeats(m, card) > 0):
		names.append(s.display_name)
	return names

# ---------- Coins ----------

## A goal: everyone with coins for goals pays out, once more for every repeat of them.
## Returns the events for the commentary ("coach" events: name, coins, times).
static func coins_for_goal(m: MatchRules) -> Array:
	var events: Array = []
	var effects := active_effects(m)
	for s in RunState.active_squad():
		for a in s.active_abilities(m):
			var coins: int = a.coins_on_goal(m)
			if coins > 0:
				var times := 1 + _repeats_in(effects, m, s)
				m.bonus_coins += coins * times
				events.append({"type": "coach", "name": s.display_name, "coins": coins * times, "times": times})
	return events

# ---------- Cards ----------

## Can this card be played, as far as the boss effect and your active abilities are concerned?
static func allows_card(m: MatchRules, card: ActionCard) -> bool:
	if boss_bans(m, card):
		return false
	return active_effects(m).all(func(a): return a.allows_card(m, card))

## Is this card switched off by the boss effect? (The screen marks these cards in red.)
static func boss_bans(m: MatchRules, card: ActionCard) -> bool:
	return m.boss != null and not m.boss.allows_card(m, card)

# ---------- Luck (only the gambles: long shots, penalty saves, rebounds) ----------

## Everyone's luck on a gamble that isn't a card: penalty saves, rebounds (Lucky Charm: ×2).
## include_staff = false leaves your staff out, to see whether they made the difference.
static func luck(m: MatchRules, include_staff: bool = true) -> float:
	var mult := 1.0
	for e in active_effects(m):
		if not include_staff and e != m.boss:
			continue
		mult *= e.chance_multiplier(m, null)
	return mult

## A card's chance with everyone's luck, capped at 100%. include_staff = false leaves your staff
## out: used to see whether they made the difference.
static func card_chance(m: MatchRules, card: ActionCard, include_staff: bool = true) -> float:
	var mult := 1.0
	for e in active_effects(m):
		if not include_staff and e != m.boss:
			continue
		mult *= e.chance_multiplier(m, card)
	return minf(card.chance * mult, 1.0)

## Your staff boosting this card's chance right now (Lucky Charm...).
static func luck_helpers(m: MatchRules, card: ActionCard) -> Array:
	return staff_where(m, func(a): return a.chance_multiplier(m, card) > 1.0)

## Roll a card's chance, with one extra attempt per retrigger. True if any attempt succeeds.
## If it only succeeded thanks to your staff's luck, they go in m.lucky_helpers.
static func roll(m: MatchRules, card: ActionCard) -> bool:
	m.lucky_helpers = []
	var base := card_chance(m, card, false)
	var boosted := card_chance(m, card)
	var best := 1.0                       ## the luckiest (lowest) roll of all the attempts
	for i in 1 + card_repeats(m, card):
		best = minf(best, randf())
	if best < base:
		return true                       ## would have worked without them
	if best < boosted:
		m.lucky_helpers = luck_helpers(m, card)
		return true
	return false

# ---------- Attacking and defending ----------

static func box_shot_always_scores(m: MatchRules) -> bool:
	return active_effects(m).any(func(a): return a.box_shot_always_scores(m))

static func nobody_back(m: MatchRules) -> bool:
	return active_effects(m).any(func(a): return a.no_defence(m))

static func press_multiplier(m: MatchRules) -> float:
	var total := 1.0
	for a in active_effects(m):
		total *= a.press_multiplier(m)
	return total

static func hold_multiplier(m: MatchRules) -> float:
	var total := 1.0
	for a in active_effects(m):
		total *= a.hold_multiplier(m)
	return total

# ---------- Energy and kick-off ----------

## Energy at the start of each possession: START_ENERGY plus any bonuses, within any limit.
static func fresh_energy(m: MatchRules) -> int:
	var bonus := 0
	for e in active_effects(m):
		bonus += e.energy_bonus(m)
	return mini(MatchRules.START_ENERGY + bonus, max_energy(m))

## The most energy you can ever have (the lowest limit set by anyone; 999 = no limit).
static func max_energy(m: MatchRules) -> int:
	var limit := 999
	for e in active_effects(m):
		if e.max_energy(m) > 0:
			limit = mini(limit, e.max_energy(m))
	return limit

## Do they take every kick-off?
static func they_kick_off(m: MatchRules) -> bool:
	return active_effects(m).any(func(e): return e.they_kick_off(m))

# ---------- Bosses and commentary ----------

## Load the boss effect named in the sheet's Effect ID column ("" or a missing file = none).
static func load_boss(id: String) -> Ability:
	if id == "":
		return null
	var path := BOSS_FOLDER + id + ".tres"
	if not ResourceLoader.exists(path):
		push_warning("No boss effect file %s (check the Effect ID column)" % path)
		return null
	return load(path)

## After every action: commentary for any ability that has just switched on or off.
static func announce_abilities(m: MatchRules, events: Array) -> void:
	for s in RunState.active_squad():
		for a in s.abilities:
			if a == null:
				continue
			var on: bool = a.is_active(m)
			var was_on := m._was_active.has(a)
			if on and not was_on:
				m._was_active.append(a)
				if a.on_text != "":
					events.append({"type": "ability", "text": a.on_text.replace("{name}", s.display_name)})
			elif was_on and not on:
				m._was_active.erase(a)
				if a.off_text != "":
					events.append({"type": "ability", "text": a.off_text.replace("{name}", s.display_name)})
