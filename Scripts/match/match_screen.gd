extends Control

@onready var hand = $Hand
@onready var info_label = $InfoLabel
@onready var pitch_strip = $Pitch
@onready var let_through_button = $LetThroughButton
@onready var shoot_button = $ShootButton
@onready var full_time_panel = $FullTimePanel
@onready var full_time_label = $FullTimePanel/VBox/FullTimeLabel
@onready var continue_button = $FullTimePanel/VBox/ContinueButton
@onready var full_time_background = $FullTimePanel/Background
@onready var commentary_headline = $CommentaryBox/VBox/Headline
@onready var commentary_log = $CommentaryBox/VBox/Log
@onready var build_bar = $BuildBar
@onready var build_label = $BuildBar/BuildLabel
const LEAGUE_TABLE := preload("res://Scenes/league_table_view.tscn")
const COINS_VIEW := preload("res://Scenes/coins_view.tscn")

var ground_view: GroundView             ## your ground round the pitch
var _goals_cheered := -1                 ## goals the crowd has already celebrated (-1 = not counted yet)
var _conceded_cheered := 0               ## their goals the away fans have already celebrated
var pitch := MatchRules.new()
var busy := false
const OPENING_HAND := 5
const MAX_REDEALS := 3        ## after this many, an unplayable hand just loses the ball
const PENALTY_SUSPENSE := 1.5  ## a penalty holds this many times longer than a normal shot
const WHISTLE_PAUSE := 1.5      ## seconds on the final score before the full-time panel
var draw_view := PileView.new()
var discard_view := PileView.new()
var box_view := BoxView.new()
var our_box_view := OurBoxView.new()   ## your box: they attack, you react
var lunge_button := Button.new()       ## your box: throw a random card in (a desperate lunge)
var swap_button := Button.new()        ## picking cards for Square ball: swap them (where Shoot goes)
var cancel_pick_button := Button.new() ## ...or change your mind (where Lunge goes)
var _energy_left := 0                  ## your energy after the card just played (for _deal_own_draws)
var _own_draws_shown := false         ## this play's own draws already dealt (_deal_own_draws)
const OWN_DRAW_PAUSE := 0.4            ## a moment to see the card you drew before the ball goes
var _picking: ActionCard = null        ## the swap card being played while you pick (null = not picking)
const LUNGE_RECT := Rect2(1588, 796, 170, 110)   ## above the action button
var scoreboard := ScoreboardView.new()
var squad_view := SquadView.new()       ## the matchday squad, down the left
var sub_panel := SubPanelView.new()     ## the bench, over the pitch, while making a sub
var _sub_off: StaffCard = null          ## who's coming off (while the panel is open)
var energy_label := Label.new()
var _sort_buttons := {}               ## "type" / "cost" -> its Button in the Sort toggle
var stage := Control.new()               ## holds the whole match screen, see _build_layout()
var _action_minute := 0                  ## the minute on the clock when you last acted (for the commentary log)
const BOX_SUSPENSE := 0.9      ## seconds on "Short pass... 30% risk" before the result
const BOX_RESULT_PAUSE := 0.8  ## seconds on "CLOSED DOWN!" / "+15!" before the screen moves on
const SWARM_EXTRA_PAUSE := 0.6 ## Swarm takes longer to play out (everyone closes in, then away)

## ---------- Layout ----------
## Everything sits on a 1920×1080 "stage" kept in the middle of the window, so a wider
## window just adds background at the sides. Each Rect2 is (left, top, width, height).
const STAGE_SIZE := Vector2(1920, 1080)
const BACKGROUND := Color("0e1812")
const SCOREBOARD_RECT := Rect2(0, 16, 1920, 170)     ## centred at the top
const ROUND_RECT := Rect2(32, 26, 420, 80)           ## league + round, top-left corner
const SQUAD_RECT := Rect2(32, 186, 300, 700)         ## players, then management, down the left (to just above the draw pile)
const BAR_RECT := Rect2(356, 186, 1208, 44)          ## build-up / hold bar, above the pitch
const PITCH_RECT := Rect2(356, 244, 1208, 522)       ## the pitch, under the bar
const BOX_RECT := Rect2(356, 186, 1208, 580)         ## the box view: bar + pitch together (no bar in the box)
const COMMENTARY_RECT := Rect2(1588, 186, 300, 580)  ## down the right
const HAND_RECT := Rect2(356, 770, 1208, 310)        ## centred under the pitch
const DRAW_RECT := Rect2(32, 898, 110, 150)          ## bottom-left
const DEV_RECT := Rect2(32, 126, 230, 44)            ## test builds: under the league and round
const ENERGY_RECT := Rect2(162, 948, 170, 60)        ## next to the draw pile
const SORT_RECT := Rect2(162, 1010, 170, 36)         ## under the energy: sort the hand by Type / Cost
const DISCARD_RECT := Rect2(1778, 898, 110, 150)     ## bottom-right
const ACTION_RECT := Rect2(1588, 918, 170, 110)      ## Shoot or Let them through (never both at once)
const BUILD_COLOUR := Color("f2b233")                ## bar: your build-up
const HOLD_COLOUR := Color("5fbf77")                 ## bar: holding their attack
const NOBODY_BACK_COLOUR := Color("e0574a")          ## bar: no defence at all
## A build-up that fell short and lost the ball: the bar fills, holds, turns red, then drains.
const FELL_SHORT_HOLD := 0.25     ## pause at the height it reached, before it turns red (seconds)
const FELL_SHORT_PAUSE := 0.6     ## red, showing how far short it was
const FELL_SHORT_DRAIN := 0.3     ## the bar emptying as they win it
var _bar_fill := StyleBoxFlat.new()                  ## the bar's coloured part, see _set_bar_colour()

