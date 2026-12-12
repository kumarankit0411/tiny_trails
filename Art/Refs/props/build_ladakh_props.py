"""
Headless Blender 5.3 generator for reusable Studio Ghibli / cozy low-poly
Himalayan props (Hanle -> Umling La -> Demchok AND Spiti Valley).

Outputs clean GLB assets to Assets/Models/Props/:
  - ghibli_boulder_a.glb   (faceted stratified sandstone boulder cluster)
  - ghibli_boulder_b.glb   (tall slate outcrop rock with bevelled planes)
  - ghibli_poplar.glb      (tall Himalayan poplar with pillowy Ghibli canopy puffs)
  - ghibli_willow.glb      (gnarled riverside willow with wide layered foliage puffs)
  - ghibli_fence.glb       (rustic slightly-wonky wooden barley/village fence)
  - ghibli_chorten.glb     (sculpted rounded Ladakhi Buddhist stupa / chorten)
  - ghibli_mani_wall.glb   (stacked dry-stone Mani prayer wall with carved slabs)
  - ghibli_cairn.glb       (stacked high-pass stone cairn / lhatse)
"""

import math
import os
import random
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

OUT_DIR = "/Users/ankitk/Desktop/projects/adv-camp-slice/Assets/Models/Props"
os.makedirs(OUT_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name: str, rgb, roughness: float = 0.92, metallic: float = 0.0):
    """Convert sRGB palette tuple to Blender linear RGB so glTF exports exact sRGB in Godot."""
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        lin = tuple(pow(max(0.0, c), 2.2) for c in rgb)
        bsdf.inputs["Base Color"].default_value = (lin[0], lin[1], lin[2], 1.0)
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
    return mat


def set_smooth(obj, smooth: bool = True):
    mesh = obj.data
    for poly in mesh.polygons:
        poly.use_smooth = smooth


def export_glb(filename: str):
    path = os.path.join(OUT_DIR, filename)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_materials="EXPORT",
        export_yup=True,
    )
    print(f"[PROPS] Exported {path}")


def create_boulder_mesh(name: str, seed: int, radius: float, scale_xyz, subdiv: int = 2, planes: int = 11):
    """Sculpt a chunky, chiseled Ghibli boulder by slicing an icosphere with angular planes + bevel."""
    rng = random.Random(seed)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=radius)

    # Displace organically first
    for v in bm.verts:
        p = v.co
        n = (
            math.sin(p.x * 2.7 + seed) * math.cos(p.z * 2.3 - seed * 0.4) * 0.14
            + math.sin(p.y * 3.1 + p.x * 1.9) * 0.09
        )
        v.co *= (1.0 + n)
        # Broad flat resting base
        if v.co.z < -radius * 0.35:
            v.co.z = -radius * 0.35 + (v.co.z + radius * 0.35) * 0.28

    # Flatten angular rock facets (Ghibli hand-chiseled look from Image 1)
    for _ in range(planes):
        ang_z = rng.uniform(0, math.tau)
        ang_el = rng.uniform(-0.15, 1.15)
        nrm = Vector((
            math.cos(ang_z) * math.cos(ang_el),
            math.sin(ang_z) * math.cos(ang_el),
            math.sin(ang_el),
        )).normalized()
        plane_d = radius * rng.uniform(0.56, 0.84)
        for v in bm.verts:
            d = v.co.dot(nrm)
            if d > plane_d:
                v.co -= nrm * (d - plane_d) * 0.78

    for v in bm.verts:
        v.co.x *= scale_xyz[0]
        v.co.y *= scale_xyz[1]
        v.co.z *= scale_xyz[2]

    # Shift bottom to z = -0.15 so boulders embed cleanly into slopes
    min_z = min(v.co.z for v in bm.verts)
    for v in bm.verts:
        v.co.z -= (min_z + 0.12)

    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    set_smooth(obj, False)  # Crisp chiseled planes for 2-tone cel shading!
    return obj


