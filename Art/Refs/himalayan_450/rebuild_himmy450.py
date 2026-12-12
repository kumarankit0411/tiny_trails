import bpy
import bmesh
import os
import math
from mathutils import Vector, Matrix

bpy.ops.wm.read_factory_settings(use_empty=True)
in_glb = os.path.abspath("Art/Refs/himalayan_450/himmy450-segmented.glb")
out_glb = os.path.abspath("Assets/Models/Bike/himmy450_rigged.glb")

bpy.ops.import_scene.gltf(filepath=in_glb)
S = 2.24

# Exact measured wheel centers in scaled real-world glTF meters (+X left, +Y up, +Z forward)
FW_Y, FW_Z = 0.322, 0.804
RW_Y, RW_Z = 0.329, -0.733


def gltf_to_bl(gx, gy, gz):
    return Vector((gx / S, -gz / S, gy / S))


def make_mat(name, rgba, metallic=0.1, roughness=0.45):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = rgba
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness
    return mat


# --- Clean Procedural Materials (all pick up Cozy Toon cleanly in Godot!) ---
MAT_GOLD_FORK = make_mat("USD_GoldFork", (0.80, 0.63, 0.24, 1.0), metallic=0.65, roughness=0.28)
MAT_CHROME = make_mat("USD_ChromeStanchion", (0.86, 0.88, 0.90, 1.0), metallic=0.85, roughness=0.18)
MAT_MATTE_BLK = make_mat("MatteBlackHardware", (0.14, 0.15, 0.16, 1.0), metallic=0.15, roughness=0.55)
MAT_ORANGE_REF = make_mat("ForkReflector", (0.94, 0.44, 0.08, 1.0), metallic=0.05, roughness=0.25)
MAT_ROTOR_STEEL = make_mat("BrakeRotorSteel", (0.76, 0.78, 0.81, 1.0), metallic=0.80, roughness=0.25)
MAT_ROTOR_CARRIER = make_mat("BrakeRotorCarrier", (0.20, 0.21, 0.23, 1.0), metallic=0.45, roughness=0.40)
MAT_SHOCK_SPRING = make_mat("MonoshockSpring", (0.90, 0.90, 0.88, 1.0), metallic=0.20, roughness=0.35)
MAT_SHOCK_BODY = make_mat("MonoshockBody", (0.16, 0.17, 0.19, 1.0), metallic=0.40, roughness=0.45)
MAT_SPROCKET = make_mat("RearSprocketSteel", (0.52, 0.54, 0.56, 1.0), metallic=0.72, roughness=0.32)
MAT_CHAIN = make_mat("DriveChainMat", (0.28, 0.26, 0.22, 1.0), metallic=0.55, roughness=0.38)


# --- Parts to DELETE (replaced by clean precision Blender hardware!) ---
DELETE_PARTS = {
    # Messy floating dual white side shocks under seat
    "tripo_part_23", "tripo_part_24",
    # Duplicate/blobby Tripo brake discs & old sprocket
    "tripo_part_47", "tripo_part_48",
    "tripo_part_58", "tripo_part_59", "tripo_part_12",
    # Old Tripo fork tubes/sliders/reflectors/calipers/spoke-triangle (replaced by seamless telescoping USD forks!)
    "tripo_part_8", "tripo_part_36", "tripo_part_60", "tripo_part_82",
    "tripo_part_105", "tripo_part_106",
    "tripo_part_71", "tripo_part_110", "tripo_part_131", "tripo_part_133",
    "tripo_part_134", "tripo_part_146", "tripo_part_147",
}

FRONT_LOWER_PARTS = {
    "tripo_part_13",  # low black front mudguard hugging front tire
}

REAR_SWINGARM_PARTS = {
    "tripo_part_34", "tripo_part_35",  # left & right main swingarm arms
    "tripo_part_40", "tripo_part_66",  # left & right lower swingarm braces
    "tripo_part_92", "tripo_part_109", "tripo_part_139",  # rear axle blocks / bracket
}


