class_name SnowTrail
extends MeshInstance3D

## Lightweight dynamic terrain-hugging tire track ribbon for snow riding and
## brief wet-tire tracks after exiting a river crossing.
## Automatically breaks strips when leaving snow/wet ground and fades old tracks smoothly.

const MAX_POINTS: int = 95
const STEP_DIST: float = 0.55
const TRACK_HALF_WIDTH: float = 0.17

var _points: Array[Dictionary] = []
var _imm: ImmediateMesh
var _dirty: bool = false
var _last_pos: Vector3 = Vector3.ZERO
var _has_last: bool = false


func _ready() -> void:
	name = "TireTrackTrail"
	_imm = ImmediateMesh.new()
	mesh = _imm
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = false
	material_override = mat


func clear_tracks() -> void:
	_points.clear()
	_has_last = false
	_dirty = true
	_rebuild_mesh()


func break_strip() -> void:
	_has_last = false


func add_sample(world_pos: Vector3, right_vec: Vector3, track_color: Color, max_alpha: float = 0.52) -> void:
	if _has_last and _last_pos.distance_to(world_pos) < STEP_DIST:
		return

	var connected := _has_last and _last_pos.distance_to(world_pos) < 3.5
	var p := Vector3(world_pos.x, world_pos.y + 0.078, world_pos.z)
	var r := Vector3(right_vec.x, 0.0, right_vec.z).normalized()
	if r.length_squared() < 0.001:
		r = Vector3.RIGHT

	_points.append({
		"pos": p,
		"right": r,
		"col": track_color,
		"alpha": clampf(max_alpha, 0.0, 0.85),
		"connected": connected,
		"age": 0.0,
	})
	while _points.size() > MAX_POINTS:
		_points.remove_at(0)

	_last_pos = world_pos
	_has_last = true
	_dirty = true


func _process(delta: float) -> void:
	if _points.is_empty():
		return

	var removed := false
	for i in range(_points.size() - 1, -1, -1):
		var pt: Dictionary = _points[i]
		var age: float = float(pt["age"]) + delta
		pt["age"] = age
		if age > 26.0:
			_points.remove_at(i)
			removed = true
	if removed or _dirty:
		_rebuild_mesh()
		_dirty = false


func _rebuild_mesh() -> void:
	if _imm == null:
		return
	_imm.clear_surfaces()
	var n := _points.size()
	if n < 2:
		return

	var has_tris := false
	for i in range(1, n):
		if bool(_points[i]["connected"]):
			has_tris = true
			break
	if not has_tris:
		return

	_imm.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1, n):
		var b: Dictionary = _points[i]
		if not bool(b["connected"]):
			continue
		var a: Dictionary = _points[i - 1]

		var pos_a: Vector3 = a["pos"]
		var right_a: Vector3 = a["right"]
		var col_a: Color = a["col"]
		var fade_a := _point_alpha(i - 1, n, float(a["alpha"]), float(a["age"]))

		var pos_b: Vector3 = b["pos"]
		var right_b: Vector3 = b["right"]
		var col_b: Color = b["col"]
		var fade_b := _point_alpha(i, n, float(b["alpha"]), float(b["age"]))

		var ca := Color(col_a.r, col_a.g, col_a.b, fade_a)
		var cb := Color(col_b.r, col_b.g, col_b.b, fade_b)

		var a_l := pos_a - right_a * TRACK_HALF_WIDTH
		var a_r := pos_a + right_a * TRACK_HALF_WIDTH
		var b_l := pos_b - right_b * TRACK_HALF_WIDTH
		var b_r := pos_b + right_b * TRACK_HALF_WIDTH

		_imm.surface_set_color(ca)
		_imm.surface_add_vertex(a_l)
		_imm.surface_set_color(ca)
		_imm.surface_add_vertex(a_r)
		_imm.surface_set_color(cb)
		_imm.surface_add_vertex(b_r)

		_imm.surface_set_color(ca)
		_imm.surface_add_vertex(a_l)
		_imm.surface_set_color(cb)
		_imm.surface_add_vertex(b_r)
		_imm.surface_set_color(cb)
		_imm.surface_add_vertex(b_l)

	_imm.surface_end()


func _point_alpha(idx: int, total: int, base_alpha: float, age: float) -> float:
	var tail_fade := clampf(float(idx) / maxf(float(total) * 0.25, 1.0), 0.0, 1.0)
	var age_fade := clampf(1.0 - maxf(age - 16.0, 0.0) / 10.0, 0.0, 1.0)
	return base_alpha * tail_fade * age_fade
