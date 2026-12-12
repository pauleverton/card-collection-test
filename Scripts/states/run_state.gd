extends Node
## Autoload: everything that lasts for a whole run (your deck, matches played).
## Register as "RunState" in Project Settings > Globals > Autoload.
## Every card in this folder goes in the starting deck (each card's Starting Copies says how many).
const STARTING_FOLDER := "res://Resources/cards/starting_cards/"
## Rewards and the training ground offer every card in these folders.
## The upgrade folders are left out on purpose: you only get "+" cards by upgrading.
const REWARD_FOLDERS := [
	"res://Resources/cards/starting_cards/",
	"res://Resources/cards/cards_to_buy/"]
const REWARD_CHOICES := 3
const PLAYER_FOLDER := "res://Resources/players/"
const COACH_FOLDER := "res://Resources/management/"
const UPGRADE_FOLDER := "res://Resources/club_upgrades/"

## Chance of each rarity when generating a card or player (Balatro-style:
## roll the rarity first, then pick something of that rarity).
## They don't need to add up to 100: each one is "how many tickets in the hat".
const RARITY_WEIGHTS := {"common": 60, "uncommon": 25, "rare": 12, "special": 3}

var deck: Array = []
var squad: Array = []          ## players AND coaches
var team_name := ""            ## built on the main menu; "" = use the default name
## Set when a run ends: the main menu then opens the team name box straight away.
var start_with_team_name := false
const MAX_PLAYERS := 7         ## players you can OWN
## How many of your players take the pitch in one match at the start of a run (club upgrades
## add more: matchday_players()). Management don't count: they always play.
const MATCHDAY_PLAYERS := 3
## The players picked for the next match (always a subset of the players in `squad`).
var picked: Array = []
const MAX_COACHES := 2


func players() -> Array:
	return squad.filter(func(s): return s.is_player())

## Players on the pitch each match: MATCHDAY_PLAYERS plus any club upgrades.
func matchday_players() -> int:
	var total := MATCHDAY_PLAYERS
	for u in upgrades:
		total += u.extra_matchday_players
	return total

## The management team (called coaches in the code for now).
func coaches() -> Array:
	return squad.filter(func(s): return s.is_management())

## Is there room for this one? (players and management have separate limits)
func squad_full_for(staff: StaffCard) -> bool:
	if staff.is_management():
		return coaches().size() >= MAX_COACHES
	return players().size() >= MAX_PLAYERS

func _ready() -> void:
	new_run()

func new_run() -> void:
	run_seed = randi()               ## this run's own number: e.g. where each player's map pin goes
	deck.clear()
	for card in _load_folder(STARTING_FOLDER):
		for i in card.starting_copies:
			deck.append(card)
	squad.clear()
	picked.clear()
	clear_subs()
	upgrades.clear()
	board_favour = false
	team_name = ""
	start_preseason()                ## every run starts with a transfer window
	roll_training()

## Up to `count` different cards from the REWARD_FOLDERS, weighted by rarity.
## (Cards you already own can still appear: you can have several copies.)
func reward_options(count: int = REWARD_CHOICES) -> Array:
	var pool := []
	for folder in REWARD_FOLDERS:
		pool += _load_folder(folder)
	return _pick_by_rarity(pool, count)

## Load every card/staff file in a folder, skipping (with a warning) any that won't load.
## Uses ResourceLoader.list_directory, not DirAccess: in an exported game Godot renames
## .tres files, and DirAccess would find nothing. This one sees through that.
func _load_folder(folder: String) -> Array:
	var loaded := []
	for file in ResourceLoader.list_directory(folder):
		if not (file.ends_with(".tres") or file.ends_with(".res")):
			continue                     ## skips sub-folders (they end in "/") and anything else
		var res = load(folder + file)
		if res == null:
			push_warning("RunState: couldn't load %s%s, skipped" % [folder, file])
			continue
		loaded.append(res)
	return loaded

