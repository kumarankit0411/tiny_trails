@tool
class_name KeyMonasteryPrefab
extends Node3D

## Iconic tiered whitewashed Key Monastery (Key Gompa, Spiti Valley, 4,166 m).
## Cascades in stacked cubical halls, maroon shing-tsag friezes, dark-timber
## Himalayan windows, golden roof spires, stupas, and fluttering prayer flags
## down a conical rocky hill. Opens cleanly in Godot's 3D editor via @tool.

@export var rebuild_trigger: bool = false:
	set(v):
		if v:
			_build_monastery()


func _ready() -> void:
	_build_monastery()


func _build_monastery() -> void:
	for child in get_children():
		child.queue_free()

	var white := Color(0.95, 0.93, 0.88)
	var cream := Color(0.91, 0.87, 0.79)
	var warm_ochre := Color(0.84, 0.73, 0.56)
	var maroon := Color(0.50, 0.14, 0.12)
	var deep_maroon := Color(0.38, 0.11, 0.10)
	var timber := Color(0.24, 0.16, 0.11)
	var gold := Color(0.92, 0.72, 0.22)
	var stone := Color(0.56, 0.52, 0.48)
	var window_dark := Color(0.14, 0.15, 0.18)
	var warm_glow := LowPoly.emissive(Color(1.0, 0.72, 0.34), 0.95)

	# Grounded terraced stone retaining foundations stepping down the conical hill.
	LowPoly.cylinder(self, 16.5, 4.0, Vector3(0.0, -5.8, 0.0), stone.darkened(0.08), Vector3.ZERO, 12, "LowerPlinth")
	LowPoly.cylinder(self, 12.6, 4.2, Vector3(0.0, -2.2, 0.0), stone, Vector3.ZERO, 12, "MidPlinth")
	LowPoly.cylinder(self, 8.8, 3.4, Vector3(0.0, 1.0, 0.0), stone.lightened(0.05), Vector3.ZERO, 12, "UpperPlinth")

	# Tier 1 — Lower residential monk quarters wrapping the southern/eastern slopes.
	var lower_blocks: Array[Dictionary] = [
		{"pos": Vector3(-7.8, -3.2, 7.6), "size": Vector3(6.8, 4.4, 5.2), "rot": 0.32, "col": cream},
		{"pos": Vector3(0.2, -3.4, 9.6), "size": Vector3(7.4, 4.6, 5.0), "rot": -0.05, "col": white},
		{"pos": Vector3(8.2, -3.1, 7.2), "size": Vector3(6.6, 4.5, 5.4), "rot": -0.38, "col": cream},
		{"pos": Vector3(10.8, -2.8, -0.6), "size": Vector3(5.8, 4.2, 6.4), "rot": -0.18, "col": warm_ochre},
		{"pos": Vector3(-10.5, -2.9, -0.4), "size": Vector3(5.8, 4.2, 6.0), "rot": 0.22, "col": white},
		{"pos": Vector3(-6.2, -3.0, -8.2), "size": Vector3(6.8, 4.0, 5.0), "rot": -0.25, "col": cream},
		{"pos": Vector3(5.6, -3.0, -8.4), "size": Vector3(7.0, 4.0, 5.0), "rot": 0.28, "col": white},
	]
	for i in lower_blocks.size():
		var b: Dictionary = lower_blocks[i]
		_add_gompa_block(b["pos"], b["size"], float(b["rot"]), b["col"], maroon, timber, window_dark, warm_glow, i % 2 == 0, "LowerHall_%d" % i)

	# Tier 2 — Mid-level terraced assembly wings & courtyard parapets.
	var mid_blocks: Array[Dictionary] = [
		{"pos": Vector3(-5.2, 0.8, 5.4), "size": Vector3(6.4, 4.6, 5.2), "rot": 0.16, "col": white},
		{"pos": Vector3(2.8, 1.0, 6.0), "size": Vector3(7.0, 4.8, 5.0), "rot": -0.14, "col": cream},
		{"pos": Vector3(7.4, 1.2, -0.8), "size": Vector3(5.6, 4.6, 6.2), "rot": -0.08, "col": white},
		{"pos": Vector3(-7.0, 1.1, -1.2), "size": Vector3(5.6, 4.4, 6.0), "rot": 0.12, "col": cream},
		{"pos": Vector3(0.0, 1.1, -6.2), "size": Vector3(8.6, 4.5, 5.0), "rot": 0.02, "col": white},
	]
	for i in mid_blocks.size():
		var b: Dictionary = mid_blocks[i]
		_add_gompa_block(b["pos"], b["size"], float(b["rot"]), b["col"], maroon, timber, window_dark, warm_glow, i % 3 == 0, "MidHall_%d" % i)

	# Tier 3 — Upper Sanctum (Dukhang) crowning the rocky pinnacle.
	_add_gompa_block(Vector3(0.0, 5.0, 0.2), Vector3(10.8, 5.4, 8.8), 0.0, white, deep_maroon, timber, window_dark, warm_glow, true, "MainDukhang")
	# Upper golden-trimmed shrine pavilion & twin gilded Sertog roof finials.
	_add_gompa_block(Vector3(0.0, 9.2, -0.3), Vector3(6.4, 3.4, 5.4), 0.0, Color(0.97, 0.95, 0.90), maroon, timber, window_dark, warm_glow, true, "SummitShrine")
	LowPoly.box(self, Vector3(6.9, 0.34, 5.9), Vector3(0.0, 11.05, -0.3), gold, Vector3.ZERO, "GoldenCornice")

	for sx: float in [-2.1, 0.0, 2.1]:
		var h_spire := 2.4 if absf(sx) < 0.1 else 1.55
		var r_spire := 0.42 if absf(sx) < 0.1 else 0.28
		LowPoly.cylinder(self, r_spire, 0.45, Vector3(sx, 11.4, -0.3), gold, Vector3.ZERO, 10, "FinialBase")
		LowPoly.sphere(self, r_spire * 0.95, Vector3(sx, 11.95, -0.3), gold, Vector3(1.0, 1.25, 1.0), "FinialBulb")
		LowPoly.cylinder(self, 0.07, h_spire, Vector3(sx, 11.3 + h_spire * 0.5, -0.3), gold, Vector3.ZERO, 8, "FinialSpire")

	# Whitewashed hillside chortens (stupas) guarding the southern terrace.
	LowPoly.stupa(self, Vector3(-11.2, -4.6, 10.2), 0.72, "GompaStupaL")
	LowPoly.stupa(self, Vector3(11.4, -4.4, 9.6), 0.68, "GompaStupaR")

	# Prayer flag masts & fluttering lines draped radiantly off the summit.
	LowPoly.cylinder(self, 0.09, 6.2, Vector3(-12.5, -1.6, 8.5), timber, Vector3.ZERO, 8, "FlagMastL")
	LowPoly.cylinder(self, 0.09, 6.2, Vector3(12.5, -1.6, 8.2), timber, Vector3.ZERO, 8, "FlagMastR")
	LowPoly.prayer_flags(self, Vector3(-2.6, 10.6, 2.2), Vector3(-12.5, 1.2, 8.5), 14, 1.1, "SummitFlagsL")
	LowPoly.prayer_flags(self, Vector3(2.6, 10.6, 2.2), Vector3(12.5, 1.2, 8.2), 14, 1.1, "SummitFlagsR")
	LowPoly.prayer_flags(self, Vector3(-5.2, 3.2, 7.6), Vector3(5.6, 3.2, 7.4), 12, 0.75, "CourtyardFlags")

	# Warm evening lantern accent glowing softly across the upper white walls.
	var glow := OmniLight3D.new()
	glow.name = "MonasteryWarmGlow"
	glow.light_color = Color(1.0, 0.74, 0.36)
	glow.light_energy = 2.6
	glow.omni_range = 22.0
	glow.position = Vector3(0.0, 7.5, 6.8)
	add_child(glow)


