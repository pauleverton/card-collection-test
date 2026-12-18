class_name MatchRules
extends RefCounted
## THE MATCH: whose ball it is, where it is, energy, the score, and every action the screen can
## take. Some parts live in their own files in Scripts/match/ to keep this one short. Each of
## their functions is given this match as m, and reads and changes the numbers kept here:
##   their_box_rules.gd   you attacking in their box: the risk, your shots, their keeper, rebounds
##   your_box_rules.gd    they attack in your box: their moves, blocks, tackles, lunges, their shot
##   penalty_rules.gd     penalties, both ways
##   clock_rules.gd       the clock, stoppage time and full time
##   stacking_rules.gd    which effects are on (the boss + your staff) and how they stack
## The screens only talk to MatchRules: "Questions the screen can ask" passes questions on.

## Zones: 0 = your box, 1 = your half, 2 = midfield, 3 = their half, 4 = their box
const ZONE_NAMES := ["Your box", "Your half", "Midfield", "Their half", "Their box"]
const START_ENERGY := 5
const POSSESSION_DRAW := 2   ## cards drawn every time the ball changes hands
## Each zone's target = opponent strength × this. Index = zone (0 your box … 4 their box).
const PRESS_WEIGHT := [0.8, 0.9, 1.0, 1.2, 1.0]
const ATTACK_WEIGHT := [1.0, 1.2, 1.0, 0.9, 0.8]
## Cards that go straight into the next zone, nothing carried over (_straight_to_next_zone).
const NEXT_ZONE_TAGS := ["cruyff_turn", "eye_of_the_needle"]
const LINE_PLAYERS := {"defence": "defender", "midfield": "midfielder", "attack": "attacker", "goalkeeper": "goalkeeper"}

var strength := 40
## The opponent's ratings (1.0 = the league average). Set at kick-off.
var their_defence := 1.0   ## scales the press you face when attacking
var their_attack := 1.0    ## scales the hold you need when defending
var level := 1.0           ## strength ÷ BASE_STRENGTH: 1.0 in the first match of a run
var keeper_scale := 1.0    ## their keeper: level × their keeper rating (see TheirBoxRules.KEEPER_STRETCH)
## Your shots do NOT scale: the Shoot button roll, the Shoot card and rebounds stay the same
## all run, so better keepers need better cards and players to beat.

## --- Match length and rewards ---
## (Minutes per action and stoppage time: clock_rules.gd)
const MATCH_LENGTH := 90
const COINS_WIN := 100
const COINS_DRAW := 50
const COINS_LOSS := 20
const COINS_PER_GOAL := 10

## --- The match as it stands (the files in Scripts/match/ read and change these too) ---
var zone := 2
var energy := START_ENERGY
## true = you're attacking, false = they're attacking
var has_ball := true
## The number to beat: their Press when you attack, their Attack when they do.
var target := 0
## Bonus waiting for the next card (from Overlap, later from players).
var next_bonus := 0
## The chance in whichever box the ball is in: yours to raise, or theirs to lower.
var quality := 0
var build := 0
var goals := 0
var conceded := 0
var bonus_coins:=0
var their_chance_pile: Array = []
var their_moves: Array = []   ## their attack in your box: [{"kind", "gain"}, …], always ends in a shot
var tackles_tried := 0        ## challenges already tried in this attack (each one is harder)
var box_cards_played := 0   ## cards played in their box this attack (raises the risk)
var rebound := false        ## true = the keeper parried it: one more shot, shots only
var penalty := false        ## true = you were fouled in their box: take_penalty() next, no cards
var attack_number := 0      ## goes up each time they start a new attack in your box (the drawing resets)
var _clear_if_stuck := false  ## true while a defending card's ball win is being handed over
var their_keeper := 1.0     ## their keeper's rating (Very Low 0.8 ... Very High 1.2), for penalties
var keeper_pile: Array = []
var our_keeper_pile: Array = []
var minute := 0
var _was_active: Array = []   ## staff whose ability was on after the last action
var _extra_minutes := 0   ## time used up during an action (e.g. Kitchen Sink run-through)
var match_over := false
var stoppage := false       ## true = stoppage time: shots only (see ClockRules.STOPPAGE_MAX)
var subs_made := 0          ## substitutions made this match
var added_time := 0         ## minutes added for subs (ClockRules.SUB_ADDED_TIME each)
## Staff whose luck made the last successful roll happen (empty if it would have worked anyway).
var lucky_helpers: Array = []
## EDITOR ONLY: try a boss effect in every match without hunting for the boss team.
## Put an Effect ID here (e.g. "no_crosses"); "" = off. Ignored in a finished build.
const TEST_BOSS_EFFECT := ""
var boss: Ability = null  ## this match's boss effect (null = none): always on, like a player's ability
var dropped: Array = []      ## players a boss dropped at kick-off (Stoke); the screen shows the spin

