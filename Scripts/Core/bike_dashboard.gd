class_name BikeDashboard
extends Node

## Renders a live, crisp, emissive ADV motorcycle instrument cluster onto the
## bike's physical 3D dashboard mesh via a SubViewport texture.
## Supports both "rectangular" (Kestrel 230 LCD) and "round" (Sherpa 450 dial)
## dash styles cleanly.

const RPM_SEGMENTS := 18

var _viewport: SubViewport
var _dash_style: String = "rectangular"
var _speed_lbl: Label
var _gear_lbl: Label
var _alt_lbl: Label
var _temp_lbl: Label
var _fuel_fill: ColorRect
var _fuel_track_w: float = 136.0
var _low_fuel_pill: Label
var _hi_beam_pill: Label
var _neutral_pill: Label
var _rpm_bars: Array[ColorRect] = []
var _rpm_arc_node: Control


func bind(dash_mesh: MeshInstance3D, style: String = "rectangular") -> void:
	_dash_style = style
	_clear_viewport()

	_viewport = SubViewport.new()
	_viewport.name = "DashViewport"
	_viewport.size = Vector2i(512, 512) if style == "round" else Vector2i(512, 256)
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.gui_disable_input = true
	add_child(_viewport)

	if style == "round":
		_build_round_ui(_viewport)
	else:
		_build_rect_ui(_viewport)

	if dash_mesh != null and is_instance_valid(dash_mesh):
		var tex := _viewport.get_texture()
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color.WHITE
		mat.albedo_texture = tex
		mat.emission_enabled = true
		mat.emission = Color.WHITE
		mat.emission_texture = tex
		mat.emission_energy_multiplier = 1.25
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.roughness = 0.25
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		dash_mesh.material_override = mat


func update_telemetry(speed_kmh: float, gear: int, rpm_norm: float, fuel: float, altitude_m: int, temp_c: float, headlight_on: bool, stopped: bool) -> void:
	if _speed_lbl != null:
		_speed_lbl.text = "%d" % int(round(speed_kmh))
	if _gear_lbl != null:
		_gear_lbl.text = "N" if stopped else str(gear)
		_gear_lbl.add_theme_color_override("font_color", Color(0.45, 0.96, 0.56) if stopped else Color(0.98, 0.80, 0.34))
	if _alt_lbl != null:
		_alt_lbl.text = "%d m" % altitude_m
	if _temp_lbl != null:
		_temp_lbl.text = "%d°C" % int(round(temp_c))

	var f := clampf(fuel, 0.0, 1.0)
	if _fuel_fill != null:
		_fuel_fill.size.x = maxf(2.0, _fuel_track_w * f)
		_fuel_fill.color = Color(0.96, 0.34, 0.22) if f < 0.20 else Color(0.56, 0.94, 0.66)

	if _low_fuel_pill != null:
		_low_fuel_pill.modulate.a = 1.0 if f < 0.20 else 0.14
	if _hi_beam_pill != null:
		_hi_beam_pill.modulate.a = 1.0 if headlight_on else 0.14
	if _neutral_pill != null:
		_neutral_pill.modulate.a = 1.0 if stopped else 0.14

	var lit_count := int(round(clampf(rpm_norm, 0.0, 1.0) * float(_rpm_bars.size())))
	for i in _rpm_bars.size():
		var bar := _rpm_bars[i]
		var ratio := float(i) / float(max(_rpm_bars.size() - 1, 1))
		var on := i < lit_count
		if ratio > 0.80:
			bar.color = Color(0.96, 0.28, 0.22) if on else Color(0.24, 0.09, 0.09)
		elif ratio > 0.56:
			bar.color = Color(0.98, 0.72, 0.22) if on else Color(0.24, 0.18, 0.08)
		else:
			bar.color = Color(0.54, 0.96, 0.66) if on else Color(0.10, 0.22, 0.16)