## Filled in at full time by LeagueState, and read by Continue to decide where to go next.
var league_result := {}
var was_final_tournament := false
var run_over := false                 ## set at full time: the season ended without promotion, or you won it all
var next_screen := ""                 ## set at full time: where Continue goes

func _ready() -> void:
	if RunState.match_seed != 0:      ## 0 = no saved dice (e.g. this scene run on its own with F6)
		seed(RunState.match_seed)     ## same dice every time this match is played: see the team sheet's Kick off
	RunState.start_match_day()        ## uses up appearances; must run before the squad bar is built
	DeckState.start_match(RunState.deck)
	DeckState.draw(OPENING_HAND)
	pitch.start()
	hand.card_played.connect(play_card)
	hand.card_hovered.connect(box_view.preview)   ## their box: the panel previews the hovered card
	hand.card_hovered.connect(our_box_view.preview)   ## your box: the hovered card's row lights up
	hand.card_left_pile.connect(_update_piles)   ## the draw pile counts down as each card flies out
	lunge_button.mouse_entered.connect(our_box_view.preview_lunge.bind(true))
	lunge_button.mouse_exited.connect(our_box_view.preview_lunge.bind(false))
	let_through_button.pressed.connect(_on_let_through)
	lunge_button.pressed.connect(_on_lunge)
	swap_button.pressed.connect(_confirm_pick)
	cancel_pick_button.pressed.connect(_cancel_pick)
	hand.pick_changed.connect(_on_pick_changed)
	hand.pick_cancelled.connect(_cancel_pick)
	shoot_button.pressed.connect(_on_shoot)
	continue_button.pressed.connect(_on_continue)	
	squad_view.sub_pressed.connect(_open_subs)
	squad_view.off_picked.connect(_pick_off)
	sub_panel.cancelled.connect(_close_subs)
	sub_panel.confirmed.connect(_make_sub)
	UiStyle.primary(continue_button)       ## full-time: the one main action
	full_time_panel.visible = false
	_say("Kick-off against %s. Beat the Press to move up the pitch." % LeagueState.next_opponent_label())	
	var them := LeagueState.next_opponent()
	if pitch.boss != null:
		_say("★ Boss effect: %s" % Commentary.boss_text(pitch))
		if not pitch.has_ball:
			_say("They kick off. Win the ball back.")
	squad_view.build(pitch)
	_build_layout()
	_kick_off()
	
## Deal the opening hand. If none of it can be played, it goes back and is dealt again
## (up to MAX_REDEALS times). If it's still unplayable after that, you lose the ball as normal.
func _kick_off() -> void:
	busy = true
	await squad_view.drop_roulette(pitch, _say)
	await _refresh_and_wait()
	var redeals := 0
	while pitch.hand_is_unplayable() and redeals < MAX_REDEALS:
		redeals += 1
		_say("Nothing you can play. Redeal!")
		await get_tree().create_timer(hand.return_all_to(draw_view.centre())).timeout
		DeckState.redeal(OPENING_HAND)
		await _refresh_and_wait()
	busy = false
	var events := pitch.check_kick_off()
	if not events.is_empty():
		_after_action(events)
		
## Redraw the screen, then wait for any new cards to finish flying in.
func _refresh_and_wait() -> void:
	var deal_time := refresh_all()
	if deal_time > 0.0:
		await get_tree().create_timer(deal_time).timeout

# ---------- Player actions ----------

## `picked` = the cards a swap card (Square ball) sends away: null until they've been picked.
func play_card(card: ActionCard, picked: Variant = null) -> void:
	if busy: return
	if card.swap_limit() > 0 and picked == null and pitch.can_afford(card) and pitch.can_play_here(card):
		_start_pick(card)        ## pick the cards first; Swap plays it (_confirm_pick)
		return
	var gamble := Commentary.gamble_text(pitch, card)   ## worked out BEFORE the card changes the risk
	var was_in_our_box := pitch.in_our_box()
	var pops := squad_view.boost_pops(pitch, card)    ## also BEFORE: the card may move the ball out of a boost's zone
	var swapped: Array = hand.end_pick(true) if picked != null else []   ## the picked tiles
	_energy_left = pitch.energy - pitch.cost_of(card)    ## for _deal_own_draws (+ any energy it gives)
	var events := pitch.play(card, picked if picked != null else [])
	## If the card couldn't be played at all, leave it in the hand.
	if events[0]["type"] in ["not_now", "no_energy", "not_here", "wrong_side", "boss_banned"]:
		_say(Commentary.describe(pitch, events), false)
		return
	busy = true
	var fly_time: float = hand.send_to_discard(discard_view.centre())
	for tile in swapped:          ## Square ball: the cards you picked follow it to the discard pile
		hand.send_tile_to_discard(tile, discard_view.centre())
	for e in events:              ## Last ditch tackle: the cards it threw away follow it too
		if e["type"] == "thrown_away":
			for thrown_name in e["cards"]:
				for tile in hand.get_children():
					if tile.card.display_name == thrown_name:
						hand.send_tile_to_discard(tile, discard_view.centre())
						break
	get_tree().create_timer(fly_time).timeout.connect(_update_piles)
	hand.modulate = Color(1, 1, 1, 0.4)    ## dim the hand while this play resolves
	var delay := 0.0
	for pop in pops:
		pop[0].react(pop[1], delay)
		delay += SettingsState.t(pop[2])
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout   ## let the squad reactions finish first
	if events.any(func(e): return e["type"] == "switch"):
		## Switch it up: once Switch has landed, the old hand follows it to the discard pile,
		## then the new hand is dealt.
		await get_tree().create_timer(fly_time).timeout
		await get_tree().create_timer(hand.return_all_to(discard_view.centre())).timeout
		_update_piles()
	await _box_moment(gamble, events, card.tag)
	await _long_shot_moment(events)
	if was_in_our_box:
		await _our_box_moment(events)
	_after_action(events)