## Cards store their rarity as `card_rarity`, staff as `rarity`.
func _rarity_of(item: Resource) -> String:
	if item is ActionCard:
		return item.card_rarity
	return item.rarity

## Pick up to `count` different items. Each slot rolls a rarity first (using `weights`),
## then picks something of that rarity.
func _pick_by_rarity(items: Array, count: int, weights: Dictionary = RARITY_WEIGHTS) -> Array:
	## Sort into piles by rarity: {"common": [...], "uncommon": [...]}
	var piles := {}
	for item in items:
		var r := _rarity_of(item)
		if not piles.has(r):
			piles[r] = []
		piles[r].append(item)

	var chosen := []
	while chosen.size() < count and not piles.is_empty():
		var rarity := roll_rarity(piles.keys(), weights)
		var pile: Array = piles[rarity]
		var item = pile.pick_random()
		chosen.append(item)
		pile.erase(item)               ## no duplicates in one offer
		if pile.is_empty():
			piles.erase(rarity)        ## nothing left of that rarity: stop rolling it
	return chosen

## Pick one rarity from `available`, using `weights` (RARITY_WEIGHTS unless told otherwise).
## Only pass rarities that still have something in them.
func roll_rarity(available: Array, weights: Dictionary = RARITY_WEIGHTS) -> String:
	var total := 0
	for r in available:
		total += weights.get(r, 0)
	if total == 0:
		return available.pick_random()   ## e.g. a typo'd rarity: just pick any
	var roll := randi_range(1, total)
	for r in available:
		roll -= weights.get(r, 0)
		if roll <= 0:
			return r
	return available.back()

## A card joins your deck (reward, training). Some come as a set (eg Nutmeg: 4 copies).
func add_card(card: ActionCard) -> void:
	for i in card.copies_when_added:
		deck.append(card)
		
func remove_card(card: ActionCard) -> void:
	deck.erase(card)

func add_player(staff: StaffCard) -> void:
	squad.append(staff)
	## A new player goes straight into the team if there's room (change it on the team sheet).
	if staff.is_player() and match_players().size() < matchday_players() \
			and not (staff.is_keeper() and keeper_picked()):
		picked.append(staff)

func remove_player(staff: StaffCard) -> void:
	squad.erase(staff)
	picked.erase(staff)

## Is a keeper already in the team? (Only one can play.)
func keeper_picked() -> bool:
	return match_players().any(func(p): return p.is_keeper())

## The players actually playing the next match (picked AND still owned).
## During a match, anyone subbed off is replaced by whoever came on for him (in his place).
func match_players() -> Array:
	var on_pitch := []
	for p in picked:
		if squad.has(p):
			on_pitch.append(_after_subs(p))
	return on_pitch

## Everyone taking part in a match: the picked players plus every coach.
func match_squad() -> Array:
	return match_players() + coaches()

## Drop anyone from the team who has been sold or has no games left this season.
func tidy_picked() -> void:
	picked = match_players().filter(func(p): return LeagueState.appearances_left(p) > 0)

## Kick-off: tidy the team, then everyone still picked uses up one appearance.
func start_match_day() -> void:
	clear_subs()	
	tidy_picked()
	for p in picked:
		LeagueState.use_appearance(p)

## Staff a boss has switched off for this match (filled in by MatchRules at kick-off).
var switched_off: Array = []

## The players and coaches whose effects count in this match (picked, minus anyone switched off).
func active_players() -> Array:
	return match_players().filter(func(p): return not switched_off.has(p))

func active_coaches() -> Array:
	return coaches().filter(func(c): return not switched_off.has(c))

## Everyone whose abilities count in this match. (Adding their effects up, card boosts
## included, is in Scripts/match/rules/stacking_rules.gd.)
func active_squad() -> Array:
	return active_players() + active_coaches()
	

