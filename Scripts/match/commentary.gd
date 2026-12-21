class_name Commentary
extends RefCounted
## THE MATCH'S WORDS: the commentary log, the big words flashed on the box drawings, and the
## gamble line before a card in their box. Moved out of match_screen.gd so all the wording sits in
## one file (handy if the game is ever translated). The screen decides WHEN things are shown;
## this file only decides what they SAY. Every function is given the match as m where it needs it.

const GOOD_FLASH := Color("7be07b")   ## your box: things going your way (won it, saved, blocked)
const BAD_FLASH := Color("ff7a6b")    ## your box: things going theirs (beaten, foul, their moves)

## The boss effect's wording: the sheet's text, or "TEST <id>" for the editor test setting.
static func boss_text(m: MatchRules) -> String:
	var them := LeagueState.next_opponent()
	if them != null and them.effect_text != "":
		return them.effect_text
	return "TEST " + m.boss.resource_path.get_file().get_basename()

## The commentary for a list of events, one line each.
static func describe(m: MatchRules, events: Array) -> String:
	var lines: PackedStringArray = []
	for e in events:
		match e["type"]:
			# --- You attacking ---
			"build":
				if not e["helpers"].is_empty():
					lines.append("   (boosted by %s)" % ", ".join(e["helpers"]))
				lines.append("%s +%d: build-up %d / %d." % [e["card"], e["power"], e["build"], e["target"]])
			"carry":
				lines.append("Momentum carries on: %d towards a press of %d." % [e["build"], e["target"]])
			"press_changed":
				lines.append("Their press is now %d (you've built %d)." % [e["target"], e["build"]])
			"hold_changed":
				lines.append("Their attack needs holding to %d now (you've held %d)." % [e["target"], e["build"]])
			"advance":
				lines.append("Ball moves into %s." % e["zone"])
			"sub":
				lines.append("SUBSTITUTION: %s comes on for %s." % [e["on"], e["off"]])
			"in_the_box":
				lines.append("Into the box with a chance of %d." % e["quality"])
			"quality":
				lines.append("%s: +%d, chance now %d." % [e["card"], e["gain"], e["quality"]])
			"box_lost":
				lines.append("%s... closed down! (%d%% risk) They've got it." % [e["card"], e["risk"]])
			"box_fouled":
				lines.append("[color=gold]%s... brought down! PENALTY![/color]" % e["card"])
			"penalty_kick":
				var taker: String = "Your" if e["ours"] else "Their"
				var words := {"goal": "scored!", "saved": "saved!", "wide": "wide!", "over": "over the bar!"}
				lines.append("%s penalty (%d%% to score)... %s" % [taker, e["score"], words[e["result"]]])
			"rebound":
				lines.append("Saved, but it's loose! REBOUND: one more shot from %d." % e["quality"])
			"basic_shot":
				lines.append("You hit it... strike quality +%d." % e["roll"])
			"shot":
				lines.append("SHOT! Chance %d vs keeper %d..." % [e["quality"], e["save"]])
			"goal":
				lines.append("[color=gold][b]GOAL![/b] You've scored %d.[/color]" % e["goals"])
			"saved":
				lines.append("Saved.")
			"turnover":
				lines.append("Lost the ball in %s. They're attacking." % e["zone"])
			# --- Them attacking ---
			"hold":
				if not e["helpers"].is_empty():
					lines.append("   (boosted by %s)" % ", ".join(e["helpers"]))
				lines.append("%s +%d: holding %d / %d." % [e["card"], e["power"], e["build"], e["target"]])
			"they_advance":
				lines.append("They move into %s." % e["zone"])
			"they_break":
				lines.append("They break into %s." % e["zone"])
			"they_in_box":
				lines.append("They're in your box with a chance of %d!" % e["quality"])
			"blocked":
				lines.append("%s: their chance down to %d." % [e["card"], e["quality"]])
			"their_move":
				lines.append("They %s: +%d, chance now %d." % [e["kind"], e["gain"], e["quality"]])
			"their_move_lost":
				lines.append("They try to %s... and lose it!" % e["kind"])
			"lunge":
				lines.append("Desperate! A lunge, and %s is gone from your hand." % e["card"].display_name)
			"challenge":
				if e["lunge"]:
					lines.append("Lunge: %d%% to win it..." % e["chance"])
				else:
					lines.append("%s! %d%% to win it..." % [e["card"], e["chance"]])
			"challenge_won":
				lines.append("Got it!")
			"swarmed":
				lines.append("Swarmed! They're surrounded.")
			"beaten":
				lines.append("Beaten! They go again (+%d)." % e["bonus"])
			"foul":
				lines.append("[color=#e04040][b]FOUL! Penalty.[/b][/color]")
			"their_shot":
				lines.append("THEY SHOOT! Chance %d vs your keeper %d..." % [e["quality"], e["save"]])
			"conceded":
				lines.append("[color=#e04040]Goal for them. (%d conceded)[/color]" % e["conceded"])
			"our_save":
				var names := PackedStringArray()
				for s in e["helpers"]:
					names.append(s.display_name)
				if names.is_empty():
					lines.append("Your keeper saves it!")
				else:
					lines.append("Your keeper saves it! %s made the difference." % ", ".join(names))
			"lucky":
				var names := PackedStringArray()
				for s in e["helpers"]:
					names.append(s.display_name)
				lines.append("%s's luck made the difference!" % ", ".join(names))
			"won_ball":
				lines.append("Won the ball in %s!" % e["zone"])
			"kick_off":
				lines.append("Your kick-off.")
			"kick_off_theirs":
				lines.append("Their kick-off again. ★ %s" % boss_text(m))
			# --- General ---
			"boost":
				lines.append(boost_text(e))
			"switch":
				lines.append("Switch it up: a fresh hand of %d." % e["drew"])
			"swap":
				match int(e["swapped"]):
					0: lines.append("%s: kept the hand." % e["card"])
					1: lines.append("%s: swapped a card." % e["card"])
					_: lines.append("%s: swapped %d cards." % [e["card"], e["swapped"]])
			"pressed":
				lines.append("%s! Won the ball." % e["card"])
			"thrown_away":
				lines.append("%s: %s thrown away." % [e["card"], ", ".join(e["cards"])])
			"boost_until_lost":
				lines.append("%s: your cards +%d%% until you lose the ball." % [e["card"], e["percent"]])
			"keep_ball":
				lines.append("%s: your next %d %s cards come back to your hand." % [e["card"], e["left"], e["kind"]])
			"kept":
				lines.append("%s comes back to your hand (%d left)." % [e["card"], e["left"]])
			"time_wasted":
				lines.append("%s: +%d minutes off the clock." % [e["card"], e["minutes"]])
			"went_back":
				lines.append("%s: back to %s. Build-up 0 / %d." % [e["card"], e["zone"].to_lower(), m.target])
			"drew_free":
				lines.append("One-Two: %s comes back free." % e["card"])
			"ability":
				lines.append("[color=gold]%s[/color]" % e["text"])
			"sure_goal":
				lines.append("It was always going in!")
			"ran_through":
				lines.append("Nobody back! They're straight through to your box.")
			"bonus":
				lines.append("Overlap: next card +%d." % e["next_bonus"])
			"wrong_phase":
				lines.append("%s does nothing here." % e["card"])
			"no_energy":
				lines.append("Not enough energy.")
			"not_now":
				lines.append("You can't do that right now.")
			"full_time":
				lines.append("[b]FULL TIME![/b]")
			"stoppage":
				if e["theirs"]:
					lines.append("[color=#e04040][b]STOPPAGE TIME![/b] Their last chance: one go to stop it.[/color]")
				else:
					lines.append("[color=gold][b]STOPPAGE TIME![/b] One last shot...[/color]")
			"not_here":
				if e.get("why", "") != "":
					lines.append(e["why"])        ## e.g. "Swarm needs 2 defenders on the pitch, or..."
				else:
					lines.append("%s can't be played here." % e["card"])
			"boss_banned":
				lines.append("%s is banned this match. ★ %s" % [e["card"], boss_text(m)])
			"no_options":
				lines.append("No way forward. You're closed down and lose the ball.")
			"wrong_side":
				lines.append("%s can't be played right now." % e["card"])
			"lumped":
				lines.append("Lumped it clear into %s!" % e["zone"])
			"held_up":
				lines.append("Your striker holds it up! Your ball in %s." % e["zone"])
			"brought_back":
				lines.append("Their ball. They bring it back up to %s." % e["zone"])
			"cleared":
				lines.append("Nothing on, so it's cleared. Their ball in %s." % e["zone"])
			"coach":
				var again := "" if e["times"] == 1 else " (×%d)" % e["times"]
				lines.append("%s: +%d coins%s" % [e["name"], e["coins"], again])
	return "\n".join(lines)

