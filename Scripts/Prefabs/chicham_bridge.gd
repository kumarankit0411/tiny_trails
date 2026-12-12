@tool
class_name ChichamBridgePrefab
extends Node3D

## High-detail rideable Chicham Bridge (Spiti Valley, 4,145 m — Asia's Highest).
## Spans an 86 m sheer rock gorge along local Z (-43..+43) with deck top at y = 0.0:
## solid drivable deck + side walkways & safety guardrails, twin steel lattice
## suspension towers with overhead portal gantry & nameplate, twin curved steel
## gorge arch ribs + under-deck truss bracing, anchor blocks, catenary cables,
## and fluttering Himalayan prayer flags.

const SPAN_LENGTH: float = 86.0
const DECK_WIDTH: float = 6.8
const TOWER_HEIGHT: float = 15.5

@export var rebuild_trigger: bool = false:
	set(v):
		if v:
			_build_bridge()


func _ready() -> void:
	_build_bridge()


func _build_bridge() -> void:
	for child in get_children():
		child.queue_free()

	var steel_yellow := Color(0.94, 0.74, 0.18)
	var steel_red := Color(0.80, 0.22, 0.16)
	var steel_dark := Color(0.22, 0.25, 0.29)
	var concrete := Color(0.75, 0.73, 0.68)
	var asphalt := Color(0.34, 0.36, 0.39)
	var walkway_col := Color(0.62, 0.61, 0.58)
	var stripe_col := Color(0.96, 0.91, 0.72)

	var half_len := SPAN_LENGTH * 0.5
	var half_w := DECK_WIDTH * 0.5

	# 1. Drivable bridge deck (top exact at y = 0.0) + raised pedestrian side walkways.
	LowPoly.box(self, Vector3(DECK_WIDTH, 0.44, SPAN_LENGTH + 3.0), Vector3(0.0, -0.22, 0.0), asphalt, Vector3.ZERO, "BridgeDeck")
	# Subtle center dashed line + crisp side road markings.
	for sx: float in [-half_w + 0.85, half_w - 0.85]:
		LowPoly.box(self, Vector3(0.14, 0.025, SPAN_LENGTH), Vector3(sx, 0.015, 0.0), stripe_col, Vector3.ZERO, "EdgeLine")
	for di in 12:
		var dz := lerpf(-half_len + 4.0, half_len - 4.0, float(di) / 11.0)
		LowPoly.box(self, Vector3(0.12, 0.022, 2.8), Vector3(0.0, 0.014, dz), stripe_col.darkened(0.06), Vector3.ZERO, "CenterDash")
	# Raised narrow side walkways & drainage curbs along both edges.
	for sx: float in [-half_w + 0.34, half_w - 0.34]:
		LowPoly.box(self, Vector3(0.68, 0.22, SPAN_LENGTH + 2.0), Vector3(sx, 0.09, 0.0), walkway_col, Vector3.ZERO, "WalkwayCurb")

	# Under-deck longitudinal steel girders + Warren diagonal truss bracing!
	for gx: float in [-half_w + 0.5, 0.0, half_w - 0.5]:
		LowPoly.box(self, Vector3(0.36, 0.80, SPAN_LENGTH + 1.5), Vector3(gx, -0.82, 0.0), steel_dark, Vector3.ZERO, "MainGirder")
		LowPoly.box(self, Vector3(0.30, 0.32, SPAN_LENGTH), Vector3(gx, -2.05, 0.0), steel_dark, Vector3.ZERO, "BottomChord")
	var bay_count := 16
	for bi in bay_count + 1:
		var bz := lerpf(-half_len, half_len, float(bi) / float(bay_count))
		LowPoly.box(self, Vector3(DECK_WIDTH + 0.9, 0.34, 0.34), Vector3(0.0, -0.68, bz), steel_dark, Vector3.ZERO, "CrossBeam")
		LowPoly.box(self, Vector3(DECK_WIDTH + 0.4, 0.24, 0.24), Vector3(0.0, -2.05, bz), steel_dark, Vector3.ZERO, "LowerCrossBeam")
		if bi < bay_count:
			var bz_next := lerpf(-half_len, half_len, float(bi + 1) / float(bay_count))
			for sx: float in [-half_w + 0.5, half_w - 0.5]:
				var a := Vector3(sx, -0.75, bz) if bi % 2 == 0 else Vector3(sx, -2.05, bz)
				var b := Vector3(sx, -2.05, bz_next) if bi % 2 == 0 else Vector3(sx, -0.75, bz_next)
				LowPoly.capsule_between(self, a, b, 0.11, steel_yellow, "TrussDiag")

	# Solid drivable deck collider (top exact at y = 0.0) + sturdy side rail colliders.
	LowPoly.static_box(self, Vector3(DECK_WIDTH + 0.4, 0.50, SPAN_LENGTH + 4.0), Vector3(0.0, -0.25, 0.0), "DeckCollider")
	LowPoly.static_box(self, Vector3(0.55, 1.8, SPAN_LENGTH + 3.0), Vector3(-half_w - 0.15, 0.90, 0.0), "GuardColliderL")
	LowPoly.static_box(self, Vector3(0.55, 1.8, SPAN_LENGTH + 3.0), Vector3(half_w + 0.15, 0.90, 0.0), "GuardColliderR")

	# 2. Deep concrete gorge-lip abutment piers & cable anchor blocks.
	for sz: float in [-half_len - 2.2, half_len + 2.2]:
		LowPoly.box(self, Vector3(DECK_WIDTH + 3.6, 22.0, 6.4), Vector3(0.0, -11.0, sz), concrete, Vector3.ZERO, "AbutmentPier")
		LowPoly.box(self, Vector3(DECK_WIDTH + 4.0, 0.42, 6.8), Vector3(0.0, -0.35, sz), concrete.darkened(0.10), Vector3.ZERO, "AbutmentCap")
		var anchor_z := sz + (5.2 if sz > 0.0 else -5.2)
		for px: float in [-half_w - 0.95, half_w + 0.95]:
			LowPoly.box(self, Vector3(1.25, 2.4, 1.25), Vector3(px, 1.15, sz * 0.96), concrete.lightened(0.05), Vector3.ZERO, "PortalPillar")
			LowPoly.box(self, Vector3(1.40, 0.30, 1.40), Vector3(px, 2.35, sz * 0.96), steel_red, Vector3.ZERO, "PortalCap")
			# Heavy concrete cable anchor block bolted into bedrock behind each portal.
			LowPoly.box(self, Vector3(1.8, 1.6, 2.4), Vector3(px, 0.55, anchor_z), concrete.darkened(0.08), Vector3.ZERO, "CableAnchor")

	# 3. Twin yellow-and-red steel lattice suspension portal towers at both ends.
	var tower_z_list: Array[float] = [-half_len + 2.4, half_len - 2.4]
	for tz: float in tower_z_list:
		for sx: float in [-half_w - 0.32, half_w + 0.32]:
			# Twin vertical steel columns per tower leg with lattice cross-struts.
			LowPoly.box(self, Vector3(0.56, TOWER_HEIGHT, 0.52), Vector3(sx, TOWER_HEIGHT * 0.5 - 0.4, tz - 0.55), steel_yellow, Vector3.ZERO, "TowerColA")
			LowPoly.box(self, Vector3(0.56, TOWER_HEIGHT, 0.52), Vector3(sx, TOWER_HEIGHT * 0.5 - 0.4, tz + 0.55), steel_yellow, Vector3.ZERO, "TowerColB")
			LowPoly.box(self, Vector3(0.76, 0.65, 1.80), Vector3(sx, TOWER_HEIGHT - 0.35, tz), steel_red, Vector3.ZERO, "TowerSaddle")
			for ti in 5:
				var y0 := 1.4 + float(ti) * 2.7
				var y1 := y0 + 2.7
				LowPoly.box(self, Vector3(0.42, 0.22, 1.2), Vector3(sx, y0, tz), steel_dark, Vector3.ZERO, "TowerRung")
				LowPoly.capsule_between(self, Vector3(sx, y0, tz - 0.52), Vector3(sx, y1, tz + 0.52), 0.08, steel_red, "TowerLatA")
				LowPoly.capsule_between(self, Vector3(sx, y0, tz + 0.52), Vector3(sx, y1, tz - 0.52), 0.08, steel_red, "TowerLatB")
		# Overhead portal cross-beams & X-bracing.
		LowPoly.box(self, Vector3(DECK_WIDTH + 1.5, 0.72, 1.35), Vector3(0.0, TOWER_HEIGHT - 1.15, tz), steel_yellow, Vector3.ZERO, "PortalTopBeam")
		LowPoly.box(self, Vector3(DECK_WIDTH + 1.4, 0.52, 0.95), Vector3(0.0, 6.8, tz), steel_red, Vector3.ZERO, "PortalMidBeam")
		LowPoly.capsule_between(self, Vector3(-half_w - 0.2, 7.0, tz), Vector3(half_w + 0.2, TOWER_HEIGHT - 1.3, tz), 0.15, steel_yellow, "PortalBraceA")
		LowPoly.capsule_between(self, Vector3(half_w + 0.2, 7.0, tz), Vector3(-half_w - 0.2, TOWER_HEIGHT - 1.3, tz), 0.15, steel_yellow, "PortalBraceB")

	# Overhead iconic Chicham welcome gantry sign on the South tower (+Z)!
	var south_tz := half_len - 2.4
	LowPoly.box(self, Vector3(5.8, 1.25, 0.24), Vector3(0.0, 7.0, south_tz + 0.65), steel_yellow, Vector3.ZERO, "PortalBannerBorder")
	LowPoly.box(self, Vector3(5.5, 1.00, 0.28), Vector3(0.0, 7.0, south_tz + 0.67), Color(0.14, 0.16, 0.20), Vector3.ZERO, "PortalBannerFace")
	LowPoly.label(self, "CHICHAM BRIDGE  ·  4,145 m\nASIA'S HIGHEST SUSPENSION BRIDGE", Vector3(0.0, 7.02, south_tz + 0.84), 28, Color(0.99, 0.94, 0.76), Vector3.ZERO, "PortalBannerText")

	# 4. Dramatic twin curved red steel arch ribs bracing the deck deep into the gorge walls!
	var arch_segs := 18
	for side_x: float in [-half_w + 0.45, half_w - 0.45]:
		var prev_pt := Vector3.ZERO
		for i in arch_segs + 1:
			var t := float(i) / float(arch_segs)
			var az := lerpf(-half_len, half_len, t)
			var arch_y := -16.5 + sin(t * PI) * 14.5
			var pt := Vector3(side_x, arch_y, az)
			if i > 0:
				LowPoly.capsule_between(self, prev_pt, pt, 0.28, steel_red, "GorgeArchRib")
			if i > 0 and i < arch_segs and i % 2 == 0:
				LowPoly.capsule_between(self, pt, Vector3(side_x, -2.0, az), 0.15, steel_yellow, "ArchSpandrel")
			prev_pt = pt

	# 5. Painted yellow/red steel guardrails + vertical truss posts + reflector bollards.
	for sx: float in [-half_w - 0.08, half_w + 0.08]:
		LowPoly.box(self, Vector3(0.16, 0.16, SPAN_LENGTH + 1.0), Vector3(sx, 1.32, 0.0), steel_yellow, Vector3.ZERO, "TopRail")
		LowPoly.box(self, Vector3(0.13, 0.13, SPAN_LENGTH + 1.0), Vector3(sx, 0.84, 0.0), steel_red, Vector3.ZERO, "MidRail")
		LowPoly.box(self, Vector3(0.11, 0.11, SPAN_LENGTH + 1.0), Vector3(sx, 0.42, 0.0), steel_yellow, Vector3.ZERO, "LowRail")
		var post_count := 23
		for pi in post_count:
			var pz := lerpf(-half_len + 1.0, half_len - 1.0, float(pi) / float(post_count - 1))
			LowPoly.box(self, Vector3(0.15, 1.44, 0.15), Vector3(sx, 0.70, pz), steel_dark, Vector3.ZERO, "RailPost")

	# 6. Catenary main suspension cables + vertical suspender cables + fluttering Himalayan prayer flags!
	var cable_steps := 22
	for sx: float in [-half_w - 0.32, half_w + 0.32]:
		var cable_pts := PackedVector3Array()
		for i in cable_steps + 1:
			var t := float(i) / float(cable_steps)
			var cz := lerpf(-half_len + 2.4, half_len - 2.4, t)
			var sag := sin(t * PI) * 10.4
			var cy := (TOWER_HEIGHT - 0.35) - sag
			cable_pts.append(Vector3(sx, cy, cz))
			if i > 0 and i < cable_steps:
				var h_len := maxf(0.4, cy - 1.30)
				LowPoly.cylinder(self, 0.045, h_len, Vector3(sx, 1.30 + h_len * 0.5, cz), steel_dark, Vector3.ZERO, 6, "Suspender")
		LowPoly.rope(self, cable_pts, steel_dark, 0.11)

		# Backstay cables anchored from tower crowns down to concrete bedrock anchor blocks.
		LowPoly.capsule_between(self, Vector3(sx, TOWER_HEIGHT - 0.35, -half_len + 2.4), Vector3(sx, 0.9, -half_len - 7.4), 0.095, steel_dark, "BackstayN")
		LowPoly.capsule_between(self, Vector3(sx, TOWER_HEIGHT - 0.35, half_len - 2.4), Vector3(sx, 0.9, half_len + 7.4), 0.095, steel_dark, "BackstayS")

		# Double iconic rows of fluttering Spiti prayer flags along both bridge cables!
		LowPoly.prayer_flags(
			self,
			Vector3(sx, 6.2, -half_len + 4.5),
			Vector3(sx, 6.2, half_len - 4.5),
			34,
			3.2,
			"BridgeFlagsUpper"
		)