# ---------- Substitutes (during a match) ----------
## Who has come off, and who came on for him, in THIS match (same order: subbed_on[i] replaced
## subbed_off[i]). Never saved: quitting mid-match replays it from kick-off. `picked` doesn't
## change, so the next team sheet starts from your own pick. The match rules decide when a sub is
## allowed (MatchRules.make_sub()).
var subbed_off: Array = []
var subbed_on: Array = []

func clear_subs() -> void:
	subbed_off.clear()
	subbed_on.clear()

## Players who could come on: in the squad, not on the pitch, not already subbed off.
## (Games left and boss effects are checked by MatchRules.come_on_blocker().)
func bench() -> Array:
	var on_pitch := match_players()
	return players().filter(func(p): return not on_pitch.has(p) and not subbed_off.has(p))

## The sub itself: off goes off, on comes on in his place and uses up one of his games.
func make_sub(off: StaffCard, on: StaffCard) -> void:
	subbed_off.append(off)
	subbed_on.append(on)
	LeagueState.use_appearance(on)

## Whoever is in this player's place now (himself, or the sub who replaced him, and so on).
func _after_subs(p: StaffCard) -> StaffCard:
	while subbed_off.has(p):
		p = subbed_on[subbed_off.find(p)]
	return p

## Swap ONE deck slot for its hand-made upgraded version.
func upgrade_card(index: int) -> void:
	var card: ActionCard = deck[index]
	if card.can_upgrade():
		deck[index] = card.upgrades_to

# ---------- Transfer window (once a season, before round 1) ----------

## Player/coach prices by rarity; selling gets half. One place, so every screen agrees.
const STAFF_PRICE := {"common": 150, "uncommon": 200, "rare": 300, "special": 500}
const HUB_SCENE := "res://Scenes/hub_screen.tscn"
const TRANSFER_SCENE := "res://Scenes/transfer_window_screen.tscn"
## True from the end of a season (or the start of a run) until "Start the season".
var transfer_window_due := false

## What signing him costs (after any discount from club upgrades).
func staff_price(s: StaffCard) -> int:
	return discounted(STAFF_PRICE.get(s.rarity, 150))

## Selling always gets half the FULL price: a discount doesn't make your players worth less.
func sell_price(s: StaffCard) -> int:
	return int(STAFF_PRICE.get(s.rarity, 150) / 2.0)

## A season is about to start: fill the transfer window and send the player there next.
func start_preseason() -> void:
	open_transfer_window()
	transfer_window_due = true
	forfeits_this_season = 0

## Where to go after the menu, a match or the reward screen: the transfer window when a
## season is about to start, otherwise the hub.
func next_break_screen() -> String:
	return TRANSFER_SCENE if transfer_window_due else HUB_SCENE


## The transfer list (players and management) only exists once you've bought Scouting: its
## size comes from club upgrades (transfer_list_size()). Without Scouting 2 it only holds
## commons and uncommons.
const TRANSFER_FREE := 3          ## free agents (players only, never management)
## Free agents: commons and uncommons only, mostly common (rares and specials need Scouting 2).
const FREE_RARITY_WEIGHTS := {"common": 85, "uncommon": 15}
const RARE_RARITIES := ["rare", "special"]
const SCOUT_BASE := 25            ## the first "Scout again" in a window
const SCOUT_STEP := 10            ## each one after that costs this much more
var transfer_list: Array = []
var free_agents: Array = []
var scouts_used := 0

## Fill the window: free agents first, then the transfer list (never the same player twice).
func open_transfer_window() -> void:
	scouts_used = 0
	upgrades_bought_this_season = 0      ## the board meets again: a fresh allowance
	var players_left := _load_folder(PLAYER_FOLDER).filter(
			func(s): return not squad.has(s) and not RARE_RARITIES.has(s.rarity))
	free_agents = _pick_by_rarity(players_left, TRANSFER_FREE, FREE_RARITY_WEIGHTS)
	_roll_transfer_list()

