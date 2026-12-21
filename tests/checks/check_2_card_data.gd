## Every card's settings make sense. FAIL = the card can't work as set (or gives something free).
## WARN = probably a slip worth a look, but the game still works.
extends "res://tests/test_case.gd"

## Warnings you've looked at and meant, so they don't show on every run. One card file + one kind
## of warning each, with the reason. Keep it short: every entry is a warning you won't see again.
const INTENDED := {
	"starting_card_upgrades/double_up.tres upgrade tag": "Double up upgrades to Swarm, which has its own tag  (Confirmed 19 Dec)",
}

func test_every_card() -> void:
	for path: String in all_card_paths():
		var c := load(path) as ActionCard
		var where: String = path.trim_prefix("res://Resources/cards/")
		if not ok(c != null, "%s is a card" % where):
			continue
		ok(c.display_name != "", "%s has a name" % where)
		ok(CardTags.TAGS.has(c.tag), "%s: tag '%s' is in the tag list" % [c.display_name, c.tag])
		ok(CardTags.TYPES.has(c.card_type), "%s: card type '%s' is in the type list" % [c.display_name, c.card_type])
		ok(c.play_zones != 0, "%s: at least one Play Zone ticked" % c.display_name)
		ok(not c.effects.has(null), "%s: no empty slot in Effects" % c.display_name)
		ok(not c.conditions.has(null), "%s: no empty slot in Conditions" % c.display_name)
		## Effects that only make sense on one side of the ball.
		for kind in [GoBack, SwapCards, ReturnCards, TakesLonger]:
			if c.effect(kind) != null and c.usable_when != "attacking":
				if kind == GoBack:
					ok(false, "%s: GoBack needs Usable When 'attacking' (defending it gives its energy and cards for free)" % c.display_name)
				else:
					warn("%s: %s on a card usable '%s' (meant for attacking)" % [c.display_name, kind.get_global_name(), c.usable_when])
		if c.effect(WinBall) != null:
			ok(c.usable_when == "defending", "%s: WinBall needs Usable When 'defending'" % c.display_name)
		for cond in c.conditions:
			if cond is JustLostBall or cond is TheyJustArrived:
				ok(c.usable_when == "defending", "%s: %s needs Usable When 'defending'" % [c.display_name, cond.get_script().get_global_name()])
		## A card that brings itself back for nothing can be played forever (it uses up the clock).
		var fetch: TakeFromDiscard = c.effect(TakeFromDiscard)
		if fetch != null and c.energy_cost == 0 and (fetch.card_type == "any" or fetch.card_type == c.card_type):
			ok(false, "%s: costs 0 and can take its own copies back: an endless loop (make it cost 1+)" % c.display_name)
		if c.tag == "retain" and c.effects.is_empty():
			warn("%s: retain tag and no effects, so it does nothing" % c.display_name)
		if c.tag == "retain" and c.base_value != 0:
			warn("%s: shows a value (%d) but its tag doesn't use one (set Base Value 0)" % [c.display_name, c.base_value])
		## Upgrades.
		var up := c.upgrades_to
		if up != null:
			if up.display_name == c.display_name:
				warn("%s: its upgrade has the same name, so it looks unchanged" % c.display_name)
			if up.card_type != c.card_type:
				warn("%s is %s but its upgrade %s is %s" % [c.display_name, c.card_type, up.display_name, up.card_type])
			if up.tag != c.tag and not INTENDED.has(where + " upgrade tag"):
				warn("%s: its upgrade has a different tag (%s → %s)" % [c.display_name, c.tag, up.tag])

## A card in an upgrades folder that no card upgrades to can never be reached in a run.
func test_upgrades_are_reachable() -> void:
	var targets := {}
	var cards := {}
	for path: String in all_card_paths():
		var c := load(path) as ActionCard
		if c == null:
			continue
		cards[path] = c
		if c.upgrades_to != null:
			targets[c.upgrades_to.resource_path] = true
	var unreachable := []
	for path: String in cards:
		if path.contains("upgrades") and not targets.has(path):
			unreachable.append("%s (%s)" % [cards[path].display_name, path.get_file()])
	for u in unreachable:
		warn("%s: no card upgrades to it, so training can never offer it" % u)
	ok(true, "checked %d cards for unreachable upgrades" % cards.size())