def build_boulder_a():
    """Chunky sandstone boulder cluster (warm ochre rock + side companion rock)."""
    clear_scene()
    mat_main = make_mat("SandstoneWarm", (0.72, 0.56, 0.39), 0.96)
    mat_side = make_mat("SandstoneDeep", (0.61, 0.47, 0.34), 0.96)

    b1 = create_boulder_mesh("BoulderMain", 101, 1.15, (1.25, 0.95, 0.78), subdiv=2, planes=12)
    b1.data.materials.append(mat_main)

    b2 = create_boulder_mesh("BoulderSide", 107, 0.68, (1.15, 0.85, 0.72), subdiv=2, planes=9)
    b2.location = Vector((1.05, 0.48, -0.05))
    b2.rotation_euler = Euler((0.08, -0.12, 0.9), "XYZ")
    b2.data.materials.append(mat_side)

    b3 = create_boulder_mesh("BoulderChip", 113, 0.42, (1.3, 0.9, 0.55), subdiv=1, planes=6)
    b3.location = Vector((-0.88, -0.52, -0.04))
    b3.rotation_euler = Euler((0.0, 0.05, -0.6), "XYZ")
    b3.data.materials.append(mat_side)

    export_glb("ghibli_boulder_a.glb")


def build_boulder_b():
    """Tall layered slate/granite cliff outcrop rock (great for passes & ridges)."""
    clear_scene()
    mat_slate = make_mat("SlateRock", (0.56, 0.52, 0.50), 0.95)
    mat_ochre = make_mat("OchreCap", (0.74, 0.60, 0.43), 0.96)

    b1 = create_boulder_mesh("OutcropTall", 211, 1.25, (1.05, 0.82, 1.38), subdiv=2, planes=14)
    b1.data.materials.append(mat_slate)

    b2 = create_boulder_mesh("OutcropLedge", 223, 0.85, (1.35, 0.92, 0.65), subdiv=2, planes=10)
    b2.location = Vector((0.85, -0.35, -0.06))
    b2.rotation_euler = Euler((0.0, 0.14, 0.45), "XYZ")
    b2.data.materials.append(mat_ochre)

    export_glb("ghibli_boulder_b.glb")


def add_tapered_branch(name: str, pts, radii, sides: int, mat):
    """Build a smoothly curving organic trunk/branch tube along control points."""
    bm = bmesh.new()
    rings = []
    for idx, (pt, rad) in enumerate(zip(pts, radii)):
        if idx == 0:
            tangent = (pts[1] - pts[0]).normalized()
        elif idx == len(pts) - 1:
            tangent = (pts[-1] - pts[-2]).normalized()
        else:
            tangent = (pts[idx + 1] - pts[idx - 1]).normalized()
        up_ref = Vector((1, 0, 0)) if abs(tangent.z) > 0.9 else Vector((0, 0, 1))
        side_a = tangent.cross(up_ref).normalized()
        side_b = tangent.cross(side_a).normalized()
        ring = []
        for s in range(sides):
            ang = math.tau * s / sides
            p = pt + (side_a * math.cos(ang) + side_b * math.sin(ang)) * rad
            ring.append(bm.verts.new(p))
        rings.append(ring)

    for r_i in range(len(rings) - 1):
        r0 = rings[r_i]
        r1 = rings[r_i + 1]
        for s in range(sides):
            sn = (s + 1) % sides
            bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
    # Cap top
    bm.faces.new(rings[-1])

    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    set_smooth(obj, True)
    return obj