func _on_shoot() -> void:
	if busy: return
	if pitch.penalty:
		_take_penalty()     ## on a penalty this button takes it
		return
	var gamble := "SHOT!  Keeper dives..." if pitch.in_their_box() else ""
	var events := pitch.take_shot()
	if events[0]["type"] in ["not_now", "no_energy"]:
		gamble = ""
	busy = true
	await _box_moment(gamble, events)
	_after_action(events)

## Your penalty: a longer moment of suspense, then the result on the box drawing.
func _take_penalty() -> void:
	busy = true
	var events := pitch.take_penalty()
	if events[0]["type"] == "not_now":
		busy = false
		return
	hand.modulate = Color(1, 1, 1, 0.4)
	box_view.suspense("PENALTY...  he steps up")
	await get_tree().create_timer(SettingsState.t(BOX_SUSPENSE * PENALTY_SUSPENSE)).timeout
	var result := Commentary.box_result(events)
	box_view.flash(result["text"], result["colour"], result["kind"])
	await get_tree().create_timer(SettingsState.t(BOX_RESULT_PAUSE)).timeout
	_after_action(events)

## Lunge: a random non-defending card from your hand is thrown in. It flies to the discard,
## then the challenge plays out on the box drawing like a tackle.
func _on_lunge() -> void:
	if busy: return
	var events := pitch.lunge()
	if events[0]["type"] == "not_now":
		return
	busy = true
	hand.modulate = Color(1, 1, 1, 0.4)
	var fly_time: float = hand.send_card_to_discard(events[0]["card"], discard_view.centre())
	get_tree().create_timer(fly_time).timeout.connect(_update_piles)
	await _our_box_moment(events)
	_after_action(events)

func _on_let_through() -> void:
	if busy: return
	var was_in_our_box := pitch.in_our_box()
	var events := pitch.let_them_through()
	busy = true
	if was_in_our_box:
		await _our_box_moment(events)
	_after_action(events)
	
# ---------- Substitutes ----------

## The SUB button: pick who comes off in the squad column, who comes on in the panel.
func _open_subs() -> void:
	if busy or pitch.sub_blocker() != "":
		return
	busy = true                              ## no cards while the panel is open
	_sub_off = null
	hand.modulate = Color(1, 1, 1, 0.4)
	squad_view.start_picking(pitch)
	sub_panel.open(pitch)

func _pick_off(p: StaffCard) -> void:
	_sub_off = p
	squad_view.mark_off(p)
	sub_panel.set_off(p)

## Cancel: nothing happened, carry on.
func _close_subs() -> void:
	squad_view.stop_picking()
	sub_panel.visible = false
	hand.modulate = Color(1, 1, 1, 1)
	busy = false

## Make the sub: the board goes up, his tile takes the other's place, then play on.
func _make_sub() -> void:
	var off := _sub_off
	var on: StaffCard = sub_panel.picked_on
	if off == null or on == null:
		return
	var events := pitch.make_sub(off, on)
	if events[0]["type"] == "not_now":
		return
	squad_view.stop_picking()
	await sub_panel.board_moment(off.display_name, on.display_name)
	squad_view.replace_tile(off, on)
	_after_action(events)	


## The other team in the match just played, from this round's results.
func _opponent_name() -> String:
	for r in league_result.get("results", []):
		if r["yours"]:
			return r["away"] if r["home_i"] == LeagueState.YOU else r["home"]
	return "them"

## Every action ends here, so the screen update and the full-time check happen in one place.
func _after_action(events: Array) -> void:
	busy = true
	_own_draws_shown = false
	if events.any(func(e): return e["type"] in ["advance", "they_break", "went_back"]) or _fell_short(events) \
			or (pitch_strip.visible and events.any(func(e): return e["type"] in ["cleared", "lumped"])):
		await _replay_build(events)
	await _deal_own_draws(events)      ## (if the build-up didn't already)
	## The log in two parts: what you did, at the minute you did it; then whatever happened
	## as the clock moved on (abilities, stoppage, full time), at the new minute.
	var tick := events.find_custom(func(e): return e["type"] == "clock")
	if tick < 0:
		_say(Commentary.describe(pitch, events), true, _action_minute)
	else:
		_say(Commentary.describe(pitch, events.slice(0, tick)), true, _action_minute)
		_say(Commentary.describe(pitch, events.slice(tick)), true, events[tick]["minute"])
	for e in events:
		if e["type"] == "lucky":                   ## a rebound or penalty save only thanks to luck
			squad_view.react_helpers(e["helpers"], "LUCKY!")
	var deal_time := refresh_all()
	hand.modulate = Color(1, 1, 1, 1)      ## back to normal once it's finished
	if deal_time > 0.0:
		await get_tree().create_timer(deal_time).timeout   ## still busy while new cards fly in
	if pitch.match_over:
		await _blow_whistle()      ## a moment on the final score first
		_show_full_time()          ## stays busy: nothing can be played after the whistle
		return
	busy = false

# ---------- Sorting the hand ----------

## "Sort  Type  Cost" under the energy: the chosen one in gold. Remembered (SettingsState).
func _sort_toggle() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var label := Label.new()
	label.text = "Sort"
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", Color(1, 1, 1, 0.45))
	row.add_child(label)
	for sort in SettingsState.HAND_SORTS:
		var button := Button.new()
		button.text = sort.capitalize()
		button.flat = true
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 20)
		button.pressed.connect(_set_hand_sort.bind(sort))
		row.add_child(button)
		_sort_buttons[sort] = button
	_show_sort()
	return row

