class_name RiderLoadout
extends Resource

## Stores the player's chosen bike, luggage state, and cozy riding gear.
## Passed into GameSession and BikeController and persisted in Pass 16.

@export var bike_id: String = "kestrel_230"
@export var saddlebags_loaded: bool = true

@export var helmet_style: String = "adv_peak"
@export var helmet_color: Color = Color(0.92, 0.92, 0.90)
@export var jacket_style: String = "adv_touring"
@export var jacket_color: Color = Color(0.24, 0.46, 0.36)
@export var pants_color: Color = Color(0.20, 0.21, 0.23)
@export var boots_color: Color = Color(0.28, 0.19, 0.13)
@export var gloves_color: Color = Color(0.18, 0.15, 0.12)


static func default_loadout() -> RiderLoadout:
	return RiderLoadout.new()