func start() -> void:
	zone = 2
	goals = 0
	conceded = 0
	has_ball = true
	energy = StackingRules.fresh_energy(self)
	next_bonus = 0
	quality = 0
	bonus_coins=0
	strength = LeagueState.opponent_strength()
	var opponent := LeagueState.next_opponent()
	their_defence = opponent.defence if opponent != null else 1.0
	their_attack = opponent.attack if opponent != null else 1.0
	level = float(strength) / LeagueState.BASE_STRENGTH
	their_keeper = opponent.keeper if opponent != null else 1.0
	boss = StackingRules.load_boss(opponent.effect_id) if opponent != null else null
	if TEST_BOSS_EFFECT != "" and OS.has_feature("editor"):
		boss = StackingRules.load_boss(TEST_BOSS_EFFECT)
	if boss != null:
		conceded = boss.their_starting_goals(self)   ## e.g. they start 1-0 up
	## Staff the boss switches off for this match (Tiki-Taka, Overlapping Backs...).
	RunState.switched_off = RunState.match_squad().filter(
			func(s): return boss != null and not boss.staff_counts(self, s))
	## A boss that limits your players (Stoke): drop extras at random now. The match's dice are
	## seeded before this, so replaying a quit match drops the same player.
	dropped.clear()
	var allowed := boss.players_allowed(self) if boss != null else 0
	if allowed > 0:
		var candidates := RunState.active_players()
		candidates.shuffle()
		while candidates.size() > allowed:
			dropped.append(candidates.pop_back())
	RunState.switched_off.append_array(dropped)
	energy = StackingRules.fresh_energy(self)     ## last: the boss AND who's playing both change your energy
	keeper_scale = level * (1.0 + (their_keeper - 1.0) * TheirBoxRules.KEEPER_STRETCH)
	if StackingRules.they_kick_off(self):
		has_ball = false
		_flip_attack()          ## they start with the ball: win it back
	else:
		_flip_press()
	minute = 0
	_was_active.clear()
	_extra_minutes = 0
	match_over = false
	stoppage = false
	subs_made = 0
	added_time = 0
	box_cards_played = 0
	rebound = false
	penalty = false
	their_moves.clear()
	tackles_tried = 0

## True if you're attacking and nothing in the hand can be played (used for the kick-off redeal).
## When they kick off you're never stuck, because Let them through is always there, so no redeal.
func hand_is_unplayable() -> bool:
	return has_ball and not _has_playable_card()

## Kick-off isn't an action, so the "nothing playable, lose the ball" check never runs there.
## Run it once after the redeals, in case the hand still can't do anything.
func check_kick_off() -> Array:
	var events: Array = []
	_check_out_of_energy(events)
	return events

# ---------- Questions the screen can ask ----------

func in_their_box() -> bool:
	return has_ball and zone == 4

func in_our_box() -> bool:
	return not has_ball and zone == 0

## Their box (you attacking): the answers are in their_box_rules.gd.
func box_risk(tag: String) -> int: return TheirBoxRules.box_risk(self, tag)
func box_penalty_chance(tag: String) -> int: return TheirBoxRules.box_penalty_chance(self, tag)
func box_gain(card: ActionCard) -> int: return TheirBoxRules.box_gain(self, card)
func basic_shot_odds_at(q: int) -> int: return TheirBoxRules.basic_shot_odds_at(self, q)
func basic_shot_odds() -> int: return TheirBoxRules.basic_shot_odds_at(self, quality)
func basic_shot_roll_low() -> int: return 0
func basic_shot_roll_high() -> int: return TheirBoxRules.BASIC_SHOT_ROLL_MAX

## Your box (they attack): the answers are in your_box_rules.gd.
func next_move() -> Dictionary: return YourBoxRules.next_move(self)
func move_at(q: int) -> Dictionary: return YourBoxRules.move_at(self, q)
func their_shoot_at() -> int: return YourBoxRules.their_shoot_at(self)
func their_move_risk(kind: String) -> int: return YourBoxRules.their_move_risk(self, kind)
func tackle_chance(card: ActionCard) -> int: return YourBoxRules.tackle_chance(self, card)
func lunge_chance() -> int: return YourBoxRules.lunge_chance(self)
func lunge_foul_chance() -> int: return YourBoxRules.lunge_foul_chance(self)
func is_lunge(card: ActionCard) -> bool: return YourBoxRules.is_lunge(self, card)
func can_lunge() -> bool: return YourBoxRules.can_lunge(self)
func their_goal_odds() -> int: return YourBoxRules.their_goal_odds(self)
func their_goal_odds_at(q: int) -> int: return YourBoxRules.their_goal_odds_at(self, q)

## Penalties: penalty_rules.gd. Effects: stacking_rules.gd.
func your_penalty_odds() -> Dictionary: return PenaltyRules.your_penalty_odds(self)
func penalty_helpers() -> Array: return PenaltyRules.penalty_helpers(self)
func nobody_back() -> bool: return StackingRules.nobody_back(self)
func boss_bans(card: ActionCard) -> bool: return StackingRules.boss_bans(self, card)
func card_chance(card: ActionCard, include_staff: bool = true) -> float: return StackingRules.card_chance(self, card, include_staff)