func _show_sort() -> void:
	for sort in _sort_buttons:
		var on: bool = sort == SettingsState.hand_sort
		var colour := Color("f2b233") if on else Color(1, 1, 1, 0.45)     ## gold like the energy
		for state in ["font_color", "font_hover_color", "font_pressed_color"]:
			_sort_buttons[sort].add_theme_color_override(state, colour if on or state == "font_color" else Color(1, 1, 1, 0.8))

## Re-sort the hand: the cards slide to their new places. Not mid-animation or while picking.
func _set_hand_sort(sort: String) -> void:
	if busy or sort == SettingsState.hand_sort:
		return
	SettingsState.set_hand_sort(sort)
	_show_sort()
	refresh_all()

# ---------- Picking cards to swap (Square ball) ----------

## Square ball clicked: it stays up, you click up to its Swap Up To other cards, then Swap.
## Busy meanwhile, so nothing else can be done; Cancel (or clicking it again) changes your mind.
func _start_pick(card: ActionCard) -> void:
	busy = true
	_picking = card
	hand.start_pick(card, card.swap_limit())
	shoot_button.visible = false
	let_through_button.visible = false
	lunge_button.visible = false
	swap_button.visible = true
	cancel_pick_button.visible = true
	_on_pick_changed(0)
	_say("%s: pick up to %d %s to swap." % [card.display_name, card.swap_limit(),
			"card" if card.swap_limit() == 1 else "cards"], false)

func _on_pick_changed(count: int) -> void:
	match count:
		0: swap_button.text = "KEEP
YOUR HAND"
		1: swap_button.text = "SWAP
1 card"
		_: swap_button.text = "SWAP
%d cards" % count

func _confirm_pick() -> void:
	if _picking == null:
		return
	var card := _picking
	var picked: Array = hand.picked_cards()
	_close_pick()
	play_card(card, picked)

func _cancel_pick() -> void:
	if _picking == null:
		return
	hand.end_pick(false)
	_close_pick()
	refresh_all()

func _close_pick() -> void:
	_picking = null
	swap_button.visible = false
	cancel_pick_button.visible = false
	busy = false

## Test builds: put any card into your hand (DevEditor). Not mid-animation.
func _open_hand_editor() -> void:
	if busy or pitch.match_over:
		return
	busy = true
	DevEditor.open_hand_editor(self, func():
		busy = false
		refresh_all())

## You lost the ball after a card that drew (Dribble, Retain, Switch it up...): its own cards fly
## in FIRST, so you can see what you drew and why it didn't help. The cards drawn when they win
## the ball (MatchRules.POSSESSION_DRAW) follow at the usual refresh.
func _deal_own_draws(events: Array) -> void:
	if _own_draws_shown or not events.any(func(e): return e["type"] == "turnover"):
		return
	_own_draws_shown = true
	var own := 0
	for e in events:
		if e["type"] == "boost":
			own += e.get("drew", 0)
		elif e["type"] == "switch":
			own += e["drew"]
	if own <= 0:
		return
	hand.modulate = Color(1, 1, 1, 1)
	var waiting := DeckState.drawn_since_shown
	var deal_time: float = hand.refresh(maxi(waiting - own, 0))
	## Show why nothing can be played: the energy you were left with, and every card greyed out
	## (the match has already moved on to their ball, so it can't be asked about these cards).
	for e in events:
		if e["type"] == "boost":
			_energy_left += e.get("energy", 0)
	energy_label.text = "Energy %d" % maxi(_energy_left, 0)
	for card_ui in hand.get_children():
		card_ui.set_play_state("blocked")
	await get_tree().create_timer(deal_time + SettingsState.t(OWN_DRAW_PAUSE)).timeout

## Did a card add to your build-up and then you lost the ball (out of energy / no way forward)?
func _fell_short(events: Array) -> bool:
	return events.any(func(e): return e["type"] == "build") \
			and events.any(func(e): return e["type"] == "turnover")

## Replay a build-up: fill the bar to the line, move the ball on, carry the rest. If it then fell
## short and you lost the ball, the bar holds where it got to, turns red, and drains.
func _replay_build(events: Array) -> void:
	var building := events.any(func(e): return e["type"] == "build")
	if building:
		build_bar.visible = true
		_set_bar_colour(BUILD_COLOUR)
	for e in events:
		match e["type"]:
			"build":
				await _fill_bar(min(e["build"], e["target"]), e["target"])
			"turnover":
				if building and build_bar.visible:
					await _deal_own_draws(events)   ## see what you drew, then the bar drains
					await _bar_fell_short()
			"advance":
				if e.has("index"):
					await get_tree().create_timer(SettingsState.t(0.15)).timeout
					pitch_strip.show_ball_at(e["index"])
					build_bar.value = 0
					if e["index"] == 4:
						building = false     ## into their box: no build-up bar there to fall short
					await get_tree().create_timer(SettingsState.t(0.3)).timeout
			"carry":
				await _fill_bar(e["build"], e["target"])
			"went_back":
				## Check back: the ball goes back a zone and the build-up starts again from empty.
				await get_tree().create_timer(SettingsState.t(0.15)).timeout
				pitch_strip.show_ball_at(e["index"])
				build_bar.value = 0
				await get_tree().create_timer(SettingsState.t(0.3)).timeout
			"press_changed":
				build_bar.visible = true
				_set_bar_colour(BUILD_COLOUR)
				await _fill_bar(min(e["build"], e["target"]), e["target"])
			"goal":
				_say("[color=gold][b]GOAL![/b][/color]", false)
				await get_tree().create_timer(SettingsState.t(0.8)).timeout
			"cleared":
				## Won it with nothing to play: booted one zone upfield, their ball there.
				if pitch_strip.visible:
					pitch_strip.show_their_ball_at(e["index"], "Cleared")
					await get_tree().create_timer(SettingsState.t(0.5)).timeout
			"lumped":
				## Lump it!: the ball goes long into their half...
				if pitch_strip.visible:
					pitch_strip.show_their_ball_at(e["index"], "Lumped")
					await get_tree().create_timer(SettingsState.t(0.5)).timeout
			"held_up":
				## ...and your striker holds it up (your ball there)...
				if pitch_strip.visible:
					pitch_strip.show_ball_at(e["index"])
					await get_tree().create_timer(SettingsState.t(0.4)).timeout
			"brought_back":
				## ...or they have it and bring it back to midfield.
				if pitch_strip.visible:
					pitch_strip.show_their_ball_at(e["index"], "Brought back")
					await get_tree().create_timer(SettingsState.t(0.4)).timeout
			"ran_through":
				## Their kick-off / ball won, then a break with nothing in the way.
				pitch_strip.show_their_ball_at(e["index"], "Nobody back!")
				build_bar.visible = true
				_set_bar_colour(NOBODY_BACK_COLOUR)   ## red: no defence at all
				build_bar.max_value = 1
				build_bar.value = 0
				build_label.text = "Holding 0 / 0, nobody back!"
				_say("Nobody back! It's a counter-attack!", false)
				await get_tree().create_timer(SettingsState.t(0.6)).timeout
			"they_break":
				pitch_strip.show_their_ball_at(e["index"], "Nobody back!")
				_show_info(e["minute"])
				_say("They break into %s..." % e["zone"], false)
				await get_tree().create_timer(SettingsState.t(0.45)).timeout