func _clear_viewport() -> void:
	_rpm_bars.clear()
	if _viewport != null and is_instance_valid(_viewport):
		if _viewport.get_parent() == self:
			remove_child(_viewport)
		_viewport.queue_free()
		_viewport = null


func _build_rect_ui(vp: SubViewport) -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.035, 0.075, 0.068)
	bg.size = Vector2(512, 256)
	vp.add_child(bg)

	# Subtle top bar divider.
	var top_line := ColorRect.new()
	top_line.color = Color(0.16, 0.34, 0.28)
	top_line.position = Vector2(18, 48)
	top_line.size = Vector2(476, 2)
	bg.add_child(top_line)

	# Top telemetry strip: altitude, temperature, telltales.
	_alt_lbl = _lbl("4500 m", 24, Color(0.68, 0.90, 0.78), Vector2(20, 12), Vector2(140, 32))
	bg.add_child(_alt_lbl)

	_temp_lbl = _lbl("8°C", 24, Color(0.68, 0.90, 0.78), Vector2(170, 12), Vector2(90, 32))
	bg.add_child(_temp_lbl)

	_neutral_pill = _lbl("N", 22, Color(0.42, 0.98, 0.54), Vector2(320, 12), Vector2(36, 30))
	_neutral_pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bg.add_child(_neutral_pill)

	_hi_beam_pill = _lbl("LAMP", 18, Color(0.45, 0.78, 1.0), Vector2(362, 15), Vector2(64, 28))
	_hi_beam_pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bg.add_child(_hi_beam_pill)

	_low_fuel_pill = _lbl("FUEL", 18, Color(1.0, 0.62, 0.22), Vector2(430, 15), Vector2(62, 28))
	_low_fuel_pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bg.add_child(_low_fuel_pill)

	# Center speed readout.
	_speed_lbl = _lbl("0", 104, Color(0.68, 0.98, 0.76), Vector2(18, 52), Vector2(205, 118))
	_speed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bg.add_child(_speed_lbl)

	var unit := _lbl("KM/H", 22, Color(0.44, 0.74, 0.60), Vector2(228, 124), Vector2(84, 30))
	bg.add_child(unit)

	# Gear box & fuel gauge on the right side.
	var gear_bg := ColorRect.new()
	gear_bg.color = Color(0.08, 0.16, 0.14)
	gear_bg.position = Vector2(332, 66)
	gear_bg.size = Vector2(66, 76)
	bg.add_child(gear_bg)

	var gear_tag := _lbl("GEAR", 13, Color(0.48, 0.72, 0.62), Vector2(0, 4), Vector2(66, 18))
	gear_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gear_bg.add_child(gear_tag)

	_gear_lbl = _lbl("N", 44, Color(0.45, 0.96, 0.56), Vector2(0, 22), Vector2(66, 52))
	_gear_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gear_bg.add_child(_gear_lbl)

	var fuel_tag := _lbl("FUEL", 15, Color(0.54, 0.78, 0.66), Vector2(414, 68), Vector2(80, 22))
	bg.add_child(fuel_tag)

	_fuel_track_w = 80.0
	var fuel_track := ColorRect.new()
	fuel_track.color = Color(0.10, 0.20, 0.16)
	fuel_track.position = Vector2(414, 96)
	fuel_track.size = Vector2(_fuel_track_w, 16)
	bg.add_child(fuel_track)

	_fuel_fill = ColorRect.new()
	_fuel_fill.color = Color(0.56, 0.94, 0.66)
	_fuel_fill.size = Vector2(_fuel_track_w * 0.82, 16)
	fuel_track.add_child(_fuel_fill)

	var fe_lbl := _lbl("E          F", 13, Color(0.44, 0.66, 0.56), Vector2(414, 118), Vector2(84, 20))
	bg.add_child(fe_lbl)

	# Bottom RPM segmented bar.
	var rpm_lbl := _lbl("RPM", 17, Color(0.48, 0.76, 0.62), Vector2(20, 182), Vector2(56, 24))
	bg.add_child(rpm_lbl)

	var bar_start_x := 20.0
	var total_w := 472.0
	var gap := 4.0
	var seg_w := (total_w - gap * float(RPM_SEGMENTS - 1)) / float(RPM_SEGMENTS)
	for i in RPM_SEGMENTS:
		var seg := ColorRect.new()
		seg.position = Vector2(bar_start_x + float(i) * (seg_w + gap), 210)
		var h_boost := 0.0 if i < 12 else float(i - 11) * 1.4
		seg.size = Vector2(seg_w, 26.0 + h_boost)
		seg.position.y -= h_boost
		seg.color = Color(0.10, 0.22, 0.16)
		bg.add_child(seg)
		_rpm_bars.append(seg)