## The energy a card costs right now (0 for a card One-Two drew). Every energy check asks this.
func cost_of(card: ActionCard) -> int:
	return DeckState.cost_of(card)

## Can you pay for this card? At 0 energy you've run out: nothing can be played, not even a card
## that costs 0 (Nutmeg, Dribble+, Retain). The one exception: attacking, the card One-Two just
## made free, so playing One-Two with your last energy isn't a waste.
func can_afford(card: ActionCard) -> bool:
	if energy == 0:
		return has_ball and DeckState.free_cards.has(card)
	return cost_of(card) <= energy

func power_of(card: ActionCard) -> int:
	var triggers := 1 + StackingRules.card_repeats(self, card)
	var flat := (card.base_value + StackingRules.card_bonus(self, card)) * triggers + next_bonus
	var mult := pow(StackingRules.card_multiplier(self, card), triggers)
	for e in StackingRules.active_effects(self):
		mult *= e.power_multiplier(self, card)      ## e.g. Gegenpress
	return roundi(flat * mult)

## Can this card be played in the current possession?
func is_right_phase(card: ActionCard) -> bool:
	match card.usable_when:
		"attacking":
			return has_ball
		"defending":
			return not has_ball
	return true

## Can this card do anything where the ball is right now?
func can_play_here(card: ActionCard) -> bool:
	if match_over or not is_right_phase(card):
		return false
	if not has_ball and nobody_back():
		return false     ## nobody back: it's down to the keeper
	if not StackingRules.allows_card(self, card):
		return false     ## an ability has switched this card off
	if penalty:
		return false     ## a penalty: no cards, just the penalty button
	if rebound and card.tag != "shot":
		return false     ## rebound: shots only
	if stoppage and has_ball and card.tag not in ["shot", "long_shot"]:
		return false     ## your stoppage time: shots only (defending theirs, your cards still work)
	## WHERE a card can be played is the card's own data: usable_when (checked above) and the
	## zones ticked in play_zones. No zones ticked = it can't be played anywhere.
	if card.play_zones & (1 << zone) == 0:
		return false
	if not _does_something_here(card):
		return false     ## safety net: a zone ticked by mistake greys the card out, never wastes it
	if card.tag == "overlap":
		return _has_card_to_boost(card)   ## no point (and you'd lose the ball) with nothing to boost
	if card.tag == "switch":
		return DeckState.hand.size() > 1  ## no point with nothing else in your hand to swap
	if not needs_met(card):
		return false     ## Swarm, Double up...: not enough players / cards with you
	if _nothing_to_take_back(card):
		return false     ## Tactical Foul with nothing (of its type) in the discard pile
	if card.goes_back_zones > 0 and zone < card.goes_back_zones:
		return false     ## Check back: no room to go back (you're in your own box)
	if card.swap_up_to > 0 and card.tag == "retain" and DeckState.hand.size() <= 1:
		return false     ## Square ball: nothing else in your hand to swap
	if in_their_box() and TheirBoxRules.box_tag(card.tag) in ["pass", "dribble", "cross"]:
		return energy - cost_of(card) >= TheirBoxRules.SHOT_COST   ## always keep enough to shoot
	return true
	
## A card's "Needs players" setting: enough players from its line on the pitch (the boss's victims
## and the bench don't count), OR enough OTHER cards of its type in your hand. 0 = no condition.
func needs_met(card: ActionCard) -> bool:
	if card.needs_count <= 0:
		return true
	var type := card.card_type if card.needs_card_type == "same" else card.needs_card_type
	var cards := DeckState.hand.filter(func(c): return c.card_type == type).size()
	if card.card_type == type and DeckState.hand.has(card):
		cards -= 1                                    ## the card itself doesn't count
	var players := RunState.active_players().filter(func(p): return p.line() == card.needs_line).size()
	return cards >= card.needs_count or players >= card.needs_count

## Why a card can't be played here, when it's worth saying ("" = just "can't be played here").
## Today: a "Needs players" card without the players or cards it needs.
func why_not_here(card: ActionCard) -> String:
	if card.play_zones & (1 << zone) != 0 and _does_something_here(card) and not needs_met(card):
		return "%s needs %s on the pitch, or %s in your hand." % [card.display_name,
				_how_many(card.needs_count, LINE_PLAYERS.get(card.needs_line, "player")),
				_how_many(card.needs_count, "other %s card" % (card.card_type if card.needs_card_type == "same" else card.needs_card_type))]
	if card.play_zones & (1 << zone) != 0 and card.goes_back_zones > 0 and zone < card.goes_back_zones:
		return "%s: you're already back in your own box." % card.display_name
	if card.play_zones & (1 << zone) != 0 and _nothing_to_take_back(card):
		if card.discard_draw_type == "any":
			return "%s: nothing in your discard pile to bring back." % card.display_name
		return "%s: no %s cards in your discard pile to bring back." % [card.display_name, card.discard_draw_type]
	return ""