## The build-up wasn't enough and they've won the ball: hold, go red, drain.
func _bar_fell_short() -> void:
	await get_tree().create_timer(SettingsState.t(FELL_SHORT_HOLD)).timeout
	_set_bar_colour(NOBODY_BACK_COLOUR)
	build_label.text = "Build-up %d / %d: not enough, they win it" % [roundi(build_bar.value), roundi(build_bar.max_value)]
	await get_tree().create_timer(SettingsState.t(FELL_SHORT_PAUSE)).timeout
	var t := create_tween()
	t.tween_property(build_bar, "value", 0.0, SettingsState.t(FELL_SHORT_DRAIN))
	await t.finished

## Animate the bar up to a value against a target.
func _fill_bar(value: int, maximum: int) -> void:
	build_bar.max_value = maximum
	build_label.text = "Build-up %d / %d" % [value, maximum]
	var t := create_tween()
	t.tween_property(build_bar, "value", value, SettingsState.t(0.3))
	await t.finished

# ---------- Full time ----------

## The final whistle: score in the headline, cards fade away, short pause.
func _blow_whistle() -> void:
	_say("[color=gold][b]FULL TIME![/b]  You %d - %d %s[/color]" % [
			pitch.goals, pitch.conceded, LeagueState.next_opponent_label()], false)
	create_tween().tween_property(hand, "modulate:a", 0.0, SettingsState.t(0.6))
	await get_tree().create_timer(SettingsState.t(WHISTLE_PAUSE)).timeout

func _show_full_time() -> void:
	if full_time_panel.visible:
		return                     ## already shown: never record the result twice
	var coins := pitch.coins_earned()
	CoinState.add_coins(coins)

	## Read these BEFORE recording the result: promotion moves you to the next tournament.
	var tournament := LeagueState.current_tournament_name()
	was_final_tournament = LeagueState.is_final_tournament()
	league_result = LeagueState.record_match_result(pitch.goals, pitch.conceded, pitch.result())	
	_after_the_match()

	var result := pitch.result().to_upper()
	if result == "LOSS" and pitch.goals >= pitch.conceded:
		result = "LOSS (needed to win by %d)" % pitch.boss.win_margin(pitch)

	full_time_background.visible = true
	hand.visible = false      
	squad_view.visible = false      
	full_time_background.color = Color(0.1, 0.1, 0.1, 0.9)   # normal: dark
	var place: String = _ordinal(league_result["position"])
	var points: int = league_result["final_points"]
	var league_line := ""          ## only filled at the end of a season
	if league_result["season_ended"] and league_result["promoted"] and was_final_tournament:
		league_line = "%s champions with %d pts. YOU'VE WON EVERYTHING!" % [tournament, points]
		full_time_background.color = Color("b8902e")   # won it all: gold
		continue_button.text = "Start a new run"
	elif league_result["season_ended"] and league_result["promoted"]:
		league_line = "CHAMPIONS! Promoted from %s with %d pts!" % [tournament, points]
	elif league_result["out_of_reach"]:
		league_line = "You can't finish top any more (%s with %d pts). Only 1st goes up. RUN OVER." % [place, points]
		full_time_background.color = Color("8b1e1e")   # run over: red
		continue_button.text = "Start a new run"
	elif league_result["season_ended"]:
		league_line = "Season over: finished %s with %d pts. Only 1st goes up. RUN OVER." % [place, points]
		full_time_background.color = Color("8b1e1e")   # run over: red
		continue_button.text = "Start a new run"

	var parts := PackedStringArray()
	parts.append("FULL TIME: %s" % result)
	if league_line != "":
		parts.append(league_line)
	full_time_label.text = "\n".join(parts)
	
	var coins_view = COINS_VIEW.instantiate()
	full_time_label.add_sibling(coins_view)            ## under FULL TIME
	coins_view.show_coins(pitch.coins_parts(), coins, CoinState.coins)

	## This round's results (yours first, your name in gold), then the table.
	full_time_label.get_parent().add_theme_constant_override("separation", 24)   ## gap between text, results, table, button
	var results_view := RichTextLabel.new()
	results_view.bbcode_enabled = true
	results_view.fit_content = true                    ## grows to fit the lines
	results_view.custom_minimum_size.x = 900           ## needs a width inside the VBox
	results_view.add_theme_font_size_override("normal_font_size", 28)
	results_view.text = _results_bbcode(league_result["results"])
	coins_view.add_sibling(results_view)               ## under the coins

	var table_view = LEAGUE_TABLE.instantiate()
	results_view.add_sibling(table_view)               ## under the results, above Continue
	table_view.refresh(league_result["standings"])
	full_time_panel.modulate.a = 0.0
	full_time_panel.visible = true
	create_tween().tween_property(full_time_panel, "modulate:a", 1.0, SettingsState.t(0.4))