func _roll_transfer_list() -> void:
	transfer_list = []                   ## (cleared first, so the old names can come back)
	transfer_list = _pick_by_rarity(_transfer_pool(), transfer_list_size())

## Who can turn up on the transfer list: anyone you don't own and who isn't a free agent or
## already on the list; rares and specials only with Scouting 2.
func _transfer_pool() -> Array:
	var rares := scouts_rares()
	return (_load_folder(PLAYER_FOLDER) + _load_folder(COACH_FOLDER)).filter(
			func(s): return not squad.has(s) and not free_agents.has(s) and not transfer_list.has(s) \
					and (rares or not RARE_RARITIES.has(s.rarity)))

## Scouting just bought mid-window: add names until the list is its new size (nobody already
## there moves, so the board doesn't shuffle).
func top_up_transfer_list() -> void:
	var missing := transfer_list_size() - transfer_list.size()
	if missing > 0:
		transfer_list.append_array(_pick_by_rarity(_transfer_pool(), missing))

## How many names the transfer list holds (0 until you buy Scouting).
func transfer_list_size() -> int:
	var total := 0
	for u in upgrades:
		total += u.extra_transfer_list
	return total

## Can rares and specials turn up on the transfer list? (Scouting 2)
## How built up your ground is: how many Ground upgrades you own (0 = playing in the park).
func ground_level() -> int:
	return upgrades.filter(func(u): return u.track == "Ground").size()

## Substitutions allowed in every match, from the Subs upgrades you own (0 = no subs).
func subs_allowed() -> int:
	var total := 0
	for u in upgrades:
		total += u.extra_subs
	return total
	
## Gate money after every match, from the Ground upgrades you own.
func gate_money() -> int:
	var total := 0
	for u in upgrades:
		total += u.income_per_match
	return total

func scouts_rares() -> bool:
	return upgrades.any(func(u): return u.scouts_rares)

func scout_cost() -> int:
	return SCOUT_BASE + SCOUT_STEP * scouts_used

## New names on the transfer list; free agents stay. The screen checks and takes the coins.
func scout_again() -> void:
	scouts_used += 1
	_roll_transfer_list()

# ---------- Training (between matches) ----------

const TRAINING_COST := 50
## This week's activity is picked with these weights (repeats allowed).
const TRAINING_WEIGHTS := {"new_card": 35, "upgrade": 30, "cut": 25, "duplicate": 10}
const TRAINING_NEW_CARDS := 3     ## new card week: pick 1 of this many
var training_activity := ""       ## "new_card", "upgrade", "cut" or "duplicate"

const MIN_DECK := 8               ## Cut can't take the deck below this
var week_choice := ""             ## "" = not decided yet, "train" or "rest" (reset every week)
var rest_message := ""            ## shown once on the team sheet after a rest day
var last_result := {}             ## {scored, conceded, opponent}: the match just played (reward screen)
## Cards offered on the reward screen and in a new-card training week. Rolled once (when a match
## is won, or the week starts) and saved, so reloading can't re-roll them.
var reward_offers: Array = []
var training_offers: Array = []
## The dice for the next match: picked on Kick off and saved, so quitting mid-match and
## continuing replays it with the same luck.
var match_seed := 0
## Picked once when a run starts and saved with it: things that should differ from run to run
## but stay put within a run (where each player turns up on the scouting map).
var run_seed := 0



## A new week: roll this week's activity; nothing chosen yet.
func roll_training() -> void:
	training_activity = _weighted_pick(TRAINING_WEIGHTS)
	week_choice = ""
	forfeit_reward = _weighted_pick(FORFEIT_REWARDS)   ## what forfeiting this week's match would give
	training_offers = reward_options(TRAINING_NEW_CARDS) if training_activity == "new_card" else []	