## A card whose ONLY job is taking cards back from the discard pile (a retain card with no Energy
## Boost or Draw Count, like Tactical Foul), with nothing there to take back: no point playing it.
func _nothing_to_take_back(card: ActionCard) -> bool:
	if card.discard_draw_count <= 0 or card.tag != "retain":
		return false
	if card.energy_boost > 0 or card.draw_count > 0:
		return false
	return DeckState.count_in_discard(card.discard_draw_type) == 0

## "2 defenders", "1 other defending card".
func _how_many(n: int, thing: String) -> String:
	return "%d %s%s" % [n, thing, "" if n == 1 else "s"]
	
## Do the rules have something for this card to do right here? This mirrors play(): each
## situation only knows certain tags. A card ticked for a zone where its tag does nothing would
## otherwise cost energy and say "does nothing here" (or count as a lunge in your box).
func _does_something_here(card: ActionCard) -> bool:
	if card.tag in ["overlap", "retain", "lump_clear", "switch"]:
		return true
	if in_their_box():
		return TheirBoxRules.box_tag(card.tag) in ["pass", "dribble", "cross", "shot"]
	if has_ball:
		return card.tag in ["pass", "dribble", "long_ball", "long_shot", "nutmeg", "one_two"] \
				or card.tag in NEXT_ZONE_TAGS
	if in_our_box():
		return card.tag in ["block", "tackle", "track_back", "swarm"]
	return card.tag in ["tackle", "track_back"]

## True if the card would get you through (used for the green tint).
func would_succeed(card: ActionCard) -> bool:
	if not can_play_here(card):
		return false
	if card.tag in ["retain", "overlap", "lump_clear", "switch"] or card.tag in NEXT_ZONE_TAGS:
		return true
	if has_ball and zone == 4:
		return card.tag == "shot"   ## nothing else is ever safe in the box
	if not has_ball and zone == 0:
		return true   ## only Block, Tackle and Track Back get this far: they always glow
	return build + power_of(card) >= target

func _has_card_to_boost(overlap: ActionCard) -> bool:
	var left := energy - cost_of(overlap)
	for c in DeckState.hand:
		if c.tag in ["overlap", "retain", "switch"] or c.tag in NEXT_ZONE_TAGS:
			continue          ## these don't use the bonus (and checking overlap/retain could loop forever)
		if cost_of(c) <= left and can_play_here(c):
			return true
	return false

# ---------- Actions ----------

## `picked`: the other cards in your hand a swap card (Square ball) sends to the discard pile.
func play(card: ActionCard, picked: Array = []) -> Array:
	var events := []
	if match_over:
		events.append({"type": "not_now"})
		return events
	if not can_afford(card):
		events.append({"type": "no_energy"})
		return events
	if not is_right_phase(card):
		events.append({"type": "wrong_side", "card": card.display_name})
		return events
	if boss_bans(card):
		events.append({"type": "boss_banned", "card": card.display_name})
		return events
	if not can_play_here(card):
		events.append({"type": "not_here", "card": card.display_name, "why": why_not_here(card)})
		return events
	energy -= cost_of(card)
	DeckState.play(card)   ## the card leaves your hand as soon as it's played (and stops being free)
	var had_ball := has_ball
	if card.tag == "overlap":
		next_bonus += card.base_value
		events.append({"type": "bonus", "next_bonus": next_bonus})
	elif card.tag == "retain":
		pass                  ## Retain, Draw a foul: nothing but their Energy Boost / Draw Count (below)
	elif card.tag == "switch":
		## Switch it up: the rest of your hand goes to the discard pile, and you draw a new hand
		## the size of the one you had (Switch included).
		var count := DeckState.hand.size() + 1
		DeckState.discard_hand()
		DeckState.draw(count)
		events.append({"type": "switch", "card": card.display_name, "drew": count})
	elif card.tag == "lump_clear":
		_lump_clear(card, events)
	elif in_their_box():
		TheirBoxRules.play_in_box(self, card, events)
		if card.tag == "one_two" and in_their_box() and not penalty:
			_one_two_return(card, events)   ## lost it or fouled: the ball never came back
	elif has_ball:
		_play_in_build_up(card, events)
	elif in_our_box():
		YourBoxRules.defend_in_box(self, card, events)
	else:
		_defend_build_up(card, events)
	if has_ball == had_ball and not match_over:
		_swap(card, picked, events)
		_go_back(card, events)
		_energy_and_draws(card, events)
	_check_out_of_energy(events)
	ClockRules.tick_clock(self, events)
	return events