def add_foliage_puff(name: str, center: Vector, radii_xyz, seed: int, mat):
    """Soft pillowy Ghibli canopy cloud puff (gentle lumpy dome with broad flat underside)."""
    rng = random.Random(seed)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
    for v in bm.verts:
        p = v.co
        bump = (
            0.12 * math.sin(p.x * 3.2 + seed) * math.cos(p.y * 2.9 - seed)
            + 0.09 * math.cos(p.z * 3.5 + p.x * 2.1)
        )
        v.co *= (1.0 + bump)
        # Slightly flatten underside like sunlit painterly clouds
        if v.co.z < -0.15:
            v.co.z = -0.15 + (v.co.z + 0.15) * 0.58
        v.co.x *= radii_xyz[0]
        v.co.y *= radii_xyz[1]
        v.co.z *= radii_xyz[2]
        v.co += center

    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    set_smooth(obj, True)
    return obj


def build_poplar():
    """Tall graceful Himalayan oasis poplar with golden-emerald pillowy Ghibli canopy puffs."""
    clear_scene()
    mat_bark = make_mat("PoplarBark", (0.44, 0.36, 0.28), 0.94)
    mat_leaf_a = make_mat("PoplarLeafSun", (0.34, 0.56, 0.22), 0.90)
    mat_leaf_b = make_mat("PoplarLeafMid", (0.24, 0.44, 0.20), 0.92)
    mat_leaf_gold = make_mat("PoplarLeafGold", (0.58, 0.64, 0.22), 0.90)

    trunk_pts = [
        Vector((0.0, 0.0, -0.25)),
        Vector((0.04, 0.02, 0.8)),
        Vector((0.10, -0.04, 2.2)),
        Vector((0.05, 0.04, 3.8)),
        Vector((0.0, 0.02, 5.4)),
    ]
    add_tapered_branch("Trunk", trunk_pts, [0.34, 0.24, 0.19, 0.14, 0.07], 9, mat_bark)

    # Forked upper limbs
    add_tapered_branch(
        "BranchL",
        [Vector((0.08, -0.02, 2.5)), Vector((0.55, 0.22, 3.3)), Vector((0.88, 0.32, 4.1))],
        [0.12, 0.08, 0.04], 7, mat_bark,
    )
    add_tapered_branch(
        "BranchR",
        [Vector((0.06, 0.02, 2.9)), Vector((-0.48, -0.25, 3.7)), Vector((-0.78, -0.35, 4.5))],
        [0.11, 0.07, 0.04], 7, mat_bark,
    )

    puffs = [
        (Vector((0.0, 0.0, 6.2)), (1.15, 1.10, 1.30), mat_leaf_gold, 301),
        (Vector((0.75, 0.35, 4.8)), (1.28, 1.18, 1.12), mat_leaf_a, 302),
        (Vector((-0.72, -0.30, 5.1)), (1.22, 1.15, 1.18), mat_leaf_a, 303),
        (Vector((-0.35, 0.72, 4.4)), (1.18, 1.12, 1.05), mat_leaf_b, 304),
        (Vector((0.42, -0.68, 4.1)), (1.15, 1.10, 1.02), mat_leaf_b, 305),
        (Vector((0.05, 0.08, 3.6)), (1.35, 1.28, 0.96), mat_leaf_b, 306),
    ]
    for idx, (c, r, m, sd) in enumerate(puffs):
        add_foliage_puff(f"CanopyPuff_{idx}", c, r, sd, m)

    export_glb("ghibli_poplar.glb")