## Why this week's activity can't be done ("" = it can).
func training_blocked_reason() -> String:
	match training_activity:
		"upgrade":
			if not deck.any(func(c): return c.can_upgrade()):
				return "Nothing in your deck can be upgraded yet."
		"cut":
			if deck.size() <= MIN_DECK:
				return "Your deck can't go below %d cards." % MIN_DECK
	return ""

## One key from {key: weight}, chosen by weight.
func _weighted_pick(weights: Dictionary) -> String:
	var total := 0
	for k in weights:
		total += weights[k]
	var roll := randi_range(1, total)
	for k in weights:
		roll -= weights[k]
		if roll <= 0:
			return k
	return weights.keys().back()

## Skipping training: a random player who has played this season gets +1 game.
## Returns him, or null if everyone is fresh.
func rest_day() -> StaffCard:
	var tired := players().filter(func(player): return LeagueState.appearances_left(player) < player.max_appearances())
	if tired.is_empty():
		return null
	var p: StaffCard = tired.pick_random()
	LeagueState.give_appearance(p)
	return p

## Duplicate week: a second copy of one deck card, placed next to it.
func duplicate_card(index: int) -> void:
	deck.insert(index + 1, deck[index])
	
	
	

# ---------- After a match (played or forfeited) ----------

## Everything a result changes for the run, in one place for the match screen and a forfeit.
## `outcome` is what LeagueState.record_match_result() returned. Saves, and returns the screen
## to go to next. Don't call it when the run is over (the saved run has already been deleted).
func after_match(outcome: Dictionary, won: bool, scored: int, conceded: int, opponent: String) -> String:
	last_result = {"scored": scored, "conceded": conceded, "opponent": opponent}
	clear_subs()                             ## the next team sheet starts from your own pick again
	roll_training()                          ## a new week: this week's training activity
	if outcome["season_ended"]:
		start_preseason()                    ## promoted: the transfer window opens before the new season
	var screen := next_break_screen()
	if won:
		reward_offers = reward_options()     ## rolled now and saved: no re-rolling
		screen = "res://Scenes/reward_screen.tscn"
	SaveState.save_run(screen)
	return screen

## Is the run over after this result? Not promoted (or out of reach), or the final tournament won.
func run_over_after(outcome: Dictionary, was_final_tournament: bool) -> bool:
	return outcome["season_ended"] and (not outcome["promoted"] or was_final_tournament)

# ---------- Forfeiting a match (from the hub) ----------

## Matches you can forfeit each season (never the favourites). Tune it here.
const FORFEITS_PER_SEASON := 1
## What forfeiting can give you, rolled each week with the training activity: {reward: weight}.
const FORFEIT_REWARDS := {"coins": 50, "fresh_legs": 20, "card_upgrade": 20, "board_favour": 10}
const FORFEIT_COINS := 150
## A forfeit goes down as this score.
const FORFEIT_SCORE := Vector2i(0, 3)
var forfeits_this_season := 0
var forfeit_reward := ""                  ## this week's reward (a key of FORFEIT_REWARDS)
var board_favour := false                 ## the next club upgrade is half price

## This week's reward, or coins if it can't be used right now (nothing to upgrade, nobody tired).
func current_forfeit_reward() -> String:
	match forfeit_reward:
		"fresh_legs":
			if _tired_players().is_empty():
				return "coins"
		"card_upgrade":
			if not deck.any(func(c): return c.can_upgrade()):
				return "coins"
		"board_favour":
			if board_favour:
				return "coins"           ## already have it
		"":
			return "coins"
	return forfeit_reward

func forfeit_reward_text(reward: String) -> String:
	match reward:
		"fresh_legs":
			return "Fresh legs: everyone who's played this season gets +1 game"
		"card_upgrade":
			return "Extra training: a random card in your deck is upgraded"
		"board_favour":
			return "Board favour: your next club upgrade is half price"
	return "Compensation: %d coins" % FORFEIT_COINS

