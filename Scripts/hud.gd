extends CanvasLayer

## Hand-built HUD for the Hanle slice: place card, speed, gear, fuel,
## a controls hint, and a photo-mode overlay.

var bike
var camera

var speed_label: Label
var gear_label: Label
var surface_label: Label
var fuel_fill: ColorRect
var fuel_value: Label
var photo_ui: Control
var toast: Label
var prompt: Label
var _root: Control
var _frost_rect: ColorRect
var _frost_mat: ShaderMaterial
var _frost_intensity: float = 0.0
var _title_panel: Panel
var _place_title: Label
var _place_sub: Label
var _place_alt: Label
var _pending_location: LocationDefinition
var _speed_panel: Panel
var _fuel_panel: Panel
var _hint_label: Label
var _toast_t: float = 0.0
var _fuel_width: float = 190.0

func setup(b, cam) -> void:
	bike = b
	camera = cam
	if cam != null and cam.has_signal("photo_saved"):
		cam.photo_saved.connect(_on_photo_saved)
	if cam != null and cam.has_signal("capture_started"):
		cam.capture_started.connect(_on_capture_started)
	if cam != null and cam.has_signal("capture_finished"):
		cam.capture_finished.connect(_on_capture_finished)
	if cam != null and cam.has_signal("view_changed"):
		cam.view_changed.connect(show_toast)

func set_location(loc: LocationDefinition) -> void:
	_pending_location = loc
	_apply_location_card()

func set_frost_intensity(amount: float) -> void:
	_frost_intensity = clampf(amount, 0.0, 1.0)
	if _frost_mat != null:
		_frost_mat.set_shader_parameter("intensity", _frost_intensity)

func _ready() -> void:
	layer = 10
	_build()
	_apply_location_card()

func _build() -> void:
	_root = Control.new()
	_root.name = "HUDRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_build_frost_overlay()
	_build_place_card()
	_build_speed()
	_build_fuel()
	_build_hint()
	_build_prompt()
	_build_photo_ui()
	_build_toast()

func _build_frost_overlay() -> void:
	_frost_rect = ColorRect.new()
	_frost_rect.name = "FrostVignette"
	_frost_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frost_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frost_rect.color = Color(0.84, 0.93, 1.0, 0.0)
	var sh := load("res://Scripts/Shaders/frost_vignette.gdshader")
	if sh is Shader:
		_frost_mat = ShaderMaterial.new()
		_frost_mat.shader = sh as Shader
		_frost_mat.set_shader_parameter("intensity", 0.0)
		_frost_rect.material = _frost_mat
	_root.add_child(_frost_rect)

func _build_place_card() -> void:
	var panel := _panel(Color(0.05, 0.06, 0.08, 0.42))
	panel.position = Vector2(30, 28)
	panel.size = Vector2(380, 126)
	_root.add_child(panel)
	_title_panel = panel

	var vb := VBoxContainer.new()
	vb.position = Vector2(18, 10)
	vb.size = Vector2(344, 106)
	vb.add_theme_constant_override("separation", -2)
	panel.add_child(vb)

	_place_title = _label("HANLE", 40, Color(0.98, 0.94, 0.85))
	_place_title.add_theme_constant_override("outline_size", 8)
	_place_title.add_theme_color_override("font_outline_color", Color(0.10, 0.07, 0.04, 0.8))
	vb.add_child(_place_title)

	_place_sub = _label("Changthang  ·  Ladakh", 16, Color(0.85, 0.82, 0.73))
	vb.add_child(_place_sub)

	_place_alt = _label("4,500 m   ·   open plateau", 13, Color(0.70, 0.74, 0.70))
	vb.add_child(_place_alt)

func _apply_location_card() -> void:
	if _pending_location == null:
		return
	if _place_title != null:
		_place_title.text = _pending_location.display_name
	if _place_sub != null:
		_place_sub.text = _pending_location.subtitle
	if _place_alt != null:
		_place_alt.text = _pending_location.altitude_line()

