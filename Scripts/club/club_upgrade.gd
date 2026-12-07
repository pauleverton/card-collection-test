@tool
class_name ClubUpgrade
extends Resource
## Something the club buys once and keeps for the rest of the run (like Balatro's vouchers).
## Bought in the transfer window's board meeting (how many a season: RunState.upgrades_allowed()). Upgrades with the same
## Track are its levels (Player slots 1 = a 4th player, 2 = a 5th); a level can need the one
## before it. Files live in Resources/club_upgrades/ and are picked up automatically.

@export var display_name: String = ""
@export_multiline var description: String = ""
## Upgrades with the same track are shown together, in level order.
@export var track: String = ""
@export var level: int = 1
@export var price: int = 250
## Must own this one first (empty = nothing needed).
@export var requires: ClubUpgrade

@export_group("What it changes")
## Extra players on the pitch each match (on top of RunState.MATCHDAY_PLAYERS).
@export var extra_matchday_players: int = 0
## Extra names on the transfer list (a run starts with none: free agents only).
@export var extra_transfer_list: int = 0
## Rares and specials can turn up on the transfer list (otherwise commons and uncommons only).
@export var scouts_rares: bool = false
## Gate money: extra coins after every match (the Ground track), on top of what the result pays.
@export var income_per_match: int = 0
## More club upgrades allowed each transfer window (the Board track).
@export var extra_upgrades_per_season: int = 0
## No limit at all on club upgrades each window (only your coins).
@export var no_upgrade_limit: bool = false
## Percent off club upgrades and transfer fees (selling prices don't change).
@export var discount_percent: int = 0
## Substitutions you can make in every match (the Subs track).
@export var extra_subs: int = 0