## The rest of this round's scores, one per line.
## "League Results:" then every score this round, yours first, your team in gold.
func _results_bbcode(results: Array) -> String:
	var lines: PackedStringArray = ["[color=#a6a6a6]League Results:[/color]"]
	var ordered := results.filter(func(r): return r["yours"]) \
			+ results.filter(func(r): return not r["yours"])
	for r in ordered:
		lines.append("%s %d - %d %s" % [
				_team_bbcode(r["home"], r["home_i"]), r["home_goals"],
				r["away_goals"], _team_bbcode(r["away"], r["away_i"])])
	return "[center]%s[/center]" % "\n".join(lines)

## Your team's name in gold (same as the table); anyone else as normal.
func _team_bbcode(team_name: String, index: int) -> String:
	if index == LeagueState.YOU:
		return "[color=#f2c14e]%s[/color]" % team_name
	return team_name

func _ordinal(n: int) -> String:
	match n:
		1: return "1st"
		2: return "2nd"
		3: return "3rd"
	return "%dth" % n

## Everything the result changes, done the moment full time is shown (not when Continue is pressed)
## and saved straight away, so quitting at full time can't undo the result.
func _after_the_match() -> void:
	run_over = RunState.run_over_after(league_result, was_final_tournament)
	if run_over:
		return                               ## CareerState.end_run() has already deleted the saved run
	next_screen = RunState.after_match(league_result, pitch.result() == "win",
			pitch.goals, pitch.conceded, _opponent_name())

func _on_continue() -> void:
	if run_over:
		## The fresh run is set up by the main menu's Kick off (main_menu._start_run).
		RunState.start_with_team_name = true     ## menu opens the name box straight away
		get_tree().change_scene_to_file("res://Scenes/main_menu.tscn")
		return
	get_tree().change_scene_to_file(next_screen)

# ---------- Screen ----------
## Build the screen: make the stage, then move every piece onto it at its Rect2 (see Layout).
## Pieces added later are drawn on top, so the hand goes last (cards hover over everything).
func _build_layout() -> void:
	$ColorRect.color = BACKGROUND
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.anchor_left = 0.5
	stage.anchor_right = 0.5
	stage.anchor_top = 0.5
	stage.anchor_bottom = 0.5
	stage.offset_left = -STAGE_SIZE.x / 2
	stage.offset_right = STAGE_SIZE.x / 2
	stage.offset_top = -STAGE_SIZE.y / 2
	stage.offset_bottom = STAGE_SIZE.y / 2
	add_child(stage)
	move_child(stage, full_time_panel.get_index())   ## behind the full-time panel

	## Top: scoreboard in the middle, league and round in the corner.
	var opponent := LeagueState.next_opponent()
	scoreboard.setup(LeagueState.your_name(),
			opponent.team_name if opponent else "Them",
			opponent != null and opponent.is_favourite)
	_place(scoreboard, SCOREBOARD_RECT)
	info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	info_label.add_theme_font_size_override("font_size", 22)
	_place(info_label, ROUND_RECT)

	## Middle: squad | bar + pitch (or the box view) | commentary.
	_place(squad_view, SQUAD_RECT)
	_place(build_bar, BAR_RECT)
	## Your ground round the pitch (it grows with the Ground upgrade); the pitch sits inside it.
	ground_view = GroundView.new()
	_place(ground_view, PITCH_RECT)
	ground_view.level = RunState.ground_level()
	_place(pitch_strip, Rect2(PITCH_RECT.position + ground_view.pitch_rect().position, ground_view.pitch_rect().size))
	stage.move_child(ground_view, mini(ground_view.get_index(), pitch_strip.get_index()))   ## behind the pitch
	pitch_strip.worn = RunState.ground_level() == 0          ## a park pitch
	_place(box_view, BOX_RECT)
	_place(our_box_view, BOX_RECT)
	_place(sub_panel, BOX_RECT)
	_style_build_bar()
	box_view.visible = false
	our_box_view.visible = false
	sub_panel.visible = false
	commentary_headline.add_theme_font_size_override("normal_font_size", 22)
	commentary_headline.fit_content = false          ## fixed height: a narrow column made it huge
	commentary_headline.custom_minimum_size.y = 110
	commentary_log.size_flags_vertical = Control.SIZE_EXPAND_FILL   ## the log fills the column
	$CommentaryBox.clip_contents = true
	_place($CommentaryBox, COMMENTARY_RECT)

	## Bottom: draw pile + energy | hand | action button + discard pile.
	draw_view.setup("Draw", Color("2f5d8a"))
	discard_view.setup("Discard", Color("5a4a3a"))
	_place(draw_view, DRAW_RECT)
	_place(discard_view, DISCARD_RECT)
	draw_view.make_clickable()
	discard_view.make_clickable()
	draw_view.clicked.connect(func(): DeckView.open(self))     ## both piles, side by side
	if DevEditor.available():                ## test builds only: any card into your hand
		_place(DevEditor.dev_button("DEV: Card to hand", _open_hand_editor), DEV_RECT)
	discard_view.clicked.connect(func(): DeckView.open(self))
	energy_label.add_theme_font_size_override("font_size", 34)
	energy_label.add_theme_color_override("font_color", Color("f2b233"))
	_place(energy_label, ENERGY_RECT)
	_place(_sort_toggle(), SORT_RECT)
	shoot_button.text = "SHOOT\n1 energy"
	UiStyle.primary(shoot_button)
	UiStyle.secondary(let_through_button)
	for button in [shoot_button, let_through_button]:
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   ## long labels wrap instead of widening
	_place(shoot_button, ACTION_RECT)
	_place(let_through_button, ACTION_RECT)
	UiStyle.secondary(lunge_button)
	lunge_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lunge_button.visible = false
	_place(lunge_button, LUNGE_RECT)
	UiStyle.primary(swap_button)
	UiStyle.secondary(cancel_pick_button)
	cancel_pick_button.text = "Cancel"
	for button in [swap_button, cancel_pick_button]:
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.visible = false
	_place(swap_button, ACTION_RECT)
	_place(cancel_pick_button, LUNGE_RECT)
	hand.custom_minimum_size = Vector2.ZERO
	_place(hand, HAND_RECT)