## Why this week's match can't be forfeited ("" = it can).
func forfeit_blocker() -> String:
	var opponent := LeagueState.next_opponent()
	if opponent == null:
		return "No match to forfeit"
	if opponent.is_favourite:
		return "You can't forfeit against the favourites"
	if forfeits_this_season >= FORFEITS_PER_SEASON:
		return "Already forfeited %d this season" % FORFEITS_PER_SEASON
	return ""

## Give this week's forfeit reward. Returns what happened, for the screen.
func give_forfeit_reward() -> String:
	var reward := current_forfeit_reward()
	forfeits_this_season += 1
	match reward:
		"fresh_legs":
			var tired := _tired_players()
			for p in tired:
				LeagueState.give_appearance(p)
			return "Fresh legs: %d player%s +1 game" % [tired.size(), "" if tired.size() == 1 else "s"]
		"card_upgrade":
			var options: Array = []
			for i in deck.size():
				if deck[i].can_upgrade():
					options.append(i)
			var index: int = options.pick_random()
			var before: String = deck[index].display_name
			upgrade_card(index)
			return "Extra training: %s became %s" % [before, deck[index].display_name]
		"board_favour":
			board_favour = true
			return "Board favour: your next club upgrade is half price"
	CoinState.add_coins(FORFEIT_COINS)
	return "Compensation: +%d coins" % FORFEIT_COINS

func _tired_players() -> Array:
	return players().filter(func(p): return LeagueState.appearances_left(p) < p.max_appearances())

# ---------- Club upgrades (bought in the transfer window's board meeting) ----------

var upgrades: Array = []                  ## club upgrades bought this run (saved as file paths)
## How many club upgrades the board approves each transfer window at the start of a run.
## Board upgrades add to it. (A difficulty level could change it later, in upgrades_allowed().)
const UPGRADES_PER_SEASON := 1
## "No limit" is just a number you'll never reach.
const NO_UPGRADE_LIMIT := 999
## The most any discounts can add up to, so nothing is ever free.
const MAX_DISCOUNT := 75
var upgrades_bought_this_season := 0      ## reset when the transfer window opens

## Counts what you own, so a Board upgrade works the moment you buy it.
func upgrades_allowed() -> int:
	var allowed := UPGRADES_PER_SEASON
	for u in upgrades:
		if u.no_upgrade_limit:
			return NO_UPGRADE_LIMIT
		allowed += u.extra_upgrades_per_season
	return allowed

func upgrades_unlimited() -> bool:
	return upgrades_allowed() >= NO_UPGRADE_LIMIT

func upgrades_left() -> int:
	return maxi(upgrades_allowed() - upgrades_bought_this_season, 0)

## Percent off club upgrades and transfer fees, from the club upgrades you own.
func discount_percent() -> int:
	var total := 0
	for u in upgrades:
		total += u.discount_percent
	return mini(total, MAX_DISCOUNT)

## A full price with the discount taken off, rounded to the nearest 5 coins.
## Every price that can be discounted goes through here, so what's shown is what you pay.
func discounted(full_price: int) -> int:
	if discount_percent() == 0:
		return full_price
	return int(round(full_price * (100 - discount_percent()) / 500.0)) * 5

## The board's favour (from a forfeit) halves the next one, on top of any discount.
func upgrade_price(u: ClubUpgrade) -> int:
	var price := discounted(u.price)
	if board_favour:
		price = int(round(price / 10.0)) * 5
	return price


## Every club upgrade there is, grouped by track: {"Player slots": [level 1, level 2], ...}.
func upgrade_tracks() -> Dictionary:
	var tracks := {}
	for u in _load_folder(UPGRADE_FOLDER):
		if not tracks.has(u.track):
			tracks[u.track] = []
		tracks[u.track].append(u)
	for track in tracks:
		tracks[track].sort_custom(func(a, b): return a.level < b.level)
	return tracks

