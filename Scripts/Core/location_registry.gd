class_name LocationRegistry
extends RefCounted

## Central catalog of available ride locations.
## New regions (e.g. Spiti Valley in Pass 15) register here cleanly.


static func get_all() -> Array[LocationDefinition]:
	return [
		hanle(),
		spiti(),
	]


static func get_by_id(location_id: String) -> LocationDefinition:
	for loc in get_all():
		if loc.id == location_id:
			return loc
	return hanle()


static func hanle() -> LocationDefinition:
	var loc := LocationDefinition.new()
	loc.id = "hanle"
	loc.display_name = "HANLE · UMLING LA"
	loc.subtitle = "Nurbu La · Chisumle · Demchok"
	loc.altitude_m = 4290
	loc.tagline = "highest motorable pass"
	loc.screenshot_prefix = "hanle"
	loc.region_script_path = "res://Scripts/Regions/hanle_region.gd"
	loc.preview_image_path = "res://Art/Maps/hanle_umling_la_demchok_map.jpg"
	loc.supports_snow = true
	loc.default_time_of_day = "golden_hour"
	return loc


static func spiti() -> LocationDefinition:
	var loc := LocationDefinition.new()
	loc.id = "spiti"
	loc.display_name = "SPITI VALLEY"
	loc.subtitle = "Kaza · Key · Chicham"
	loc.altitude_m = 3650
	loc.tagline = "gorge & gompa"
	loc.screenshot_prefix = "spiti"
	loc.region_script_path = "res://Scripts/Regions/spiti_region.gd"
	loc.preview_image_path = "res://Art/spiti_start.png"
	loc.supports_snow = true
	loc.default_time_of_day = "golden_hour"
	return loc