func _add_gompa_block(
	pos: Vector3,
	size: Vector3,
	rot_y: float,
	wall_col: Color,
	maroon: Color,
	timber: Color,
	win_dark: Color,
	warm_glow: Material,
	lit_window: bool,
	block_name: String
) -> void:
	var root := Node3D.new()
	root.name = block_name
	root.position = pos
	root.rotation.y = rot_y
	add_child(root)

	# Whitewashed tapering hall + maroon frieze (shing-tsag) + overhanging roof slab.
	LowPoly.box(root, size, Vector3.ZERO, wall_col, Vector3.ZERO, "Walls")
	LowPoly.box(root, Vector3(size.x + 0.24, 0.42, size.z + 0.24), Vector3(0.0, size.y * 0.5 - 0.24, 0.0), maroon, Vector3.ZERO, "Frieze")
	LowPoly.box(root, Vector3(size.x + 0.42, 0.20, size.z + 0.42), Vector3(0.0, size.y * 0.5 + 0.08, 0.0), wall_col.darkened(0.14), Vector3.ZERO, "Roof")

	# Row of signature dark-framed Himalayan windows across front (+Z) & side walls.
	var cols := maxi(2, int(size.x / 2.2))
	for c in cols:
		var t := (float(c) + 0.5) / float(cols) - 0.5
		var wx := t * (size.x - 1.3)
		var wy := size.y * 0.10
		LowPoly.box(root, Vector3(0.86, 0.92, 0.14), Vector3(wx, wy, size.z * 0.5 + 0.04), timber, Vector3.ZERO, "WinFrame")
		LowPoly.box(root, Vector3(1.02, 0.16, 0.18), Vector3(wx, wy + 0.52, size.z * 0.5 + 0.06), maroon, Vector3.ZERO, "WinCrown")
		var pane := LowPoly.box(root, Vector3(0.56, 0.62, 0.16), Vector3(wx, wy, size.z * 0.5 + 0.05), win_dark, Vector3.ZERO, "WinPane")
		if lit_window and c == floori(float(cols) * 0.5):
			pane.material_override = warm_glow
