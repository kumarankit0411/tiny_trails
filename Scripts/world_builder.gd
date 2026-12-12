extends GameSession

## Entry script for Scenes/Hanle.tscn.
## Delegates assembly and gameplay loop to GameSession + HanleRegion so the
## main scene stays backward-compatible while the architecture supports
## multiple real-world locations cleanly.


func _ready() -> void:
	initial_location_id = "hanle"
	super._ready()
