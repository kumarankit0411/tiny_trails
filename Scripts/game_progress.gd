extends Node

@export var progress_label: Label
@export var total_spots: int = 2

var discovered_spots: Dictionary = {}

func _ready() -> void:
	_update_label()

func mark_discovered(spot_id: String) -> void:
	if spot_id.is_empty() or discovered_spots.has(spot_id):
		return
	discovered_spots[spot_id] = true
	_update_label()

func _update_label() -> void:
	if not progress_label:
		return
	progress_label.text = "Spots discovered: %d / %d" % [discovered_spots.size(), total_spots]