## Any card's Swap Up To (Square ball): the cards you picked go to the discard pile and you draw
## as many. You can pick none. Never more than the card allows, never the card itself.
func _swap(card: ActionCard, picked: Array, events: Array) -> void:
	if card.swap_up_to <= 0:
		return
	var cards := picked.slice(0, card.swap_up_to)
	var swapped := DeckState.discard_cards(cards)
	DeckState.draw(swapped)
	events.append({"type": "swap", "card": card.display_name, "swapped": swapped})

## Any card's Goes Back Zones (Check back): the ball goes back towards your goal and the
## build-up starts again from empty against that zone's press.
func _go_back(card: ActionCard, events: Array) -> void:
	if card.goes_back_zones <= 0 or not has_ball:
		return
	zone = maxi(zone - card.goes_back_zones, 0)
	_flip_press()
	events.append({"type": "went_back", "card": card.display_name, "zone": ZONE_NAMES[zone], "index": zone})

## Any card's Energy Boost, Draw Count and Discard Draw Count, whatever its tag (Retain, Draw a
## foul, Dribble, Tactical Foul...). Only while the ball hasn't changed hands: a new possession
## starts with fresh energy and its own draw anyway. One-Two's Draw Count is its free card(s),
## drawn by its own rule instead. Cards from the discard pile come first, before a draw could
## shuffle the discard pile back into the draw pile.
func _energy_and_draws(card: ActionCard, events: Array) -> void:
	var draws := 0 if card.tag == "one_two" else card.draw_count
	if card.energy_boost <= 0 and draws <= 0 and card.discard_draw_count <= 0:
		return
	var before := energy
	energy = mini(energy + card.energy_boost, StackingRules.max_energy(self))   ## a boss can cap it
	var recalled := DeckState.draw_from_discard(card.discard_draw_count, card.discard_draw_type, card)
	DeckState.draw(draws)
	events.append({"type": "boost", "card": card.display_name, "boost": card.energy_boost,
			"energy": energy - before, "drew": draws, "recalled": recalled,
			"recall_type": card.discard_draw_type})

# ---------- Substitutes ----------
## Normal time plus added time for subs. The whistle goes here (or after one last shot).
func full_time() -> int:
	return MATCH_LENGTH + added_time

func subs_left() -> int:
	return maxi(RunState.subs_allowed() - subs_made, 0)

## Why no sub can be made right now ("" = you can). Not in the big moments (a penalty, a
## rebound, the last shot) and not once the match is over.
func sub_blocker() -> String:
	if RunState.subs_allowed() == 0:
		return "No subs"
	if subs_left() == 0:
		return "No subs left"
	if match_over or stoppage:
		return "Too late"
	if penalty or rebound:
		return "Not now"
	if not RunState.match_players().any(func(p): return come_off_blocker(p) == ""):
		return "Nobody can come off"
	if not RunState.bench().any(func(p): return come_on_blocker(p) == ""):
		return "Nobody on the bench"
	return ""

## Why this player can't come off ("" = he can). A boss's victim stays on (Paul: bosses
## should kill some runs; they only narrow who you can take off).
func come_off_blocker(p: StaffCard) -> String:
	if RunState.switched_off.has(p):
		return "Switched off"
	return ""

## Why this player can't come on ("" = he can).
func come_on_blocker(p: StaffCard) -> String:
	if LeagueState.appearances_left(p) <= 0:
		return "No games left"
	if boss != null and not boss.staff_counts(self, p):
		return "Switched off"          ## the boss would switch him off too
	return ""

## Make a substitution: off goes off, on comes on (and uses up one of his games). Takes an
## action's worth of time and adds SUB_ADDED_TIME at the end. His abilities count from now.
func make_sub(off: StaffCard, on: StaffCard) -> Array:
	var events := []
	if sub_blocker() != "" or not RunState.match_players().has(off) or not RunState.bench().has(on) \
			or come_off_blocker(off) != "" or come_on_blocker(on) != "":
		events.append({"type": "not_now"})
		return events
	RunState.make_sub(off, on)
	subs_made += 1
	added_time += ClockRules.SUB_ADDED_TIME
	events.append({"type": "sub", "off": off.display_name, "on": on.display_name})
	ClockRules.tick_clock(self, events)
	return events

## The Lunge button: a RANDOM non-defending card from your hand is thrown in (and discarded).
func lunge() -> Array:
	var events := []
	if not can_lunge():
		events.append({"type": "not_now"})
		return events
	var card: ActionCard = DeckState.hand.filter(func(c): return is_lunge(c)).pick_random()
	energy -= YourBoxRules.LUNGE_COST
	DeckState.play(card)
	events.append({"type": "lunge", "card": card})
	YourBoxRules.box_challenge(self, card, lunge_chance(), YourBoxRules.LUNGE_FOUL_SHARE, true, events)
	ClockRules.tick_clock(self, events)
	return events