# ---------- Their box (you attacking) ----------

## The gamble line for a card played in their box ("" = no gamble, show nothing extra).
static func gamble_text(m: MatchRules, card: ActionCard) -> String:
	if not m.in_their_box() or not m.can_play_here(card) or m.cost_of(card) > m.energy:
		return ""
	if card.tag == "shot":
		return "SHOT!  Keeper dives..."
	var risk := m.box_risk(card.tag)
	if risk <= 0:
		return ""
	return "%s...  %d%% chance they close you down" % [card.display_name, risk]

## What happened in their box, as one big word, plus its kind (for the box drawing).
static func box_result(events: Array) -> Dictionary:
	for e in events:
		match e["type"]:
			"penalty_kick":
				if e["result"] == "goal":
					return {"text": "GOAL!", "colour": Color("f2b233"), "kind": "goal"}
				if e["result"] == "saved":
					return {"text": "SAVED!", "colour": Color("e0574a"), "kind": "saved"}
				return {"text": "%s!" % e["result"].to_upper(), "colour": Color("e0574a"), "kind": e["result"]}
			"goal":
				return {"text": "GOAL!", "colour": Color("f2b233"), "kind": "goal"}
			"box_lost":
				return {"text": "CLOSED DOWN!", "colour": Color("e0574a"), "kind": "lost"}
			"box_fouled":
				return {"text": "FOUL!  PENALTY!", "colour": Color("f2b233"), "kind": "penalty"}
			"rebound":
				return {"text": "SAVED... REBOUND!", "colour": Color("f2b233"), "kind": "rebound"}
			"saved":
				return {"text": "SAVED", "colour": Color("e0574a"), "kind": "saved"}
			"quality":
				return {"text": "+%d!  Chance %d" % [e["gain"], e["quality"]], "colour": Color("7be07b"), "kind": "gain"}
	return {}