def classify_obj(o):
    if o.name in DELETE_PARTS:
        return "DELETE"
    pts = [o.matrix_world @ v.co for v in o.data.vertices]
    if not pts:
        return "Body"
    xs = [p.x * S for p in pts]
    ys = [p.z * S for p in pts]
    zs = [-p.y * S for p in pts]
    min_x, max_x = min(xs), max(xs)
    min_y, max_y = min(ys), max(ys)
    min_z, max_z = min(zs), max(zs)
    mx = sum(xs) / len(xs)
    my = sum(ys) / len(ys)
    mz = sum(zs) / len(zs)
    max_abs_x = max(abs(min_x), abs(max_x))

    if o.name in {"tripo_part_3", "tripo_part_30"}:
        return "FrontWheel"
    if o.name in FRONT_LOWER_PARTS:
        return "FrontForkLower"
    if o.name in REAR_SWINGARM_PARTS:
        return "RearSwingarm"
    if o.name in {"tripo_part_2", "tripo_part_29"}:
        return "RearWheel"
    if o.name in {
        "tripo_part_20", "tripo_part_21", "tripo_part_42", "tripo_part_43",
        "tripo_part_5", "tripo_part_84", "tripo_part_16"
    }:
        return "Body"
    if o.name in {"tripo_part_1", "tripo_part_7", "tripo_part_9", "tripo_part_15", "tripo_part_25"}:
        return "FrontSteer"

    # Delete tiny leftover fragments inside deleted fork tube / brake caliper zones
    if min_z > 0.56 and max_y < 0.64 and min_y > 0.18 and max_abs_x < 0.17 and len(o.data.polygons) < 55:
        return "DELETE"

    # 1. Front wheel sub-parts (spokes/rim)
    max_df = max(math.hypot(y - FW_Y, z - FW_Z) for y, z in zip(ys, zs))
    if max_df < 0.345 and max_abs_x < 0.060 and max_y < 0.645:
        return "FrontWheel"

    # 2. Rear wheel sub-parts (spokes/rim)
    max_dr = max(math.hypot(y - RW_Y, z - RW_Z) for y, z in zip(ys, zs))
    if max_dr < 0.345 and max_abs_x < 0.072 and max_y < 0.660 and min_z > -1.07 and max_z < -0.40:
        if not (max_z > -0.48 and abs(mx) > 0.055):
            return "RearWheel"

    # 3. FrontSteer sub-parts (keep anything extending back onto the tank min_z < 0.25 on Body!)
    if min_z < 0.25:
        return "Body"
    if my >= 1.03 and mz > 0.26:
        return "FrontSteer"
    z_rake = 0.435 + max(0.0, 1.05 - my) * 0.28
    if mz > z_rake and abs(mx) < 0.175 and my >= 0.20:
        if not (abs(mx) > 0.155 and 0.68 <= my <= 1.02 and mz < 0.62):
            return "FrontSteer"

    return "Body"


groups = {"Body": [], "FrontSteer": [], "FrontForkLower": [], "FrontWheel": [], "RearSwingarm": [], "RearWheel": []}
deleted_count = 0
for o in list(bpy.data.objects):
    if o.type == "MESH":
        cat = classify_obj(o)
        if cat == "DELETE":
            bpy.data.objects.remove(o, do_unlink=True)
            deleted_count += 1
        else:
            groups[cat].append(o)

print("Deleted messy Tripo parts:", deleted_count)


# ==============================================================================
# PRECISION BLENDER HARDWARE BUILDERS (all coords in scaled glTF meters!)
# ==============================================================================