func take_shot() -> Array:
	var events := []
	if match_over:
		events.append({"type": "not_now"})
		return events
	if not in_their_box():
		events.append({"type": "not_now"})
		return events
	if penalty:
		return take_penalty()   ## on a penalty, the shoot button takes the penalty
	if energy < TheirBoxRules.SHOT_COST:
		events.append({"type": "no_energy"})
		return events
	energy -= TheirBoxRules.SHOT_COST
	var roll := TheirBoxRules.shot_roll()
	quality += roll
	events.append({"type": "basic_shot", "roll": roll, "quality": quality})
	TheirBoxRules.shoot(self, events)
	_check_out_of_energy(events)
	ClockRules.tick_clock(self, events)
	return events

## The penalty button: your penalty in their box. No energy, no cards.
## Scored: kick-off to them. Saved, wide or over: their ball.
func take_penalty() -> Array:
	var events := []
	if match_over or not penalty:
		events.append({"type": "not_now"})
		return events
	penalty = false
	var odds := PenaltyRules.your_penalty_odds(self)
	var result := PenaltyRules.roll_penalty(odds)
	events.append({"type": "penalty_kick", "ours": true, "result": result, "score": odds["score"]})
	if result == "goal":
		_score_goal(events)
	else:
		_turnover(events)
	ClockRules.tick_clock(self, events)
	return events

## Defending: don't challenge, let them carry on (or shoot, if they're in your box).
func let_them_through() -> Array:
	var events := []
	if match_over:
		events.append({"type": "not_now"})
		return events
	if has_ball:
		events.append({"type": "not_now"})
		return events
	elif zone == 0:
		YourBoxRules.their_move(self, events)
	else:
		_they_advance(events)
	_check_out_of_energy(events)
	ClockRules.tick_clock(self, events)
	return events

# ---------- You attacking: build-up ----------

func _play_in_build_up(card: ActionCard, events: Array) -> void:
	match card.tag:
		"pass", "dribble", "long_ball", "nutmeg", "one_two":
			_attempt_move(card, events)
			if card.tag == "one_two" and has_ball:
				_one_two_return(card, events)
		"long_shot":
			_long_shot(card, events)
		"cruyff_turn", "eye_of_the_needle":
			_straight_to_next_zone(card, events)
		_:
			events.append({"type": "wrong_phase", "card": card.display_name})

func _attempt_move(card: ActionCard, events: Array) -> void:
	var power := power_of(card)
	next_bonus = 0
	build += power
	events.append({"type": "build", "card": card.display_name, "power": power,
			"build": build, "target": target, "helpers": StackingRules.card_helpers(self, card)})
	_break_through(events)

## One-Two: the ball comes back. Draw its Draw Count of cards, each costing 0 until you play it.
func _one_two_return(card: ActionCard, events: Array) -> void:
	for i in card.draw_count:
		var drawn := DeckState.draw_free()
		if drawn != null:
			events.append({"type": "drew_free", "card": drawn.display_name})

## Cruyff Turn, Eye of the Needle: straight into the next zone, whatever the bar says. Nothing
## carries over: the next zone's bar starts empty (into their box: a chance of 0). An Overlap
## bonus is used up.
func _straight_to_next_zone(card: ActionCard, events: Array) -> void:
	next_bonus = 0
	var missing := maxi(target - build, 0)
	build = target                ## exactly full, so there's no overflow to carry
	events.append({"type": "build", "card": card.display_name, "power": missing,
			"build": build, "target": target, "helpers": []})
	_break_through(events)

## Break through as many zones as the build-up allows; any overflow carries on.
func _break_through(events: Array) -> void:
	while build >= target and zone < 4:
		var overflow := build - target
		zone += 1
		events.append({"type": "advance", "zone": ZONE_NAMES[zone], "index": zone})
		if zone == 4:
			TheirBoxRules.enter_box(self, overflow, events)
			return
		_flip_press()             ## empties the bar and reveals the new press...
		build = overflow          ## ...then the overflow goes in
		if build > 0:
			events.append({"type": "carry", "build": build, "target": target})

func _long_shot(card: ActionCard, events: Array) -> void:
	var scored := StackingRules.roll(self, card)
	events.append({"type": "long_shot", "card": card.display_name,
			"chance": roundi(card_chance(card) * 100), "helpers": lucky_helpers})
	if scored:
		_score_goal(events)
	else:
		events.append({"type": "long_shot_miss"})
		zone = 4
		_start_their_possession(events)

func _flip_press() -> void:
	build = 0
	target = _press_target()

## The press you face in the current zone, including their defence and any ability that changes it.
func _press_target() -> int:
	return roundi(strength * their_defence * PRESS_WEIGHT[zone] * StackingRules.press_multiplier(self))