def build_willow():
    """Broad cozy riverside willow with leaning gnarled trunk and lush layered Ghibli crown."""
    clear_scene()
    mat_bark = make_mat("WillowBark", (0.38, 0.28, 0.20), 0.95)
    mat_leaf_top = make_mat("WillowSun", (0.36, 0.57, 0.24), 0.90)
    mat_leaf_mid = make_mat("WillowMid", (0.24, 0.45, 0.22), 0.92)
    mat_leaf_deep = make_mat("WillowDeep", (0.18, 0.35, 0.20), 0.94)

    add_tapered_branch(
        "Trunk",
        [
            Vector((0.0, 0.0, -0.25)),
            Vector((0.12, 0.06, 0.7)),
            Vector((0.28, 0.10, 1.6)),
            Vector((0.20, 0.14, 2.5)),
        ],
        [0.42, 0.29, 0.23, 0.16], 9, mat_bark,
    )
    add_tapered_branch(
        "Limb1",
        [Vector((0.22, 0.10, 1.8)), Vector((0.95, 0.45, 2.5)), Vector((1.55, 0.65, 2.9))],
        [0.16, 0.11, 0.06], 7, mat_bark,
    )
    add_tapered_branch(
        "Limb2",
        [Vector((0.22, 0.10, 1.9)), Vector((-0.65, 0.55, 2.6)), Vector((-1.25, 0.85, 3.1))],
        [0.15, 0.10, 0.05], 7, mat_bark,
    )
    add_tapered_branch(
        "Limb3",
        [Vector((0.24, 0.06, 1.7)), Vector((-0.35, -0.82, 2.4)), Vector((-0.65, -1.40, 2.8))],
        [0.14, 0.09, 0.05], 7, mat_bark,
    )

    puffs = [
        (Vector((0.15, 0.10, 4.1)), (1.75, 1.65, 1.15), mat_leaf_top, 401),
        (Vector((1.45, 0.65, 3.3)), (1.55, 1.38, 1.02), mat_leaf_top, 402),
        (Vector((-1.25, 0.82, 3.4)), (1.48, 1.42, 1.00), mat_leaf_mid, 403),
        (Vector((-0.68, -1.25, 3.1)), (1.45, 1.35, 0.98), mat_leaf_mid, 404),
        (Vector((0.85, -0.85, 3.2)), (1.35, 1.28, 0.94), mat_leaf_deep, 405),
        (Vector((-0.10, 0.05, 2.8)), (1.62, 1.55, 0.88), mat_leaf_deep, 406),
    ]
    for idx, (c, r, m, sd) in enumerate(puffs):
        add_foliage_puff(f"WillowPuff_{idx}", c, r, sd, m)

    export_glb("ghibli_willow.glb")


def add_beveled_box(name: str, size, loc, rot_euler, mat, bevel_w: float = 0.025):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= size[0]
        v.co.y *= size[1]
        v.co.z *= size[2]
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel_w, segments=1, affect="EDGES")
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(loc)
    obj.rotation_euler = Euler(rot_euler, "XYZ")
    obj.data.materials.append(mat)
    bpy.context.collection.objects.link(obj)
    set_smooth(obj, False)
    return obj


def build_fence():
    """Charming slightly-tilted rustic Ghibli wooden fence section (3.6 m wide, Image 1 vibe!)."""
    clear_scene()
    mat_post = make_mat("FenceWoodDark", (0.46, 0.33, 0.22), 0.94)
    mat_rail = make_mat("FenceWoodWarm", (0.58, 0.43, 0.28), 0.93)

    # 5 hand-hewn slightly tilted pickets / posts across X = -1.7 .. +1.7
    posts = [
        (-1.65, 0.0, 0.46, 1.12, (0.02, -0.05, 0.04)),
        (-0.82, 0.02, 0.44, 1.04, (-0.03, 0.04, -0.03)),
        (0.02, -0.02, 0.48, 1.16, (0.02, 0.03, 0.02)),
        (0.86, 0.01, 0.43, 1.02, (-0.02, -0.06, 0.03)),
        (1.66, 0.0, 0.45, 1.10, (0.03, 0.05, -0.04)),
    ]
    for idx, (x, y, z, h, rot) in enumerate(posts):
        add_beveled_box(f"Post_{idx}", (0.11, 0.09, h), (x, y, z), rot, mat_post, 0.014)

    # Two horizontal cross-rails slightly wonky
    add_beveled_box("RailTop", (3.62, 0.06, 0.11), (0.0, 0.05, 0.78), (0.0, 0.015, 0.0), mat_rail, 0.012)
    add_beveled_box("RailBot", (3.58, 0.06, 0.11), (0.0, 0.05, 0.38), (0.0, -0.018, 0.0), mat_rail, 0.012)

    export_glb("ghibli_fence.glb")