def create_cylinder_between(name, p1_g, p2_g, radius_m, segs, mat):
    p1 = gltf_to_bl(*p1_g)
    p2 = gltf_to_bl(*p2_g)
    vec = p2 - p1
    length = vec.length
    mid = (p1 + p2) * 0.5
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm, cap_ends=True, cap_tris=False, segments=segs,
        radius1=radius_m / S, radius2=radius_m / S, depth=length
    )
    rot = Vector((0, 0, 1)).rotation_difference(vec.normalized()).to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=Matrix.Translation(mid) @ rot, verts=bm.verts)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat)
    for p in mesh.polygons:
        p.use_smooth = True
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def create_box_aligned(name, center_g, size_g, p1_g, p2_g, mat):
    p1 = gltf_to_bl(*p1_g)
    p2 = gltf_to_bl(*p2_g)
    axis_z = (p2 - p1).normalized()
    axis_x = Vector((1, 0, 0))
    axis_y = axis_z.cross(axis_x).normalized()
    rot = Matrix((axis_x, axis_y, axis_z)).transposed().to_4x4()
    c = gltf_to_bl(*center_g)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    scale_m = Matrix.Diagonal((size_g[0] / S, size_g[2] / S, size_g[1] / S, 1.0))
    bmesh.ops.transform(bm, matrix=Matrix.Translation(c) @ rot @ scale_m, verts=bm.verts)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def create_drilled_brake_rotor(name, x_g, y_g, z_g, r_outer, r_inner, r_hub, thickness, n_holes, mat_steel, mat_carrier):
    """Creates a crisp, round drilled brake disc with REAL punched-through cooling holes + inner spider."""
    # Build in local YZ-plane (rotor lies in X = const plane!) around origin, then translate to (x_g, y_g, z_g).
    # 1. Outer braking ring with true punched-through circular/slotted holes using 2D ring mesh with hole rings!
    bm = bmesh.new()
    half_t = (thickness * 0.5) / S
    ro = r_outer / S
    ri = r_inner / S
    rh = r_hub / S
    r_mid = (ro + ri) * 0.5
    hole_r = (ro - ri) * 0.25

    # Build n_holes identical angular wedges, each with a real punched diamond/octagon ventilation hole!
    for i in range(n_holes):
        a0 = (i / n_holes) * math.tau
        a1 = ((i + 1) / n_holes) * math.tau
        am = (a0 + a1) * 0.5
        da_h = (a1 - a0) * 0.28

        # 4 outer/inner ring corners + 4 inner hole corners (forming 4 solid quads around each real hole!)
        def pt(r, a):
            return (0.0, -r * math.cos(a), r * math.sin(a))

        o0 = pt(ro, a0)
        o1 = pt(ro, a1)
        i0 = pt(ri, a0)
        i1 = pt(ri, a1)
        # Hole ring corners
        ho0 = pt(r_mid + hole_r, am - da_h)
        ho1 = pt(r_mid + hole_r, am + da_h)
        hi0 = pt(r_mid - hole_r, am - da_h)
        hi1 = pt(r_mid - hole_r, am + da_h)

        # Build front & back faces + outer rim, inner rim, and hole inner wall!
        quads_2d = [
            (o0, o1, ho1, ho0),  # outer bridge above hole
            (hi0, hi1, i1, i0),  # inner bridge below hole
            (o0, ho0, hi0, i0),  # left solid web between holes
            (ho1, o1, i1, hi1),  # right solid web between holes
        ]
        for q in quads_2d:
            vf = [bm.verts.new((half_t, p[1], p[2])) for p in q]
            vb = [bm.verts.new((-half_t, p[1], p[2])) for p in reversed(q)]
            bm.faces.new(vf)
            bm.faces.new(vb)

        # Extrude side rims (outer edge, inner edge, and 4 inner walls of the drilled hole!)
        edges = [
            (o0, o1), (i1, i0),
            (ho1, ho0), (ho0, hi0), (hi0, hi1), (hi1, ho1),
        ]
        for ea, eb in edges:
            v1 = bm.verts.new((half_t, ea[1], ea[2]))
            v2 = bm.verts.new((half_t, eb[1], eb[2]))
            v3 = bm.verts.new((-half_t, eb[1], eb[2]))
            v4 = bm.verts.new((-half_t, ea[1], ea[2]))
            bm.faces.new((v1, v2, v3, v4))

    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.transform(bm, matrix=Matrix.Translation(gltf_to_bl(x_g, y_g, z_g)), verts=bm.verts)
    mesh_ring = bpy.data.meshes.new(name + "_Ring")
    bm.to_mesh(mesh_ring)
    bm.free()
    mesh_ring.materials.append(mat_steel)
    obj_ring = bpy.data.objects.new(name + "_Ring", mesh_ring)
    bpy.context.collection.objects.link(obj_ring)

    # 2. Inner dark 6-spoke carrier spider + hub collar + 6 floating bobbins
    bm2 = bmesh.new()
    # Hub ring
    segs = 24
    ct = (thickness * 0.65) / S
    for i in range(segs):
        a0 = (i / segs) * math.tau
        a1 = ((i + 1) / segs) * math.tau
        r_in_h = rh * 0.52
        pts_q = [
            (0, -rh * math.cos(a0), rh * math.sin(a0)),
            (0, -rh * math.cos(a1), rh * math.sin(a1)),
            (0, -r_in_h * math.cos(a1), r_in_h * math.sin(a1)),
            (0, -r_in_h * math.cos(a0), r_in_h * math.sin(a0)),
        ]
        vf = [bm2.verts.new((ct, p[1], p[2])) for p in pts_q]
        vb = [bm2.verts.new((-ct, p[1], p[2])) for p in reversed(pts_q)]
        bm2.faces.new(vf)
        bm2.faces.new(vb)

    # 6 angled carrier spokes connecting hub to inner braking ring
    for s_i in range(6):
        a = (s_i / 6.0) * math.tau
        da_in = 0.14
        da_out = 0.08
        r0 = rh * 0.90
        r1 = ri * 1.04
        pts_q = [
            (0, -r0 * math.cos(a - da_in), r0 * math.sin(a - da_in)),
            (0, -r1 * math.cos(a + 0.12 - da_out), r1 * math.sin(a + 0.12 - da_out)),
            (0, -r1 * math.cos(a + 0.12 + da_out), r1 * math.sin(a + 0.12 + da_out)),
            (0, -r0 * math.cos(a + da_in), r0 * math.sin(a + da_in)),
        ]
        vf = [bm2.verts.new((ct, p[1], p[2])) for p in pts_q]
        vb = [bm2.verts.new((-ct, p[1], p[2])) for p in reversed(pts_q)]
        bm2.faces.new(vf)
        bm2.faces.new(vb)
        for k in range(4):
            pa = pts_q[k]
            pb = pts_q[(k + 1) % 4]
            bm2.faces.new((
                bm2.verts.new((ct, pa[1], pa[2])),
                bm2.verts.new((ct, pb[1], pb[2])),
                bm2.verts.new((-ct, pb[1], pb[2])),
                bm2.verts.new((-ct, pa[1], pa[2])),
            ))

    bmesh.ops.recalc_face_normals(bm2, faces=bm2.faces)
    bmesh.ops.transform(bm2, matrix=Matrix.Translation(gltf_to_bl(x_g, y_g, z_g)), verts=bm2.verts)
    mesh_car = bpy.data.meshes.new(name + "_Carrier")
    bm2.to_mesh(mesh_car)
    bm2.free()
    mesh_car.materials.append(mat_carrier)
    obj_car = bpy.data.objects.new(name + "_Carrier", mesh_car)
    bpy.context.collection.objects.link(obj_car)

    return [obj_ring, obj_car]