## Recalculate the press (attacking) or hold (defending) mid-zone, keeping the bar's progress.
## If the new target is already reached, you break through / win the ball straight away.
func _recheck_press(events: Array) -> void:
	if zone == 4 and has_ball:
		return
	if zone == 0 and not has_ball:
		return
	if has_ball:
		var new_target := _press_target()
		if new_target == target:
			return
		target = new_target
		events.append({"type": "press_changed", "build": build, "target": target})
		_break_through(events)
	else:
		var new_target := _hold_target()
		if new_target == target:
			return
		target = new_target
		events.append({"type": "hold_changed", "build": build, "target": target})
		if build >= target:
			_win_ball(events)

## Everything that happens when you score, in one place.
func _score_goal(events: Array) -> void:
	goals += 1
	events.append({"type": "goal", "goals": goals})
	events.append_array(StackingRules.coins_for_goal(self))
	zone = 2
	_start_their_possession(events)

# ---------- Them attacking ----------

## Lump it!: boot it into their half from your box or half.
## card % for your striker holds it up and it's your ball there; otherwise it's theirs and they bring it back
## to midfield, which takes time (winding the clock down). Never into their box: winning it back
## there would be a shortcut to a shot.
func _lump_clear(card: ActionCard, events: Array) -> void:
	if zone > 1:
		events.append({"type": "wrong_phase", "card": card.display_name})
		return
	zone = 3
	events.append({"type": "lumped", "zone": ZONE_NAMES[zone], "index": zone})
	if StackingRules.roll(self, card):
		events.append({"type": "held_up", "zone": ZONE_NAMES[zone], "index": zone})
		if not lucky_helpers.is_empty():
			events.append({"type": "lucky", "helpers": lucky_helpers})   ## only thanks to luck
		_start_our_possession(events)
	else:
		zone = 2
		_flip_attack()
		_extra_minutes += ClockRules.minutes_per_action(self)   ## bringing it back up takes time
		events.append({"type": "brought_back", "zone": ZONE_NAMES[zone], "index": zone})

func _defend_build_up(card: ActionCard, events: Array) -> void:
	match card.tag:
		"tackle", "track_back":
			var power := power_of(card)
			next_bonus = 0
			build += power
			events.append({"type": "hold", "card": card.display_name, "power": power,
					"build": build, "target": target, "helpers": StackingRules.card_helpers(self, card)})
			if build >= target:
				_win_ball(events, true)
		_:
			events.append({"type": "wrong_phase", "card": card.display_name})

func _they_advance(events: Array) -> void:
	zone -= 1
	events.append({"type": "they_advance", "zone": ZONE_NAMES[zone]})
	if zone == 0:
		YourBoxRules.set_their_chance(self)
		events.append({"type": "they_in_box", "quality": quality})
	else:
		_flip_attack()

func _flip_attack() -> void:
	build = 0
	target = _hold_target()

## The hold you need in the current zone to win the ball, including their attack and abilities.
func _hold_target() -> int:
	return roundi(strength * their_attack * ATTACK_WEIGHT[zone] * StackingRules.hold_multiplier(self))

## They've scored: kick-off to you (or to them again, against a boss that takes every kick-off).
func _concede(events: Array) -> void:
	conceded += 1
	events.append({"type": "conceded", "conceded": conceded})
	zone = 2
	if StackingRules.they_kick_off(self):
		events.append({"type": "kick_off_theirs"})
		_start_their_possession(events)
	else:
		events.append({"type": "kick_off"})
		_start_our_possession(events)

# ---------- Changing possession ----------

## After every action: if you're attacking and can't do anything, you lose the ball. At 0 energy
## you keep it only if One-Two has just given you a free card to play.
## Just won it with a defending card? Then it's cleared one zone upfield instead (their ball there).
func _check_out_of_energy(events: Array) -> void:
	if not has_ball or stoppage:
		return          ## (in stoppage time, losing the ball ends the match anyway)
	var stuck := (energy == 0 or zone < 4) and not _has_playable_card()
	if not stuck:
		return
	if _clear_if_stuck and zone < 3:     ## never cleared into their box (from their half: lost there)
		_clear_it(events)
		return
	if energy > 0:
		events.append({"type": "no_options"})
	_turnover(events)

## Is there at least one card in your hand you could actually play right now?
func _has_playable_card() -> bool:
	for card in DeckState.hand:
		if can_afford(card) and can_play_here(card):
			return true
	return false

## You lose the ball where it is.
func _turnover(events: Array) -> void:
	events.append({"type": "turnover", "zone": ZONE_NAMES[zone]})
	_start_their_possession(events)

## You win the ball back where it is. by_card = a defending card won it (Tackle, Track Back,
## Swarm...): if you then can't play anything, it's cleared one zone instead of lost where it is.
func _win_ball(events: Array, by_card := false) -> void:
	events.append({"type": "won_ball", "zone": ZONE_NAMES[zone]})
	_clear_if_stuck = by_card
	_start_our_possession(events)
	_clear_if_stuck = false

## Won it, but nothing to play: cleared one zone upfield. They have it there, further from your goal.
func _clear_it(events: Array) -> void:
	zone += 1
	events.append({"type": "cleared", "zone": ZONE_NAMES[zone], "index": zone})
	_start_their_possession(events)