def build_chorten():
    """Sculpted rounded Ladakhi Buddhist Chorten (Stupa) with chamfered plinth, rounded dome & golden 13-ring spire."""
    clear_scene()
    mat_white = make_mat("ChortenLimeWhite", (0.95, 0.93, 0.88), 0.92)
    mat_stone = make_mat("ChortenStoneBase", (0.86, 0.83, 0.77), 0.94)
    mat_maroon = make_mat("ChortenMaroon", (0.54, 0.15, 0.14), 0.90)
    mat_gold = make_mat("ChortenGold", (0.95, 0.76, 0.18), 0.45, metallic=0.25)

    # Stepped chamfered square base plinth (extends -0.35 below ground for hillside settling)
    add_beveled_box("PlinthBase", (3.6, 3.6, 1.10), (0.0, 0.0, 0.20), (0, 0, 0), mat_stone, 0.08)
    add_beveled_box("PlinthMid", (2.95, 2.95, 0.62), (0.0, 0.0, 1.02), (0, 0, 0), mat_white, 0.07)
    add_beveled_box("PlinthBand", (2.55, 2.55, 0.24), (0.0, 0.0, 1.42), (0, 0, 0), mat_maroon, 0.04)
    add_beveled_box("PlinthTop", (2.42, 2.42, 0.32), (0.0, 0.0, 1.66), (0, 0, 0), mat_white, 0.06)

    # Rounded bell-shaped Bumpa (sacred dome) via lathe profile
    bm = bmesh.new()
    profile = [
        (1.02, 1.78),
        (1.16, 2.05),
        (1.24, 2.45),
        (1.22, 2.95),
        (1.06, 3.38),
        (0.76, 3.65),
        (0.55, 3.74),
    ]
    segs = 20
    rings = []
    for r, z in profile:
        ring = []
        for s in range(segs):
            ang = math.tau * s / segs
            ring.append(bm.verts.new((r * math.cos(ang), r * math.sin(ang), z)))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for s in range(segs):
            sn = (s + 1) % segs
            bm.faces.new((rings[i][s], rings[i][sn], rings[i + 1][sn], rings[i + 1][s]))
    bm.faces.new(rings[-1])
    mesh = bpy.data.meshes.new("BumpaDome")
    bm.to_mesh(mesh)
    bm.free()
    dome = bpy.data.objects.new("BumpaDome", mesh)
    dome.data.materials.append(mat_white)
    bpy.context.collection.objects.link(dome)
    set_smooth(dome, True)

    # Harmika (square crimson crown box) + gold trim
    add_beveled_box("Harmika", (0.98, 0.98, 0.56), (0.0, 0.0, 4.00), (0, 0, 0), mat_maroon, 0.05)
    add_beveled_box("HarmikaCap", (1.12, 1.12, 0.16), (0.0, 0.0, 4.32), (0, 0, 0), mat_gold, 0.03)

    # Stacked conical 13-ring golden spire
    bm_sp = bmesh.new()
    sp_rings = []
    n_steps = 8
    for i in range(n_steps + 1):
        t = i / n_steps
        z = 4.38 + t * 1.48
        r = 0.42 * (1.0 - t * 0.72) + (0.04 if i % 2 == 0 else -0.02)
        ring = [bm_sp.verts.new((r * math.cos(math.tau * s / 14), r * math.sin(math.tau * s / 14), z)) for s in range(14)]
        sp_rings.append(ring)
    for i in range(len(sp_rings) - 1):
        for s in range(14):
            sn = (s + 1) % 14
            bm_sp.faces.new((sp_rings[i][s], sp_rings[i][sn], sp_rings[i + 1][sn], sp_rings[i + 1][s]))
    bm_sp.faces.new(sp_rings[-1])
    sp_mesh = bpy.data.meshes.new("Spire")
    bm_sp.to_mesh(sp_mesh)
    bm_sp.free()
    spire = bpy.data.objects.new("Spire", sp_mesh)
    spire.data.materials.append(mat_gold)
    bpy.context.collection.objects.link(spire)
    set_smooth(spire, True)

    # Crescent + Sun finial orb
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.20, location=(0.0, 0.0, 6.08))
    finial = bpy.context.active_object
    finial.name = "SunFinial"
    finial.data.materials.append(mat_gold)
    set_smooth(finial, True)

    export_glb("ghibli_chorten.glb")