## Why this upgrade can't be bought right now ("" = it can).
func upgrade_blocker(u: ClubUpgrade) -> String:
	if upgrades.has(u):
		return "Bought"
	if u.requires != null and not upgrades.has(u.requires):
		return "Needs %s first" % u.requires.display_name
	if upgrades_left() == 0:
		return "Next season"
	if not CoinState.can_afford(upgrade_price(u)):
		return "Not enough coins"
	return ""

func buy_upgrade(u: ClubUpgrade) -> void:
	CoinState.deduct_coins(upgrade_price(u))
	board_favour = false                 ## used up
	upgrades.append(u)
	upgrades_bought_this_season += 1
	
# ---------- Saving (save_state.gd decides where and when) ----------

## Write this run's deck, squad and week down. Cards and staff go in as file paths.
func save_to(cfg: ConfigFile) -> void:
	cfg.set_value("run", "deck", SaveState.paths(deck))
	cfg.set_value("run", "squad", SaveState.paths(squad))
	cfg.set_value("run", "picked", SaveState.paths(picked))
	cfg.set_value("run", "team_name", team_name)
	cfg.set_value("run", "transfer_window_due", transfer_window_due)
	cfg.set_value("run", "transfer_list", SaveState.paths(transfer_list))
	cfg.set_value("run", "free_agents", SaveState.paths(free_agents))
	cfg.set_value("run", "scouts_used", scouts_used)
	cfg.set_value("run", "training_activity", training_activity)
	cfg.set_value("run", "week_choice", week_choice)
	cfg.set_value("run", "rest_message", rest_message)
	cfg.set_value("run", "last_result", last_result)
	cfg.set_value("run", "reward_offers", SaveState.paths(reward_offers))
	cfg.set_value("run", "training_offers", SaveState.paths(training_offers))
	cfg.set_value("run", "match_seed", match_seed)
	cfg.set_value("run", "run_seed", run_seed)
	cfg.set_value("run", "upgrades", SaveState.paths(upgrades))
	cfg.set_value("run", "upgrades_bought_this_season", upgrades_bought_this_season)
	cfg.set_value("run", "forfeits_this_season", forfeits_this_season)
	cfg.set_value("run", "forfeit_reward", forfeit_reward)
	cfg.set_value("run", "board_favour", board_favour)

## Read it back (the second value in each get_value is what to use if it's missing).
func load_from(cfg: ConfigFile) -> void:
	deck = SaveState.load_paths(cfg.get_value("run", "deck", []))
	squad = SaveState.load_paths(cfg.get_value("run", "squad", []))
	picked = SaveState.load_paths(cfg.get_value("run", "picked", []))
	tidy_picked()
	team_name = cfg.get_value("run", "team_name", "")
	transfer_window_due = cfg.get_value("run", "transfer_window_due", false)
	transfer_list = SaveState.load_paths(cfg.get_value("run", "transfer_list", []))
	free_agents = SaveState.load_paths(cfg.get_value("run", "free_agents", []))
	scouts_used = cfg.get_value("run", "scouts_used", 0)
	training_activity = cfg.get_value("run", "training_activity", "")
	week_choice = cfg.get_value("run", "week_choice", "")
	rest_message = cfg.get_value("run", "rest_message", "")
	last_result = cfg.get_value("run", "last_result", {})
	reward_offers = SaveState.load_paths(cfg.get_value("run", "reward_offers", []))
	training_offers = SaveState.load_paths(cfg.get_value("run", "training_offers", []))
	match_seed = cfg.get_value("run", "match_seed", 0)
	run_seed = cfg.get_value("run", "run_seed", randi())   ## (a save from before run seeds: pick one now)
	upgrades = SaveState.load_paths(cfg.get_value("run", "upgrades", []))
	upgrades_bought_this_season = cfg.get_value("run", "upgrades_bought_this_season", 0)
	forfeits_this_season = cfg.get_value("run", "forfeits_this_season", 0)
	forfeit_reward = cfg.get_value("run", "forfeit_reward", "coins")
	board_favour = cfg.get_value("run", "board_favour", false)