func _build_speed() -> void:
	var panel := _panel(Color(0.05, 0.06, 0.08, 0.42))
	panel.anchor_left = 1.0
	panel.anchor_top = 1.0
	panel.anchor_right = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -262.0
	panel.offset_top = -188.0
	panel.offset_right = -30.0
	panel.offset_bottom = -30.0
	_root.add_child(panel)
	_speed_panel = panel

	speed_label = _label("0", 64, Color(0.98, 0.95, 0.88))
	speed_label.position = Vector2(0, 2)
	speed_label.size = Vector2(232, 82)
	speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speed_label.add_theme_constant_override("outline_size", 6)
	speed_label.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.04, 0.75))
	panel.add_child(speed_label)

	var unit := _label("km / h", 14, Color(0.72, 0.74, 0.70))
	unit.position = Vector2(0, 80)
	unit.size = Vector2(232, 18)
	unit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(unit)

	gear_label = _label("GEAR 1", 15, Color(0.95, 0.72, 0.28))
	gear_label.position = Vector2(0, 102)
	gear_label.size = Vector2(232, 20)
	gear_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(gear_label)

	surface_label = _label("TRACK", 12, Color(0.78, 0.80, 0.74))
	surface_label.position = Vector2(0, 126)
	surface_label.size = Vector2(232, 18)
	surface_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(surface_label)

func _build_fuel() -> void:
	var panel := _panel(Color(0.05, 0.06, 0.08, 0.42))
	panel.anchor_left = 0.0
	panel.anchor_top = 1.0
	panel.anchor_right = 0.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 30.0
	panel.offset_top = -118.0
	panel.offset_right = 290.0
	panel.offset_bottom = -30.0
	_root.add_child(panel)
	_fuel_panel = panel

	var lbl := _label("FUEL", 13, Color(0.80, 0.80, 0.73))
	lbl.position = Vector2(16, 8)
	panel.add_child(lbl)

	var track := ColorRect.new()
	track.color = Color(0.10, 0.11, 0.12, 0.75)
	track.position = Vector2(16, 34)
	track.size = Vector2(_fuel_width, 10)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(track)

	fuel_fill = ColorRect.new()
	fuel_fill.color = Color(0.95, 0.72, 0.28)
	fuel_fill.position = Vector2(0, 0)
	fuel_fill.size = Vector2(_fuel_width * 0.82, 10)
	fuel_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(fuel_fill)

	fuel_value = _label("82%", 14, Color(0.86, 0.84, 0.76))
	fuel_value.position = Vector2(212, 28)
	fuel_value.size = Vector2(46, 20)
	fuel_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	panel.add_child(fuel_value)

func _build_hint() -> void:
	var hint := _label("WASD  ride  ·  Drag  360°  ·  C  cam  ·  L  map  ·  Tab  bike  ·  G  gear  ·  B  bags  ·  K  camp  ·  N  snow  ·  T  time  ·  M  mute  ·  P  photo  ·  R  reset", 13, Color(0.86, 0.84, 0.77, 0.9))
	hint.anchor_left = 0.0
	hint.anchor_top = 1.0
	hint.anchor_right = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_top = -26.0
	hint.offset_bottom = -6.0
	hint.offset_left = 0.0
	hint.offset_right = 0.0
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_constant_override("outline_size", 5)
	hint.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.05, 0.8))
	_root.add_child(hint)
	_hint_label = hint

func _build_prompt() -> void:
	prompt = _label("", 17, Color(0.98, 0.86, 0.55))
	prompt.anchor_left = 0.0
	prompt.anchor_top = 1.0
	prompt.anchor_right = 1.0
	prompt.anchor_bottom = 1.0
	prompt.offset_top = -94.0
	prompt.offset_bottom = -64.0
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_constant_override("outline_size", 6)
	prompt.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.05, 0.85))
	prompt.visible = false
	_root.add_child(prompt)

func show_prompt(msg: String) -> void:
	if prompt == null:
		return
	if msg.is_empty():
		prompt.visible = false
	else:
		prompt.text = msg
		prompt.visible = true