def build_mani_wall():
    """Authentic Ladakhi dry-stone Mani prayer wall (5.5 m long) topped with carved flat prayer slabs."""
    clear_scene()
    mat_base = make_mat("ManiStoneBase", (0.64, 0.57, 0.48), 0.96)
    mat_slab_a = make_mat("ManiSlabLight", (0.82, 0.77, 0.68), 0.94)
    mat_slab_b = make_mat("ManiSlabSlate", (0.52, 0.54, 0.58), 0.95)
    mat_slab_red = make_mat("ManiSlabOchre", (0.74, 0.46, 0.32), 0.95)

    # Low stone wall core
    add_beveled_box("WallCore", (5.4, 1.35, 1.15), (0.0, 0.0, 0.40), (0, 0, 0), mat_base, 0.12)

    # Hand-stacked flat carved Mani stones along the top ridge
    rng = random.Random(519)
    mats = [mat_slab_a, mat_slab_b, mat_slab_red]
    for i in range(14):
        x = -2.35 + i * 0.36 + rng.uniform(-0.04, 0.04)
        y = rng.uniform(-0.22, 0.22)
        h = rng.uniform(0.22, 0.38)
        w = rng.uniform(0.32, 0.46)
        thick = rng.uniform(0.08, 0.14)
        lean = rng.uniform(-0.28, 0.28)
        yaw = rng.uniform(-0.25, 0.25)
        add_beveled_box(
            f"ManiSlab_{i}",
            (w, thick, h),
            (x, y, 0.98 + h * 0.38),
            (lean, rng.uniform(-0.08, 0.08), yaw),
            mats[i % len(mats)],
            0.02,
        )

    export_glb("ghibli_mani_wall.glb")


def build_cairn():
    """High-pass stacked Ladakhi stone cairn (Lhatse) for Norbu La & Umling La."""
    clear_scene()
    mats = [
        make_mat("CairnStone1", (0.68, 0.58, 0.46), 0.96),
        make_mat("CairnStone2", (0.52, 0.50, 0.54), 0.96),
        make_mat("CairnStone3", (0.78, 0.68, 0.52), 0.96),
    ]
    z = 0.0
    for idx, (rad, sx, sy, sz) in enumerate([
        (0.58, 1.18, 1.05, 0.48),
        (0.45, 1.12, 0.96, 0.46),
        (0.34, 1.08, 1.00, 0.44),
        (0.25, 1.05, 0.92, 0.42),
        (0.17, 1.02, 0.95, 0.44),
    ]):
        st = create_boulder_mesh(f"CairnStone_{idx}", 700 + idx * 17, rad, (sx, sy, sz), subdiv=1, planes=8)
        st.location = Vector((math.sin(idx * 1.9) * 0.04, math.cos(idx * 2.1) * 0.04, z))
        st.data.materials.append(mats[idx % len(mats)])
        z += rad * sz * 1.08

    export_glb("ghibli_cairn.glb")


if __name__ == "__main__":
    build_boulder_a()
    build_boulder_b()
    build_poplar()
    build_willow()
    build_fence()
    build_chorten()
    build_mani_wall()
    build_cairn()
    print("[PROPS] All 8 Ghibli Ladakh prop GLBs generated successfully!")
