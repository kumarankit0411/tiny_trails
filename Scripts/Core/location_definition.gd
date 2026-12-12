class_name LocationDefinition
extends Resource

## Data resource describing a rideable real-world location patch.
## Keeps location metadata, region builder reference, and defaults decoupled
## from the core ride/bike/camera/HUD runtime.

@export var id: String = ""
@export var display_name: String = ""
@export var subtitle: String = ""
@export var altitude_m: int = 0
@export var tagline: String = ""
@export var screenshot_prefix: String = "ride"
@export var region_script_path: String = ""
@export var preview_image_path: String = ""
@export var supports_snow: bool = false
@export var default_time_of_day: String = "golden_hour"


func altitude_line() -> String:
	var alt_str := _format_int_with_commas(altitude_m) + " m"
	if tagline.is_empty():
		return alt_str
	return "%s   ·   %s" % [alt_str, tagline]


static func _format_int_with_commas(value: int) -> String:
	var neg := value < 0
	var digits := str(absi(value))
	var out := ""
	var count := 0
	for i in range(digits.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			out = "," + out
		out = digits[i] + out
		count += 1
	return ("-" + out) if neg else out