## The build-up / hold bar: dark track, rounded coloured fill, the numbers written inside it.
func _style_build_bar() -> void:
	build_bar.show_percentage = false
	var track := StyleBoxFlat.new()
	track.bg_color = Color("0a120d")
	track.border_color = Color("2b4232")
	track.set_border_width_all(1)
	track.set_corner_radius_all(8)
	build_bar.add_theme_stylebox_override("background", track)
	_bar_fill.set_corner_radius_all(8)
	build_bar.add_theme_stylebox_override("fill", _bar_fill)
	build_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	build_label.offset_left = 16
	build_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	build_label.add_theme_font_size_override("font_size", 20)
	build_label.add_theme_color_override("font_color", Color.WHITE)
	build_label.add_theme_constant_override("outline_size", 6)
	build_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))

func _set_bar_colour(colour: Color) -> void:
	_bar_fill.bg_color = colour

## Put a piece on the stage at a fixed place and size.
func _place(node: Control, rect: Rect2) -> void:
	if node.get_parent() == null:
		stage.add_child(node)
	elif node.get_parent() != stage:
		node.reparent(stage, false)
	node.set_anchors_preset(Control.PRESET_TOP_LEFT)
	node.position = rect.position
	node.size = rect.size

## Cards drawn but not yet in the hand (still to fly in) are counted on the draw pile until they leave it.
func _update_piles() -> void:
	draw_view.set_count(DeckState.draw_pile.size() + DeckState.drawn_since_shown + hand.dealing)
	discard_view.set_count(DeckState.discard_pile.size())
	if DeckState.take_reshuffled():
		discard_view.pulse()
		draw_view.pulse()

## Hold on the gamble, then flash the result, before the screen moves on.
## tag = the card played (pass / dribble / cross), so the box drawing can show the right move.
func _box_moment(gamble: String, events: Array, tag: String = "") -> void:
	if gamble == "":
		return
	box_view.suspense(gamble)
	await get_tree().create_timer(SettingsState.t(BOX_SUSPENSE)).timeout
	var result := Commentary.box_result(events)
	if result.is_empty():
		return
	box_view.flash(result["text"], result["colour"], result["kind"], tag)
	await get_tree().create_timer(SettingsState.t(BOX_RESULT_PAUSE)).timeout

## A long shot from outside the box: a moment of suspense, the ball flies at goal on the
## pitch, then GOAL! or WIDE! before the screen moves on.
func _long_shot_moment(events: Array) -> void:
	if not events.any(func(e): return e["type"] == "long_shot"):
		return
	_say("[b]LONG SHOT![/b]  He's gone for it...", false)
	await get_tree().create_timer(SettingsState.t(BOX_SUSPENSE)).timeout
	var scored := events.any(func(e): return e["type"] == "goal")
	var flight: float = pitch_strip.shoot(scored)
	if scored:
		_say("[color=gold][b]GOAL![/b][/color]", false)
		var shot: Dictionary = events.filter(func(e): return e["type"] == "long_shot")[0]
		for helper in squad_view.react_helpers(shot["helpers"], "LUCKY!"):   ## it only went in thanks to them
			_say("%s's luck made the difference!" % helper.display_name, false)
	await get_tree().create_timer(flight + SettingsState.t(BOX_RESULT_PAUSE)).timeout

## Your box: play out what just happened, one beat at a time, on the drawing.
## (A challenge holds on "TACKLE... 50% to win it" first, like the gamble in their box.)
## The words come from Commentary; this only decides the timing and who reacts.
func _our_box_moment(events: Array) -> void:
	for e in events:
		var wait := Commentary.our_box_suspense(e)
		if wait != "":
			our_box_view.suspense(wait)
			var hold := BOX_SUSPENSE * (PENALTY_SUSPENSE if e["type"] == "penalty_kick" else 1.0)
			await get_tree().create_timer(SettingsState.t(hold)).timeout
		var flash := Commentary.our_box_flash(e)
		if flash.is_empty():
			continue
		our_box_view.flash(flash["text"], flash["colour"], flash["kind"], flash["tag"])
		if e["type"] == "our_save":
			squad_view.react_helpers(e["helpers"], "SAVED!")   ## they made the difference
		elif e["type"] == "penalty_kick" and e["result"] == "saved":
			squad_view.react_penalty_helpers(pitch)
		var pause := BOX_RESULT_PAUSE + (SWARM_EXTRA_PAUSE if e["type"] == "swarmed" else 0.0)
		await get_tree().create_timer(SettingsState.t(pause)).timeout