def create_toothed_sprocket(name, x_g, y_g, z_g, r_pitch, n_teeth, thickness, mat):
    """Creates a crisp toothed motorcycle sprocket with lightening cutouts."""
    bm = bmesh.new()
    ht = (thickness * 0.5) / S
    r_tip = (r_pitch + 0.009) / S
    r_root = (r_pitch - 0.008) / S
    r_in = (r_pitch * 0.44) / S

    steps = n_teeth * 2
    for i in range(steps):
        a0 = (i / steps) * math.tau
        a1 = ((i + 1) / steps) * math.tau
        r0 = r_tip if (i % 2 == 0) else r_root
        r1 = r_root if (i % 2 == 0) else r_tip
        # Outer toothed rim ring (with 6 lightening cutouts omitted for inner spokes)
        p0 = (0.0, -r0 * math.cos(a0), r0 * math.sin(a0))
        p1 = (0.0, -r1 * math.cos(a1), r1 * math.sin(a1))
        r_mid = r_root * 0.80
        m0 = (0.0, -r_mid * math.cos(a0), r_mid * math.sin(a0))
        m1 = (0.0, -r_mid * math.cos(a1), r_mid * math.sin(a1))
        for q in [(p0, p1, m1, m0)]:
            bm.faces.new([bm.verts.new((ht, p[1], p[2])) for p in q])
            bm.faces.new([bm.verts.new((-ht, p[1], p[2])) for p in reversed(q)])
        # Tooth outer face
        bm.faces.new((
            bm.verts.new((ht, p0[1], p0[2])),
            bm.verts.new((ht, p1[1], p1[2])),
            bm.verts.new((-ht, p1[1], p1[2])),
            bm.verts.new((-ht, p0[1], p0[2])),
        ))
        # Hub ring
        h0 = (0.0, -r_in * math.cos(a0), r_in * math.sin(a0))
        h1 = (0.0, -r_in * math.cos(a1), r_in * math.sin(a1))
        h_in = r_in * 0.45
        hi0 = (0.0, -h_in * math.cos(a0), h_in * math.sin(a0))
        hi1 = (0.0, -h_in * math.cos(a1), h_in * math.sin(a1))
        for q in [(h0, h1, hi1, hi0)]:
            bm.faces.new([bm.verts.new((ht, p[1], p[2])) for p in q])
            bm.faces.new([bm.verts.new((-ht, p[1], p[2])) for p in reversed(q)])

    # 6 spokes connecting hub to toothed outer ring
    for s_i in range(6):
        a = (s_i / 6.0) * math.tau
        da = 0.14
        r0 = r_in * 0.92
        r1 = r_root * 0.83
        q = [
            (0.0, -r0 * math.cos(a - da), r0 * math.sin(a - da)),
            (0.0, -r1 * math.cos(a - da * 0.65), r1 * math.sin(a - da * 0.65)),
            (0.0, -r1 * math.cos(a + da * 0.65), r1 * math.sin(a + da * 0.65)),
            (0.0, -r0 * math.cos(a + da), r0 * math.sin(a + da)),
        ]
        bm.faces.new([bm.verts.new((ht, p[1], p[2])) for p in q])
        bm.faces.new([bm.verts.new((-ht, p[1], p[2])) for p in reversed(q)])

    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.transform(bm, matrix=Matrix.Translation(gltf_to_bl(x_g, y_g, z_g)), verts=bm.verts)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def create_helical_spring(name, p1_g, p2_g, coil_radius_m, wire_radius_m, turns, mat):
    """Builds a true 3D swept helical coil spring between p1_g and p2_g."""
    p1 = gltf_to_bl(*p1_g)
    p2 = gltf_to_bl(*p2_g)
    axis = p2 - p1
    length = axis.length
    z_dir = axis.normalized()
    x_dir = Vector((1, 0, 0))
    if abs(z_dir.dot(x_dir)) > 0.9:
        x_dir = Vector((0, 1, 0))
    y_dir = z_dir.cross(x_dir).normalized()
    x_dir = y_dir.cross(z_dir).normalized()

    rc = coil_radius_m / S
    rw = wire_radius_m / S
    n_steps = int(turns * 14)
    n_ring = 8

    bm = bmesh.new()
    rings = []
    for i in range(n_steps + 1):
        t = i / n_steps
        ang = t * turns * math.tau
        c_pos = p1 + z_dir * (t * length) + (x_dir * math.cos(ang) + y_dir * math.sin(ang)) * rc
        tangent = (z_dir * (length / (turns * math.tau)) + (-x_dir * math.sin(ang) + y_dir * math.cos(ang)) * rc).normalized()
        radial = (x_dir * math.cos(ang) + y_dir * math.sin(ang)).normalized()
        binorm = tangent.cross(radial).normalized()
        ring = []
        for j in range(n_ring):
            phi = (j / n_ring) * math.tau
            v_pos = c_pos + (radial * math.cos(phi) + binorm * math.sin(phi)) * rw
            ring.append(bm.verts.new(v_pos))
        rings.append(ring)

    for i in range(n_steps):
        r0 = rings[i]
        r1 = rings[i + 1]
        for j in range(n_ring):
            jn = (j + 1) % n_ring
            bm.faces.new((r0[j], r0[jn], r1[jn], r1[j]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat)
    for p in mesh.polygons:
        p.use_smooth = True
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def create_drive_chain_loop(name, x_g, rear_yz, r_rear, front_yz, r_front, width_m, height_m, mat):
    """Builds a continuous 3D roller-chain loop around rear & front sprockets with clean arc-length UVs."""
    # Compute smooth closed 2D path in glTF (y, z) wrapping around both sprockets.
    ry, rz = rear_yz
    fy, fz = front_yz
    dy = fy - ry
    dz = fz - rz
    dist = math.hypot(dy, dz)
    base_ang = math.atan2(dy, dz)  # angle from rear to front in (z, y)
    # External tangent angle offset
    sin_a = max(-0.95, min(0.95, (r_rear - r_front) / max(dist, 0.01)))
    alpha = math.acos(sin_a)

    # Generate perimeter waypoints (z, y) counter-clockwise so UV.x increases in forward-top direction!
    pts_zy = []
    # 1. Rear sprocket arc (from bottom tangent around back to top tangent)
    a_start_r = base_ang + alpha
    a_end_r = base_ang + math.tau - alpha
    n_arc_r = 22
    for i in range(n_arc_r + 1):
        t = i / n_arc_r
        ang = a_start_r + t * (a_end_r - a_start_r)
        pts_zy.append((rz + r_rear * math.cos(ang), ry + r_rear * math.sin(ang)))
    # 2. Front sprocket arc (from top tangent around front to bottom tangent)
    a_start_f = base_ang - alpha
    a_end_f = base_ang + alpha
    n_arc_f = 12
    for i in range(n_arc_f + 1):
        t = i / n_arc_f
        ang = a_start_f + t * (a_end_f - a_start_f)
        pts_zy.append((fz + r_front * math.cos(ang), fy + r_front * math.sin(ang)))

    # Subdivide straight runs smoothly too so UVs interpolate evenly
    dense = []
    N = len(pts_zy)
    for i in range(N):
        p0 = pts_zy[i]
        p1 = pts_zy[(i + 1) % N]
        seg_len = math.hypot(p1[0] - p0[0], p1[1] - p0[1])
        subs = max(1, int(seg_len / 0.035))
        for k in range(subs):
            u = k / subs
            dense.append((p0[0] + (p1[0] - p0[0]) * u, p0[1] + (p1[1] - p0[1]) * u))

    # Build 4-sided extruded band around dense path with UV.x = meters along loop!
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    hw = (width_m * 0.5) / S
    hh = (height_m * 0.5) / S
    M = len(dense)

    rings = []
    cum_len = []
    total_m = 0.0
    for i in range(M):
        p_prev = dense[(i - 1) % M]
        p_cur = dense[i]
        p_next = dense[(i + 1) % M]
        if i > 0:
            total_m += math.hypot(p_cur[0] - p_prev[0], p_cur[1] - p_prev[1])
        cum_len.append(total_m)
        tz = p_next[0] - p_prev[0]
        ty = p_next[1] - p_prev[1]
        tl = math.hypot(tz, ty)
        if tl < 1e-6:
            nz, ny = 0.0, 1.0
        else:
            # Outward normal in (z, y)
            nz, ny = -ty / tl, tz / tl
        c_bl = gltf_to_bl(x_g, p_cur[1], p_cur[0])
        n_bl = Vector((0.0, -nz, ny)) * hh
        x_bl = Vector((hw, 0.0, 0.0))
        # 4 corners of chain cross-section: outer-top, outer-bot, inner-bot, inner-top
        rings.append([
            bm.verts.new(c_bl + x_bl + n_bl),
            bm.verts.new(c_bl + x_bl - n_bl),
            bm.verts.new(c_bl - x_bl - n_bl),
            bm.verts.new(c_bl - x_bl + n_bl),
        ])
    loop_len = total_m + math.hypot(dense[0][0] - dense[-1][0], dense[0][1] - dense[-1][1])

    for i in range(M):
        inext = (i + 1) % M
        u0 = cum_len[i]
        u1 = cum_len[inext] if inext > 0 else loop_len
        r0 = rings[i]
        r1 = rings[inext]
        # 4 faces around cross-section (0=outer side, 1=bottom, 2=inner side, 3=top)
        for j in range(4):
            jn = (j + 1) % 4
            f = bm.faces.new((r0[j], r1[j], r1[jn], r0[jn]))
            # Map UV.x = meters along chain, UV.y = 0..1 across link face!
            f.loops[0][uv_layer].uv = (u0, 0.0)
            f.loops[1][uv_layer].uv = (u1, 0.0)
            f.loops[2][uv_layer].uv = (u1, 1.0)
            f.loops[3][uv_layer].uv = (u0, 1.0)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


# ==============================================================================
# 1. BUILD SEAMLESS TELESCOPING 43MM SHOWA USD FRONT FORKS (ZERO GAP!)
# ==============================================================================
FORK_X = 0.108
TOP_Y, TOP_Z = 1.025, 0.460
AX_Y, AX_Z = FW_Y, FW_Z

for side in (-1.0, 1.0):
    fx = side * FORK_X
    p_top = (fx, TOP_Y, TOP_Z)
    p_ax = (fx, AX_Y, AX_Z)
    # Parametric point along fork from axle (t=0) to top triple clamp (t=1)
    def along(t):
        return (fx, AX_Y + (TOP_Y - AX_Y) * t, AX_Z + (TOP_Z - AX_Z) * t)

    # Sprung GOLD outer USD fork tube (t = 0.38 .. 1.00) + black wiper dust seal collar at t=0.38
    groups["FrontSteer"].append(create_cylinder_between(f"GoldFork_{side}", along(0.38), along(1.00), 0.030, 18, MAT_GOLD_FORK))
    groups["FrontSteer"].append(create_cylinder_between(f"ForkSeal_{side}", along(0.355), along(0.395), 0.033, 18, MAT_MATTE_BLK))

    # Unsprung CHROME inner stanchion extending DEEP inside the gold tube (t = 0.00 .. 0.78 -> ZERO gap at any droop or compression!)
    groups["FrontForkLower"].append(create_cylinder_between(f"ChromeStanchion_{side}", along(0.00), along(0.78), 0.0215, 16, MAT_CHROME))
    # Unsprung matte-black lower fork axle foot & protector boot (t = -0.02 .. 0.25)
    groups["FrontForkLower"].append(create_cylinder_between(f"ForkBoot_{side}", along(-0.025), along(0.24), 0.031, 16, MAT_MATTE_BLK))
    # Sleek orange side reflector mounted on each lower fork protector
    ref_c = (fx + side * 0.031, AX_Y + (TOP_Y - AX_Y) * 0.16, AX_Z + (TOP_Z - AX_Z) * 0.16)
    groups["FrontForkLower"].append(create_box_aligned(f"Reflector_{side}", ref_c, (0.010, 0.088, 0.022), p_ax, p_top, MAT_ORANGE_REF))

# Front axle bolt spanning cleanly between both fork feet
groups["FrontForkLower"].append(create_cylinder_between("FrontAxleBolt", (-FORK_X - 0.018, AX_Y, AX_Z), (FORK_X + 0.018, AX_Y, AX_Z), 0.014, 12, MAT_CHROME))

# ==============================================================================
# 2. BUILD SINGLE CENTERED HIMALAYAN 450 LINKAGE MONOSHOCK (COMPRESSIBLE COIL!)
# ==============================================================================
SH_TOP = (0.0, 0.695, -0.215)
SH_BOT = (0.0, 0.355, -0.355)
groups["Body"].append(create_cylinder_between("MonoShockDamper", SH_TOP, SH_BOT, 0.018, 14, MAT_SHOCK_BODY))
groups["Body"].append(create_cylinder_between("MonoShockUpperCollar", (0.0, 0.665, -0.228), SH_TOP, 0.034, 14, MAT_SHOCK_BODY))

# Build MonoShockSpring as a dedicated node rooted at SH_TOP with its local -Y axis aligned
# straight along the shock shaft (SH_TOP -> SH_BOT), so scaling scale.y in Godot compresses
# and decompresses the helical coil spring cleanly along the exact shock axis!
sh_top_bl = gltf_to_bl(*SH_TOP)
sh_bot_bl = gltf_to_bl(*SH_BOT)
sh_axis_bl = (sh_bot_bl - sh_top_bl).normalized()
# In glTF Y-up export, Blender local -Z maps to glTF local -Y!
# Wait: Blender object rotation maps local axis -> world; after glTF Y-up export,
# Godot's scale.y scales along Blender's local +Z axis! Let's align Blender local -Z
# along sh_axis_bl so scaling scale.y in Godot compresses cleanly along the shock shaft!
sh_rot_q = Vector((0.0, 0.0, -1.0)).rotation_difference(sh_axis_bl)
sh_rot_mat = sh_rot_q.to_matrix().to_4x4()
sh_world_mat = Matrix.Translation(sh_top_bl) @ sh_rot_mat
sh_inv_mat = sh_world_mat.inverted()

coil_obj = create_helical_spring("MonoShockCoil", (0.0, 0.665, -0.228), (0.0, 0.390, -0.340), 0.039, 0.0075, 8.5, MAT_SHOCK_SPRING)
lower_col_obj = create_cylinder_between("MonoShockLowerCollar", SH_BOT, (0.0, 0.388, -0.341), 0.030, 14, MAT_SHOCK_BODY)
bpy.ops.object.select_all(action="DESELECT")
coil_obj.select_set(True)
lower_col_obj.select_set(True)
bpy.context.view_layer.objects.active = coil_obj
bpy.ops.object.join()
shock_spring_obj = bpy.context.view_layer.objects.active
shock_spring_obj.name = "MonoShockSpring"
shock_spring_obj.data.name = "MonoShockSpring_Mesh"
for v in shock_spring_obj.data.vertices:
    v.co = sh_inv_mat @ v.co
shock_spring_obj.data.update()
shock_spring_obj.matrix_world = sh_world_mat

# ==============================================================================
# 3. SINGLE DRILLED FRONT DISC (RIGHT SIDE -X) + SINGLE DRILLED REAR DISC (RIGHT SIDE -X)
# ==============================================================================
# Front 320mm drilled stainless rotor on RIGHT side (-X = -0.066) of FrontWheel!
front_rotor_objs = create_drilled_brake_rotor(
    "FrontBrakeRotor", -0.066, FW_Y, FW_Z,
    r_outer=0.162, r_inner=0.118, r_hub=0.052, thickness=0.007, n_holes=24,
    mat_steel=MAT_ROTOR_STEEL, mat_carrier=MAT_ROTOR_CARRIER
)
groups["FrontWheel"].extend(front_rotor_objs)

# Sleek matte-black ByBre front brake caliper on RIGHT lower fork (-X) straddling rear edge of rotor
groups["FrontForkLower"].append(create_box_aligned(
    "FrontBrakeCaliper", (-0.072, FW_Y - 0.02, FW_Z - 0.135), (0.048, 0.105, 0.062),
    (-0.072, AX_Y, AX_Z), (-0.072, TOP_Y, TOP_Z), MAT_MATTE_BLK
))

# Rear 270mm drilled stainless rotor on RIGHT side (-X = -0.078) of RearWheel!
rear_rotor_objs = create_drilled_brake_rotor(
    "RearBrakeRotor", -0.078, RW_Y, RW_Z,
    r_outer=0.132, r_inner=0.094, r_hub=0.046, thickness=0.007, n_holes=20,
    mat_steel=MAT_ROTOR_STEEL, mat_carrier=MAT_ROTOR_CARRIER
)
groups["RearWheel"].extend(rear_rotor_objs)

# Rear brake caliper on RIGHT swingarm (-X) — moves cleanly with RearSwingarm!
groups["RearSwingarm"].append(create_box_aligned(
    "RearBrakeCaliper", (-0.084, RW_Y + 0.095, RW_Z + 0.055), (0.044, 0.072, 0.068),
    (0.0, 0.0, 0.0), (0.0, 1.0, 0.0), MAT_MATTE_BLK
))

# ==============================================================================
# 4. LEFT-SIDE (+X) TOOTHED REAR SPROCKET, FRONT SPROCKET & ANIMATED DRIVE CHAIN!
# ==============================================================================
CHAIN_X = 0.098
FRONT_SPR_Y, FRONT_SPR_Z = 0.372, -0.175

# Rear 36-tooth sprocket mounted on LEFT side (+X) of RearWheel (spins with wheel!)
groups["RearWheel"].append(create_toothed_sprocket(
    "RearSprocket", CHAIN_X, RW_Y, RW_Z, r_pitch=0.112, n_teeth=36, thickness=0.009, mat=MAT_SPROCKET
))
# Front countershaft sprocket tucked at gearbox exit on Body (exact RearSwingarm pivot!)
groups["Body"].append(create_toothed_sprocket(
    "FrontSprocket", CHAIN_X, FRONT_SPR_Y, FRONT_SPR_Z, r_pitch=0.046, n_teeth=15, thickness=0.009, mat=MAT_SPROCKET
))
# Sleek matte-black upper chain guard arching flat over the upper chain run on RearSwingarm!
groups["RearSwingarm"].append(create_box_aligned(
    "UpperChainGuard", (CHAIN_X + 0.004, 0.456, -0.49), (0.030, 0.38, 0.020),
    (CHAIN_X, 0.468, -0.68), (CHAIN_X, 0.440, -0.30), MAT_MATTE_BLK
))

# Separate DriveChain object (so Godot binds drive_chain.gdshader cleanly to scroll links!)
drive_chain_obj = create_drive_chain_loop(
    "DriveChain", CHAIN_X,
    rear_yz=(RW_Y, RW_Z), r_rear=0.114,
    front_yz=(FRONT_SPR_Y, FRONT_SPR_Z), r_front=0.048,
    width_m=0.020, height_m=0.017, mat=MAT_CHAIN
)


# ==============================================================================
# JOIN GROUPS, SET EXACT PIVOTS, AND EXPORT CLEAN GLB!
# ==============================================================================
for k, lst in groups.items():
    total_f = sum(len(o.data.polygons) for o in lst)
    print(f"Group {k:15s}: {len(lst):3d} parts, {total_f:5d} faces")

pivots = {
    "Body": Vector((0.0, 0.0, 0.0)),
    "FrontSteer": gltf_to_bl(0.0, 1.05, 0.44),
    "FrontForkLower": gltf_to_bl(0.0, FW_Y, FW_Z),
    "FrontWheel": gltf_to_bl(0.0, FW_Y, FW_Z),
    "RearSwingarm": gltf_to_bl(0.0, FRONT_SPR_Y, FRONT_SPR_Z),
    "RearWheel": gltf_to_bl(0.0, RW_Y, RW_Z),
}

bpy.ops.object.select_all(action="DESELECT")
for o in list(bpy.data.objects):
    if o.type == "MESH":
        mw = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = mw

for o in list(bpy.data.objects):
    if o.type != "MESH":
        bpy.data.objects.remove(o, do_unlink=True)

created = {}
for name, lst in groups.items():
    if not lst:
        continue
    bpy.ops.object.select_all(action="DESELECT")
    for o in lst:
        o.select_set(True)
    bpy.context.view_layer.objects.active = lst[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(lst) > 1:
        bpy.ops.object.join()
    joined = bpy.context.view_layer.objects.active
    joined.name = name
    joined.data.name = name + "_Mesh"
    piv = pivots[name]
    for v in joined.data.vertices:
        v.co -= piv
    joined.data.update()
    joined.location = piv
    created[name] = joined

# Parent MonoShockSpring under Body (preserves its exact shock-aligned local transform!)
shock_spring_obj.parent = created["Body"]
shock_spring_obj.matrix_parent_inverse = created["Body"].matrix_world.inverted()

# Parent DriveChain AND RearWheel under RearSwingarm (pivoted right at front sprocket!)
# so the chain stays 100% locked onto BOTH sprockets at every suspension compression angle!
rs = created["RearSwingarm"]
rw = created["RearWheel"]
rw.parent = rs
rw.location = pivots["RearWheel"] - pivots["RearSwingarm"]

drive_chain_obj.name = "DriveChain"
drive_chain_obj.data.name = "DriveChain_Mesh"
for v in drive_chain_obj.data.vertices:
    v.co -= pivots["RearSwingarm"]
drive_chain_obj.data.update()
drive_chain_obj.parent = rs
drive_chain_obj.location = Vector((0.0, 0.0, 0.0))

# Hierarchy: FrontSteer -> FrontForkLower -> FrontWheel
fs = created["FrontSteer"]
fl = created["FrontForkLower"]
fw = created["FrontWheel"]
fl.parent = fs
fl.location = pivots["FrontForkLower"] - pivots["FrontSteer"]
fw.parent = fl
fw.location = Vector((0.0, 0.0, 0.0))

bpy.ops.export_scene.gltf(
    filepath=out_glb,
    export_format="GLB",
    export_yup=True,
    export_image_format="JPEG",
    export_image_quality=92,
)
print("Exported upgraded Himalayan 450 GLB:", out_glb, "bytes:", os.path.getsize(out_glb))