func _build_round_ui(vp: SubViewport) -> void:
	# Cozy circular Tripper-style ADV cluster for Sherpa 450.
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.06, 0.08)
	bg.size = Vector2(512, 512)
	vp.add_child(bg)

	_alt_lbl = _lbl("4500 m", 26, Color(0.86, 0.82, 0.70), Vector2(130, 88), Vector2(140, 34))
	_alt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bg.add_child(_alt_lbl)

	_temp_lbl = _lbl("8°C", 26, Color(0.76, 0.86, 0.90), Vector2(276, 88), Vector2(96, 34))
	_temp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bg.add_child(_temp_lbl)

	_speed_lbl = _lbl("0", 128, Color(0.98, 0.94, 0.84), Vector2(86, 146), Vector2(340, 140))
	_speed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bg.add_child(_speed_lbl)

	var unit := _lbl("KM/H", 24, Color(0.72, 0.70, 0.62), Vector2(186, 286), Vector2(140, 30))
	unit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bg.add_child(unit)

	_gear_lbl = _lbl("N", 46, Color(0.45, 0.96, 0.56), Vector2(126, 328), Vector2(80, 56))
	_gear_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bg.add_child(_gear_lbl)

	_fuel_track_w = 132.0
	var fuel_track := ColorRect.new()
	fuel_track.color = Color(0.14, 0.16, 0.18)
	fuel_track.position = Vector2(226, 350)
	fuel_track.size = Vector2(_fuel_track_w, 16)
	bg.add_child(fuel_track)

	_fuel_fill = ColorRect.new()
	_fuel_fill.color = Color(0.95, 0.74, 0.28)
	_fuel_fill.size = Vector2(_fuel_track_w * 0.82, 16)
	fuel_track.add_child(_fuel_fill)

	_neutral_pill = _lbl("N", 22, Color(0.42, 0.98, 0.54), Vector2(166, 404), Vector2(44, 30))
	_neutral_pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bg.add_child(_neutral_pill)

	_hi_beam_pill = _lbl("LAMP", 18, Color(0.45, 0.78, 1.0), Vector2(220, 407), Vector2(72, 28))
	_hi_beam_pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bg.add_child(_hi_beam_pill)

	_low_fuel_pill = _lbl("FUEL", 18, Color(1.0, 0.62, 0.22), Vector2(298, 407), Vector2(64, 28))
	_low_fuel_pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bg.add_child(_low_fuel_pill)

	# Curved-feeling top RPM bar across the upper rim.
	var bar_start_x := 82.0
	var total_w := 348.0
	var gap := 4.0
	var seg_w := (total_w - gap * float(RPM_SEGMENTS - 1)) / float(RPM_SEGMENTS)
	for i in RPM_SEGMENTS:
		var seg := ColorRect.new()
		var t := (float(i) / float(RPM_SEGMENTS - 1)) * 2.0 - 1.0
		var arch := t * t * 34.0
		seg.position = Vector2(bar_start_x + float(i) * (seg_w + gap), 42.0 + arch)
		seg.size = Vector2(seg_w, 18.0)
		seg.color = Color(0.14, 0.18, 0.16)
		bg.add_child(seg)
		_rpm_bars.append(seg)


func _lbl(text: String, font_size: int, color: Color, pos: Vector2, sz: Vector2) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size = sz
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l