func _build_photo_ui() -> void:
	photo_ui = Control.new()
	photo_ui.name = "PhotoUI"
	photo_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	photo_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	photo_ui.visible = false
	_root.add_child(photo_ui)

	var top := ColorRect.new()
	top.color = Color(0.0, 0.0, 0.0, 0.78)
	top.anchor_left = 0.0
	top.anchor_top = 0.0
	top.anchor_right = 1.0
	top.anchor_bottom = 0.0
	top.offset_bottom = 68.0
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	photo_ui.add_child(top)

	var bottom := ColorRect.new()
	bottom.color = Color(0.0, 0.0, 0.0, 0.78)
	bottom.anchor_left = 0.0
	bottom.anchor_top = 1.0
	bottom.anchor_right = 1.0
	bottom.anchor_bottom = 1.0
	bottom.offset_top = -68.0
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	photo_ui.add_child(bottom)

	var tag := _label("PHOTO  MODE", 22, Color(0.98, 0.95, 0.88))
	tag.anchor_left = 0.0
	tag.anchor_right = 1.0
	tag.offset_top = 20.0
	tag.offset_bottom = 48.0
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_constant_override("outline_size", 4)
	tag.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	photo_ui.add_child(tag)

	var instructions := _label("drag to orbit      scroll to zoom      F  capture      Esc  exit", 14, Color(0.84, 0.82, 0.76))
	instructions.anchor_left = 0.0
	instructions.anchor_top = 1.0
	instructions.anchor_right = 1.0
	instructions.anchor_bottom = 1.0
	instructions.offset_top = -50.0
	instructions.offset_bottom = -22.0
	instructions.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	photo_ui.add_child(instructions)

func _build_toast() -> void:
	toast = _label("", 18, Color(0.98, 0.95, 0.88))
	toast.anchor_left = 0.0
	toast.anchor_top = 0.0
	toast.anchor_right = 1.0
	toast.anchor_bottom = 0.0
	toast.offset_top = 176.0
	toast.offset_bottom = 208.0
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.add_theme_constant_override("outline_size", 6)
	toast.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.05, 0.85))
	toast.modulate.a = 0.0
	_root.add_child(toast)

func show_toast(msg: String) -> void:
	if toast == null:
		return
	toast.text = msg
	_toast_t = 2.4
	toast.modulate.a = 1.0

func _process(delta: float) -> void:
	if is_instance_valid(bike):
		var spd: float = bike.speed_kmh()
		if speed_label:
			speed_label.text = "%d" % int(round(spd))
		if gear_label:
			gear_label.text = "GEAR %d" % int(bike.gear)
		if surface_label and bike.current_surface is SurfaceSample:
			var surf: SurfaceSample = bike.current_surface as SurfaceSample
			surface_label.text = surf.surface_name().to_upper()
			var scol := Color(0.78, 0.80, 0.74)
			if surf.is_water():
				scol = Color(0.54, 0.88, 0.96)
			elif surf.type == SurfaceSample.Type.DEEP_SNOW:
				scol = Color(0.76, 0.90, 1.0)
			elif surf.type == SurfaceSample.Type.PACKED_SNOW:
				scol = Color(0.86, 0.94, 1.0)
			elif surf.type == SurfaceSample.Type.GRAVEL:
				scol = Color(0.86, 0.76, 0.58)
			surface_label.add_theme_color_override("font_color", scol)
		var fuel := clampf(float(bike.fuel), 0.0, 1.0)
		if fuel_fill:
			fuel_fill.size = Vector2(_fuel_width * fuel, 10)
			fuel_fill.color = Color(0.90, 0.30, 0.18) if fuel < 0.18 else Color(0.95, 0.72, 0.28)
		if fuel_value:
			fuel_value.text = "%d%%" % int(round(fuel * 100.0))

	var photo := false
	if camera != null and is_instance_valid(camera):
		photo = bool(camera.photo_active)
	if photo_ui != null:
		photo_ui.visible = photo
	if _frost_rect != null:
		_frost_rect.visible = not photo and _frost_intensity > 0.01
	if _title_panel != null:
		_title_panel.visible = not photo
	if _speed_panel != null:
		_speed_panel.visible = not photo
	if _fuel_panel != null:
		_fuel_panel.visible = not photo
	if _hint_label != null:
		_hint_label.visible = not photo
	if photo and prompt != null:
		prompt.visible = false

	if _toast_t > 0.0:
		_toast_t -= delta
		if toast:
			toast.modulate.a = clampf(_toast_t, 0.0, 1.0)
	elif toast and toast.modulate.a != 0.0:
		toast.modulate.a = 0.0

func _on_photo_saved(path: String) -> void:
	show_toast("Photo saved  ·  " + String(path).get_file())

func _on_capture_started() -> void:
	if _root != null:
		_root.visible = false

func _on_capture_finished() -> void:
	if _root != null:
		_root.visible = true

func _panel(color: Color) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(12)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