func refresh_all() -> float:
	hand.draw_from = draw_view.centre()
	hand.recall_from = discard_view.centre()
	var deal_time: float = hand.refresh()
	_update_piles()
	pitch_strip.show_state(pitch)
	box_view.show_state(pitch)
	our_box_view.show_state(pitch)
	pitch_strip.visible = not box_view.visible and not our_box_view.visible   ## a box view takes the strip's place
	## Faded out, not hidden: showing a hidden ground again redraws every fan (a hitch at Four stands).
	ground_view.modulate.a = 1.0 if pitch_strip.visible else 0.0
	if _goals_cheered < 0:                   ## first look: count what's there already (a boss can start a goal up)
		_goals_cheered = pitch.goals
		_conceded_cheered = pitch.conceded
	if pitch.goals > _goals_cheered:         ## you've scored: your fans go up
		_goals_cheered = pitch.goals
		ground_view.celebrate()
	elif pitch.conceded > _conceded_cheered: ## they've scored: the away end goes up
		_conceded_cheered = pitch.conceded
		ground_view.celebrate(false)
	squad_view.show_state(pitch)             ## ability chips: ON / FROM 75' / WHEN LOSING
	_show_info(pitch.minute)
	_action_minute = pitch.minute           ## your next action happens at this minute
	shoot_button.visible = pitch.in_their_box() and not pitch.match_over
	shoot_button.text = "TAKE THE\nPENALTY" if pitch.penalty else "SHOOT\n1 energy"
	let_through_button.visible = not pitch.has_ball and not pitch.match_over
	let_through_button.text = _let_through_text()
	lunge_button.visible = pitch.can_lunge()
	if not lunge_button.visible:
		our_box_view.preview_lunge(false)   ## a hidden button can't be hovered
	lunge_button.text = "LUNGE\n1 energy"     ## like SHOOT: the odds are on its row in the panel
	for card_ui in hand.get_children():
		card_ui.show_chance(pitch.card_chance(card_ui.card))   ## Long Shot: boosted odds on the card
		card_ui.show_boost(pitch.possession_boost)            ## Gegenpress: boosted values on the cards
		if pitch.boss_bans(card_ui.card):
			card_ui.set_play_state("banned")       ## switched off by the boss effect, all match
		elif not pitch.can_play_here(card_ui.card) or not pitch.can_afford(card_ui.card):
			card_ui.set_play_state("blocked")      ## can't be played here, or not enough energy		
		elif pitch.would_succeed(card_ui.card):
			card_ui.set_play_state("through")      ## gets you through
		else:
			card_ui.set_play_state("normal")       ## playable, adds to the bar
	## The build-up / hold bar: hidden inside either box, where the chance works differently.
	build_bar.visible = not pitch.match_over and not pitch.in_their_box() and not pitch.in_our_box()
	build_bar.max_value = pitch.target
	create_tween().tween_property(build_bar, "value", pitch.build, SettingsState.t(0.3))
	if pitch.has_ball:
		_set_bar_colour(BUILD_COLOUR)
		build_label.text = "Build-up %d / %d" % [pitch.build, pitch.target]
	else:
		_set_bar_colour(HOLD_COLOUR)
		build_label.text = "Holding %d / %d" % [pitch.build, pitch.target]
		if pitch.nobody_back():
			_set_bar_colour(NOBODY_BACK_COLOUR)
			build_label.text = "Holding 0 / 0, nobody back!"
	return deal_time
	
## The Let them button: "Let them through" outside your box, their next move inside it.
func _let_through_text() -> String:
	if not pitch.in_our_box():
		return "Let them through"
	var move := pitch.next_move()
	if move.is_empty() or move["kind"] == "shot":
		return "Let them shoot"
	return "Let them %s" % move["kind"]

## Scoreboard, round and energy. Takes the minute so a replay can show the clock ticking.
func _show_info(minute: int) -> void:
	scoreboard.show_score(pitch.goals, pitch.conceded, minute, pitch.stoppage)
	info_label.text = "%s\nRound %d of %d · %s in the table" % [
			LeagueState.current_tournament_name().to_upper(),
			LeagueState.matches_played + 1, LeagueState.matches_per_season(),
			_ordinal(LeagueState.position_of(LeagueState.YOU))]
	energy_label.text = "Energy %d" % pitch.energy
		
## Show a message: the last line as the big headline, every line added to the log with the minute.
## log_it = false for things that didn't really happen (e.g. "can't play that card").
## minute = the minute to stamp in the log (-1 = the clock now).
func _say(text: String, log_it: bool = true, minute: int = -1) -> void:
	if text == "":
		return                 ## nothing happened worth a line: keep the last headline
	if minute < 0:
		minute = pitch.minute
	var stamp := "%d'" % minute
	if minute > MatchRules.MATCH_LENGTH:
		stamp = "%d+%d'" % [MatchRules.MATCH_LENGTH, minute - MatchRules.MATCH_LENGTH]   ## like the scoreboard
	var lines := text.split("\n")
	commentary_headline.text = lines[lines.size() - 1]
	## A quick "typed out" effect on the headline.
	commentary_headline.visible_ratio = 0.0
	create_tween().tween_property(commentary_headline, "visible_ratio", 1.0, SettingsState.t(0.3))
	if log_it:
		for line in lines:
			commentary_log.append_text("[color=#9a9a9a]%s[/color]  %s\n" % [stamp, line])
	
# ---------- Debug ----------

## Debug keys (editor and debug builds only):
## G = you score, C = they score, F = skip to full time,
## T = skip to the last round of this season, L = jump to 57'.
func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build() or pitch.match_over or sub_panel.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_G:
				_after_action(pitch.debug_goal())
			KEY_C:
				_after_action(pitch.debug_concede())
			KEY_F:
				_after_action(pitch.debug_full_time())
			KEY_T:
				LeagueState.debug_skip_to_last_round()
				_say("DEBUG: skipped to the last round of %s (you won the rest)." %
						LeagueState.current_tournament_name(), false)
				refresh_all()
			KEY_L:
				pitch.minute = 57
				_say("DEBUG: jumped to 57", false)
				refresh_all()