## Everything that happens when the ball changes hands lives in these two functions.
func _start_our_possession(events: Array) -> void:
	has_ball = true
	energy = StackingRules.fresh_energy(self)
	next_bonus = 0
	DeckState.draw(POSSESSION_DRAW)
	if zone == 4:
		TheirBoxRules.enter_box(self, 0, events)   ## won it inside their box: straight into a shooting position
	else:
		_flip_press()
	## Nothing in your hand can be played (after a goal, a save, a lunge...): you lose it
	## straight away, the same rule as the opening kick-off. Without this the game just waits.
	_check_out_of_energy(events)

func _start_their_possession(events: Array = []) -> void:
	has_ball = false
	energy = StackingRules.fresh_energy(self)
	next_bonus = 0
	DeckState.draw(POSSESSION_DRAW)
	var broke_through := false
	if nobody_back() and zone > 0:
		events.append({"type": "ran_through", "index": zone})
		## Nobody back: they break through zone by zone. Each zone still takes an action's
		## worth of time, and stops if the clock runs out before they get there.
		while zone > 0 and minute + ClockRules.minutes_per_action(self) + _extra_minutes < full_time():
			zone -= 1
			_extra_minutes += ClockRules.minutes_per_action(self)
			events.append({"type": "they_break", "zone": ZONE_NAMES[zone], "index": zone,
										"minute": min(minute + ClockRules.minutes_per_action(self) + _extra_minutes, full_time())})
		broke_through = zone == 0
	if zone == 0:
		YourBoxRules.set_their_chance(self)
		if broke_through:
			events.append({"type": "they_in_box", "quality": quality})
	else:
		_flip_attack()

# ---------- Helpers (the files in Scripts/match/ use these too) ----------

## Percentage of the cards in a pile that a value beats (uses the full deck if the pile is empty).
func _odds_to_beat(value: int, pile: Array, source: Array) -> int:
	var saves: Array = pile if not pile.is_empty() else source
	var beaten := 0
	for s in saves:
		if value > s:
			beaten += 1
	return roundi(100.0 * beaten / saves.size())

## Takes the top item from a pile, reshuffling from source when it's empty.
func _draw_from(pile: Array, source: Array):
	if pile.is_empty():
		pile.append_array(source)
		pile.shuffle()
	return pile.pop_back()

# ---------- Result and coins ----------

## The result as it COUNTS: "win", "draw" or "loss". Everything (points, coins, reward, the
## full-time banner) asks this rather than comparing the scores itself, so they always agree.
## A must-win boss (Clear It Long: win by 2) turns anything less, draws included, into a loss.
func result() -> String:
	var diff := goals - conceded
	var margin := boss.win_margin(self) if boss != null else 1
	if diff >= margin:
		return "win"
	if margin > 1:
		return "loss"           ## a must-win boss: no draws
	return "draw" if diff == 0 else "loss"

## Where this match's coins come from, one row each (zero amounts left out):
## {"count": "3" or "", "label": "Goals (10 each)", "amount": 30}.
## coins_earned() adds these up, so the rows and the total always match.
func coins_parts() -> Array:
	var parts := []
	match result():
		"win":
			parts.append({"count": "", "label": "Win", "amount": COINS_WIN})
		"draw":
			parts.append({"count": "", "label": "Draw", "amount": COINS_DRAW})
		_:
			parts.append({"count": "", "label": "Loss", "amount": COINS_LOSS})
	if goals > 0:
		parts.append({"count": str(goals), "label": "Goals (%d each)" % COINS_PER_GOAL,
				"amount": goals * COINS_PER_GOAL})
	if bonus_coins > 0:
		parts.append({"count": "", "label": "Coach bonus", "amount": bonus_coins})
	if RunState.gate_money() > 0:            ## your ground (club upgrades)
		parts.append({"count": "", "label": "Gate money", "amount": RunState.gate_money()})
	return parts

func coins_earned() -> int:
	var total := 0
	for part in coins_parts():
		total += part["amount"]
	return total


# ---------- Debug only ----------

func debug_goal() -> Array:
	var events := []
	goals += 1
	events.append({"type": "goal", "goals": goals})
	zone = 2
	_start_their_possession(events)
	ClockRules.tick_clock(self, events)
	events.append_array(StackingRules.coins_for_goal(self))
	return events

func debug_concede() -> Array:
	var events := []
	conceded += 1
	events.append({"type": "conceded", "conceded": conceded})
	zone = 2
	_start_our_possession(events)
	ClockRules.tick_clock(self, events)
	return events

func debug_full_time() -> Array:
	var events := []
	minute = full_time() - ClockRules.MINUTES_PER_ACTION
	stoppage = true        ## debug F always ends the match (no stoppage time)
	ClockRules.tick_clock(self, events)
	return events