# ---------- Your box (they attack) ----------

## The "hold on..." line before a challenge, their shot or their penalty ("" = none).
static func our_box_suspense(e: Dictionary) -> String:
	match e["type"]:
		"challenge":
			var what: String = "LUNGE" if e["lunge"] else e["card"].to_upper()
			return "%s...  %d%% to win it" % [what, e["chance"]]
		"penalty_kick":
			return "PENALTY...  your keeper waits"
		"their_shot":
			return "SHOT!  Your keeper dives..."
	return ""

## The big word flashed on your box drawing for this event ({} = none). "tag" = which of their
## moves to draw (pass / dribble / cross). Their penalty going in is shown by the "conceded" event.
## A card's Energy Boost / Draw Count, e.g. "Retain: +1 energy, drew 2 cards." or "Dribble: drew a card."
static func boost_text(e: Dictionary) -> String:
	var parts := []
	if e["energy"] > 0:
		parts.append("+%d energy" % e["energy"])
	elif e["boost"] > 0:
		parts.append("energy already full")
	var recalled: int = e.get("recalled", 0)
	if recalled > 0:
		var kind: String = e.get("recall_type", "any")
		var what := "card" if kind == "any" else "%s card" % kind
		parts.append("%s back from the discard pile" % ("a " + what if recalled == 1 else "%d %ss" % [recalled, what]))
	if e["drew"] == 1:
		parts.append("drew a card")
	elif e["drew"] > 1:
		parts.append("drew %d cards" % e["drew"])
	if parts.is_empty():
		parts.append("nothing to bring back")
	return "%s: %s." % [e["card"], ", ".join(parts)]

static func our_box_flash(e: Dictionary) -> Dictionary:
	match e["type"]:
		"blocked":
			var players: int = e.get("players", 1)
			var word := "BLOCKED!" if players < 2 else "%s!" % e["card"].to_upper()   ## e.g. "DOUBLE UP!"
			return {"text": "%s  Chance %d" % [word, e["quality"]], "colour": GOOD_FLASH, "kind": "block", "tag": str(players)}
		"challenge_won":
			return {"text": "WON IT!", "colour": GOOD_FLASH, "kind": "won", "tag": ""}
		"swarmed":
			return {"text": "SWARMED!", "colour": GOOD_FLASH, "kind": "swarm", "tag": ""}
		"pressed":
			return {"text": "WON IT BACK!", "colour": GOOD_FLASH, "kind": "won", "tag": ""}
		"cleared":
			return {"text": "CLEARED!", "colour": GOOD_FLASH, "kind": "cleared", "tag": ""}
		"lumped":
			return {"text": "LUMPED IT!", "colour": GOOD_FLASH, "kind": "cleared", "tag": ""}
		"beaten":
			return {"text": "BEATEN!", "colour": BAD_FLASH, "kind": "beaten", "tag": ""}
		"foul":
			return {"text": "FOUL!  PENALTY", "colour": BAD_FLASH, "kind": "foul", "tag": ""}
		"penalty_kick":
			if e["result"] == "saved":
				return {"text": "SAVED!", "colour": GOOD_FLASH, "kind": "saved", "tag": ""}
			if e["result"] in ["wide", "over"]:
				return {"text": "%s!" % e["result"].to_upper(), "colour": GOOD_FLASH, "kind": e["result"], "tag": ""}
		"their_move":
			return {"text": "THEY %s  +%d" % [e["kind"].to_upper(), e["gain"]], "colour": BAD_FLASH, "kind": "move", "tag": e["kind"]}
		"their_move_lost":
			return {"text": "THEY LOSE IT!", "colour": GOOD_FLASH, "kind": "won", "tag": ""}
		"conceded":
			return {"text": "GOAL FOR THEM", "colour": BAD_FLASH, "kind": "goal", "tag": ""}
		"our_save":
			return {"text": "SAVED!", "colour": GOOD_FLASH, "kind": "saved", "tag": ""}
	return {}
