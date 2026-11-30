class_name ScoutingMap
extends Resource
## A map for the transfer window's scouting scene: the picture, where our ground is on it, and
## every place a scout can find someone (so pins land on land, never in the sea). Positions are
## in the picture's own pixels. Files live in Resources/scouting/.

## Shown on the map as "COVERED: ..." (LOCAL, NATIONAL, WORLDWIDE).
@export var covered := "LOCAL"
@export var art: Texture2D
## Our ground, on the picture.
@export var home := Vector2.ZERO
## Every place a pin can go.
@export var spots := PackedVector2Array()
## Free agents are found this close to home: (nearest, furthest), in pixels.
@export var near_home := Vector2(34, 95)
## The transfer list is found at least this far from home.
@export var far_from := 60.0
