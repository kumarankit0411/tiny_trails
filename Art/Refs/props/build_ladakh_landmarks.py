"""
Headless Blender 5.3 generator for richly detailed, hand-textured Studio Ghibli
Himalayan hero landmarks & village architecture (Option 2: painted gouache textures
+ smooth multi-segment bevels + lived-in architectural details).

Embeds hand-painted 512x512 textures from Art/Textures/Ghibli/ directly into GLBs:
  - ladakhi_house.glb       (tapered plastered walls, Rabsal bay window, ladder, shrubs, solar)
  - hanle_tea_house.glb     (veranda cafe, teal tin roof, cloth valance, teapot, A-frame menu)
  - hanle_monastery.glb     (stone citadel, tiered monk halls, prayer wheels, golden Dharma crown)
  - iao_observatory.glb     (paneled geodesic 2m HCT dome, spiral stair, weather mast, solar array, aux dome)
  - mace_telescope.glb      (lattice steel A-frame, concave honeycomb mirror dish, optical camera pod)
  - bro_bunker.glb          (river-stone masonry walls, corrugated yellow roof, timber deck, oxygen/fuel)
  - demchok_gate.glb        (stone plinths, Tibetan frieze beam, gilded upturned double roof)
  - village_bush.glb        (cozy pillowy Ghibli shrub cluster for hugging walls & paths)
  - village_stone_wall.glb  (curved/beveled dry-stone courtyard wall)
  - prayer_wheel_shrine.glb (cozy covered golden Tibetan prayer wheel kiosk)
"""

import math
import os
import random
import bpy
import bmesh
from mathutils import Vector, Euler

OUT_DIR = "/Users/ankitk/Desktop/projects/adv-camp-slice/Assets/Models/Landmarks"
TEX_DIR = "/Users/ankitk/Desktop/projects/adv-camp-slice/Art/Textures/Ghibli"
os.makedirs(OUT_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name: str, srgb, tex_file: str = "", roughness: float = 0.92, metallic: float = 0.0, emissive: bool = False):
    """Create a glTF-exportable PBR material with optional embedded hand-painted gouache texture."""
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
        if tex_file:
            tpath = os.path.join(TEX_DIR, tex_file)
            if os.path.exists(tpath):
                img = bpy.data.images.load(tpath, check_existing=True)
                img.pack()
                tex_node = nt.nodes.new("ShaderNodeTexImage")
                tex_node.image = img
                nt.links.new(tex_node.outputs["Color"], bsdf.inputs["Base Color"])
            else:
                lin = tuple(pow(max(0.0, c), 2.2) for c in srgb)
                bsdf.inputs["Base Color"].default_value = (lin[0], lin[1], lin[2], 1.0)
        else:
            lin = tuple(pow(max(0.0, c), 2.2) for c in srgb)
            bsdf.inputs["Base Color"].default_value = (lin[0], lin[1], lin[2], 1.0)
            if emissive and "Emission Color" in bsdf.inputs:
                bsdf.inputs["Emission Color"].default_value = (lin[0], lin[1], lin[2], 1.0)
                bsdf.inputs["Emission Strength"].default_value = 1.6
    return mat


def apply_box_uv(bm, scale: float = 0.25):
    """Clean triplanar box-projection UV mapping so every painted texture tiles crisply without stretch!"""
    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        n = face.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in face.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x * scale, co.y * scale
            elif ax >= ay:
                u, v = co.y * scale, co.z * scale
            else:
                u, v = co.x * scale, co.z * scale
            loop[uv_layer].uv = (u, v)


def apply_spherical_uv(bm, scale_u: float = 3.0, scale_v: float = 1.6):
    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        for loop in face.loops:
            v = loop.vert.co
            r = max(v.length, 0.001)
            ang = math.atan2(v.y, v.x) / math.tau + 0.5
            el = math.asin(max(-1.0, min(1.0, v.z / r))) / math.pi + 0.5
            loop[uv_layer].uv = (ang * scale_u, el * scale_v)


def set_smooth(obj, smooth: bool = True):
    for poly in obj.data.polygons:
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
    print(f"[LANDMARKS] Exported {path}")


def add_soft_box(name: str, bot_xy, top_xy, height: float, loc, mat, bevel_w: float = 0.08, segs: int = 3, rot=(0, 0, 0), uv_scale: float = 0.28, smooth: bool = True):
    """Smoothly beveled, softly rounded storybook battered architectural block with crisp triplanar UVs."""
    bm = bmesh.new()
    bx, by = bot_xy[0] * 0.5, bot_xy[1] * 0.5
    tx, ty = top_xy[0] * 0.5, top_xy[1] * 0.5
    hz = height * 0.5
    v0 = bm.verts.new((-bx, -by, -hz))
    v1 = bm.verts.new((bx, -by, -hz))
    v2 = bm.verts.new((bx, by, -hz))
    v3 = bm.verts.new((-bx, by, -hz))
    v4 = bm.verts.new((-tx, -ty, hz))
    v5 = bm.verts.new((tx, -ty, hz))
    v6 = bm.verts.new((tx, ty, hz))
    v7 = bm.verts.new((-tx, ty, hz))
    bm.faces.new((v3, v2, v1, v0))
    bm.faces.new((v4, v5, v6, v7))
    bm.faces.new((v0, v1, v5, v4))
    bm.faces.new((v1, v2, v6, v5))
    bm.faces.new((v2, v3, v7, v6))
    bm.faces.new((v3, v0, v4, v7))
    if bevel_w > 0.002:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel_w, segments=segs, affect="EDGES", clamp_overlap=True)
    bm.normal_update()
    apply_box_uv(bm, uv_scale)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(loc)
    obj.rotation_euler = Euler(rot, "XYZ")
    obj.data.materials.append(mat)
    bpy.context.collection.objects.link(obj)
    set_smooth(obj, smooth)
    return obj


def add_cyl(name: str, r_bot: float, r_top: float, height: float, segs: int, loc, mat, rot=(0, 0, 0), smooth=True, uv_scale: float = 0.30):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r_bot, radius2=r_top, depth=height)
    bm.normal_update()
    apply_box_uv(bm, uv_scale)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(loc)
    obj.rotation_euler = Euler(rot, "XYZ")
    obj.data.materials.append(mat)
    bpy.context.collection.objects.link(obj)
    set_smooth(obj, smooth)
    return obj


def add_bush_puff(name: str, center, radii, seed: int, mat):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
    for v in bm.verts:
        p = v.co
        n = 0.14 * math.sin(p.x * 3.5 + seed) * math.cos(p.y * 3.1 - seed) + 0.09 * math.sin(p.z * 4.0)
        v.co *= (1.0 + n)
        if v.co.z < -0.25:
            v.co.z = -0.25 + (v.co.z + 0.25) * 0.45
        v.co.x *= radii[0]
        v.co.y *= radii[1]
        v.co.z *= radii[2]
        v.co += Vector(center)
    bm.normal_update()
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    bpy.context.collection.objects.link(obj)
    set_smooth(obj, True)
    return obj


def add_detailed_window(prefix: str, x: float, y: float, z: float, rot_z: float, mat_frame, mat_eyebrow, mat_accent, mat_glass, scale: float = 1.0):
    """Ornate Himalayan multi-pane timber window with stepped painted lintel, mullions & flower sill."""
    w = 1.15 * scale
    h = 1.24 * scale
    dx = math.sin(rot_z)
    dy = -math.cos(rot_z)
    # Recessed timber frame
    add_soft_box(f"{prefix}_Frame", (w, 0.26 * scale), (w * 0.94, 0.26 * scale), h, (x, y, z), mat_frame, 0.02, 2, (0, 0, rot_z), 0.5)
    # Glowing pane
    add_soft_box(f"{prefix}_Glow", (w * 0.74, 0.22 * scale), (w * 0.72, 0.22 * scale), h * 0.74, (x + dx * 0.04, y + dy * 0.04, z), mat_glass, 0.01, 1, (0, 0, rot_z), 0.5, False)
    # Cross timber mullions (4-pane storybook look!)
    add_soft_box(f"{prefix}_MullV", (0.07 * scale, 0.26 * scale), (0.07 * scale, 0.26 * scale), h * 0.78, (x + dx * 0.06, y + dy * 0.06, z), mat_frame, 0.008, 1, (0, 0, rot_z), 0.6)
    add_soft_box(f"{prefix}_MullH", (w * 0.78, 0.26 * scale), (w * 0.78, 0.26 * scale), 0.07 * scale, (x + dx * 0.06, y + dy * 0.06, z + 0.08 * scale), mat_frame, 0.008, 1, (0, 0, rot_z), 0.6)
    # Painted stepped Tibetan lintel eyebrow (crimson + gold/turquoise accent)
    add_soft_box(f"{prefix}_Brow1", (w * 1.26, 0.34 * scale), (w * 1.34, 0.36 * scale), 0.16 * scale, (x + dx * 0.08, y + dy * 0.08, z + h * 0.52), mat_eyebrow, 0.02, 2, (0, 0, rot_z), 0.5)
    add_soft_box(f"{prefix}_Brow2", (w * 1.42, 0.40 * scale), (w * 1.46, 0.42 * scale), 0.14 * scale, (x + dx * 0.11, y + dy * 0.11, z + h * 0.65), mat_accent, 0.02, 2, (0, 0, rot_z), 0.5)
    # Timber window sill ledge
    add_soft_box(f"{prefix}_Sill", (w * 1.16, 0.36 * scale), (w * 1.16, 0.36 * scale), 0.10 * scale, (x + dx * 0.09, y + dy * 0.09, z - h * 0.52), mat_frame, 0.015, 2, (0, 0, rot_z), 0.5)


def build_ladakhi_house():
    """Richly textured Ghibli Ladakhi storybook home: stone masonry plinth, battered mud-plaster, Rabsal bay window, ladder, woodpile & foundation shrubs."""
    clear_scene()
    mat_stone = make_mat("HouseStone", (0.64, 0.58, 0.48), "ladakhi_stone_masonry.png")
    mat_plaster = make_mat("HousePlaster", (0.94, 0.90, 0.82), "ladakhi_plaster.png")
    mat_frieze = make_mat("HouseFrieze", (0.52, 0.14, 0.13), "tibetan_frieze.png")
    mat_wood = make_mat("HouseWood", (0.38, 0.25, 0.15), "carved_timber.png")
    mat_dark = make_mat("HouseDarkWood", (0.20, 0.13, 0.09))
    mat_gold = make_mat("HouseGold", (0.94, 0.76, 0.22))
    mat_teal = make_mat("HouseAccentTeal", (0.20, 0.52, 0.62))
    mat_glow = make_mat("WarmWindowGlow", (1.0, 0.78, 0.36), roughness=0.35, emissive=True)
    mat_solar = make_mat("SolarBlue", (0.12, 0.28, 0.52), roughness=0.3, metallic=0.2)
    mat_shrub = make_mat("HouseShrub", (0.28, 0.50, 0.22))

    # Rounded river-stone foundation plinth (-0.9m below ground for hill settling)
    add_soft_box("StonePlinth", (7.8, 6.2), (7.1, 5.6), 1.75, (0.0, 0.0, -0.25), mat_stone, 0.14, 3, uv_scale=0.32)
    # Softly battered hand-troweled mud-brick walls
    add_soft_box("MainWalls", (6.9, 5.4), (6.3, 4.9), 3.45, (0.0, 0.0, 2.10), mat_plaster, 0.16, 3, uv_scale=0.22)
    # Iconic crimson shing-tsag frieze with painted gold/turquoise diamonds!
    add_soft_box("TibetanFrieze", (6.55, 5.15), (6.85, 5.45), 0.58, (0.0, 0.0, 3.92), mat_frieze, 0.06, 2, uv_scale=0.38)
    add_soft_box("TimberCornice", (7.10, 5.70), (7.15, 5.75), 0.18, (0.0, 0.0, 4.28), mat_wood, 0.03, 2, uv_scale=0.35)
    add_soft_box("RoofParapet", (6.80, 5.40), (6.65, 5.25), 0.38, (0.0, 0.0, 4.52), mat_plaster, 0.07, 2, uv_scale=0.22)

    # Protruding round cedar roof rafters along front & back eaves
    for i in range(9):
        rx = -2.8 + i * 0.70
        add_cyl(f"RafterF_{i}", 0.085, 0.085, 0.48, 8, (rx, -2.68, 3.82), mat_wood, (math.pi * 0.5, 0, 0), True)
        add_cyl(f"RafterB_{i}", 0.085, 0.085, 0.48, 8, (rx, 2.68, 3.82), mat_wood, (math.pi * 0.5, 0, 0), True)

    # Covered timber front portico + stone entry stairs (-Y front)
    add_soft_box("EntryDeck", (2.5, 1.5), (2.4, 1.4), 0.55, (-1.85, -3.15, 0.45), mat_stone, 0.08, 2, uv_scale=0.4)
    add_soft_box("EntryStep", (2.1, 0.65), (2.0, 0.60), 0.28, (-1.85, -4.05, 0.22), mat_stone, 0.05, 2, uv_scale=0.4)
    add_soft_box("PorticoRoof", (2.7, 1.65), (2.5, 1.50), 0.20, (-1.85, -3.22, 3.05), mat_frieze, 0.04, 2, (-0.14, 0, 0), 0.45)
    for px in [-2.85, -0.85]:
        add_cyl(f"PorticoPost_{px}", 0.10, 0.09, 2.35, 8, (px, -3.72, 1.82), mat_wood)
    add_soft_box("DoorFrame", (1.42, 0.28), (1.36, 0.28), 2.15, (-1.85, -2.56, 1.65), mat_dark, 0.03, 2)
    add_soft_box("DoorLeaf", (1.08, 0.24), (1.06, 0.24), 1.95, (-1.85, -2.59, 1.58), mat_wood, 0.02, 2, uv_scale=0.5)

    # Protruding Tibetan Rabsal wooden bay-window balcony on the right front!
    add_soft_box("RabsalBase", (2.55, 0.78), (2.70, 0.88), 0.52, (1.45, -2.76, 1.48), mat_wood, 0.04, 2, uv_scale=0.45)
    add_soft_box("RabsalBody", (2.60, 0.82), (2.52, 0.78), 1.45, (1.45, -2.78, 2.38), mat_wood, 0.04, 2, uv_scale=0.45)
    add_soft_box("RabsalRoof", (2.95, 1.12), (2.75, 0.96), 0.22, (1.45, -2.84, 3.20), mat_frieze, 0.04, 2, (-0.15, 0, 0), 0.45)
    # 3 glowing mullions inside the Rabsal bay window!
    for gx in [0.75, 1.45, 2.15]:
        add_soft_box(f"RabsalPane_{gx}", (0.56, 0.16), (0.56, 0.16), 0.96, (gx, -3.14, 2.38), mat_glow, 0.01, 1, smooth=False)
    add_detailed_window("SideWinR", 3.32, 0.15, 2.25, math.pi * 0.5, mat_wood, mat_frieze, mat_teal, mat_glow, 0.96)
    add_detailed_window("SideWinL", -3.32, 0.45, 2.25, -math.pi * 0.5, mat_wood, mat_frieze, mat_gold, mat_glow, 0.92)

    # Rustic leaning wooden rooftop ladder + firewood shelter + chimney + rooftop solar panel!
    for rx in [3.42, 3.42]:
        pass
    for sy in [-1.55, -0.85]:
        add_cyl(f"LadderRail_{sy}", 0.055, 0.05, 4.7, 7, (3.62, sy, 2.38), mat_wood, (0.0, -0.20, 0.0))
    for r_i in range(8):
        rz = 0.55 + r_i * 0.52
        rx = 4.02 - r_i * 0.105
        add_cyl(f"Rung_{r_i}", 0.035, 0.035, 0.78, 6, (rx, -1.20, rz), mat_wood, (math.pi * 0.5, 0, 0))

    # Firewood pile + roof chimney + rooftop solar panel
    for row in range(3):
        for k in range(4 - row):
            add_cyl(f"Log_{row}_{k}", 0.095, 0.09, 1.25, 7, (-3.75 - k * 0.20 + row * 0.10, -0.3, 0.72 + row * 0.18), mat_wood, (math.pi * 0.5, 0, 0.04 * k))
    add_cyl("Chimney", 0.17, 0.14, 1.35, 10, (-2.1, 1.4, 5.1), mat_dark)
    add_cyl("ChimneyCap", 0.28, 0.05, 0.20, 10, (-2.1, 1.4, 5.82), mat_dark)
    add_soft_box("SolarPanel", (1.65, 1.15), (1.65, 1.15), 0.08, (1.7, 1.0, 4.95), mat_solar, 0.02, 1, (-0.42, 0, 0))
    for sx, sy in [(-3.1, -2.4), (3.1, -2.4), (3.1, 2.4)]:
        add_cyl(f"RoofPole_{sx}_{sy}", 0.045, 0.032, 1.35, 7, (sx, sy, 5.1), mat_wood)
        add_cyl(f"PoleTip_{sx}_{sy}", 0.09, 0.02, 0.20, 8, (sx, sy, 5.82), mat_gold)

    # Cozy Ghibli foundation shrubs hugging the stone corners (Image 1 signature grounding!)
    add_bush_puff("ShrubA", (3.65, -2.65, 0.58), (0.85, 0.78, 0.65), 11, mat_shrub)
    add_bush_puff("ShrubB", (2.85, -3.10, 0.46), (0.62, 0.58, 0.48), 17, mat_shrub)
    add_bush_puff("ShrubC", (-3.55, -2.75, 0.55), (0.78, 0.70, 0.58), 23, mat_shrub)

    export_glb("ladakhi_house.glb")


def build_hanle_tea_house():
    """Cozy storybook Hanle Biker Tea House: stone plinth, painted plaster, corrugated teal roof, timber veranda, striped awning, A-frame chalkboard, teapot & shrubs."""
    clear_scene()
    mat_stone = make_mat("TeaStone", (0.60, 0.54, 0.45), "ladakhi_stone_masonry.png")
    mat_plaster = make_mat("TeaPlaster", (0.96, 0.92, 0.84), "ladakhi_plaster.png")
    mat_teal = make_mat("TeaTealRoof", (0.14, 0.46, 0.40), "corrugated_teal.png")
    mat_wood = make_mat("TeaWood", (0.38, 0.25, 0.15), "carved_timber.png")
    mat_frieze = make_mat("TeaFrieze", (0.52, 0.15, 0.14), "tibetan_frieze.png")
    mat_dark = make_mat("TeaDark", (0.18, 0.13, 0.10))
    mat_glow = make_mat("WarmWindowGlow", (1.0, 0.78, 0.36), roughness=0.35, emissive=True)
    mat_can = make_mat("FuelCanRed", (0.82, 0.18, 0.14))
    mat_brass = make_mat("BrassTeapot", (0.94, 0.76, 0.24), roughness=0.35, metallic=0.35)
    mat_mug = make_mat("EnamelMugBlue", (0.18, 0.56, 0.78))
    mat_shrub = make_mat("TeaShrub", (0.28, 0.52, 0.22))

    # Broad coursed-stone veranda terrace + wide wooden front steps
    add_soft_box("VerandaPlinth", (9.2, 8.8), (8.6, 8.2), 1.65, (0.0, -0.75, -0.32), mat_stone, 0.14, 3, uv_scale=0.32)
    add_soft_box("FrontStep", (3.6, 0.9), (3.4, 0.8), 0.32, (0.0, -5.05, 0.24), mat_stone, 0.06, 2, uv_scale=0.4)
    # Softly battered cream mud-plaster cafe body
    add_soft_box("CafeWalls", (7.8, 5.6), (7.3, 5.2), 3.35, (0.0, 0.45, 2.02), mat_plaster, 0.15, 3, uv_scale=0.22)
    add_soft_box("CafeFrieze", (7.45, 5.35), (7.65, 5.55), 0.44, (0.0, 0.45, 3.68), mat_frieze, 0.05, 2, uv_scale=0.40)

    # Gently pitched corrugated emerald-teal tin roof + overhanging veranda awning + decorative valance!
    add_soft_box("MainRoof", (8.8, 6.6), (8.6, 6.4), 0.34, (0.0, 0.40, 4.02), mat_teal, 0.06, 2, (-0.11, 0, 0), 0.28)
    add_soft_box("RoofRidge", (8.9, 0.42), (8.9, 0.28), 0.24, (0.0, 3.45, 4.38), mat_frieze, 0.04, 2)
    add_soft_box("PorchAwning", (8.6, 3.05), (8.5, 2.95), 0.22, (0.0, -3.55, 3.08), mat_teal, 0.05, 2, (-0.18, 0, 0), 0.30)
    add_soft_box("AwningValance", (8.55, 0.16), (8.55, 0.16), 0.38, (0.0, -4.92, 2.66), mat_frieze, 0.02, 2, uv_scale=0.48)

    # Timber veranda posts with diagonal knee-braces + wooden veranda railings!
    for px in [-3.7, -1.45, 1.45, 3.7]:
        add_cyl(f"PorchPost_{px}", 0.13, 0.11, 2.75, 9, (px, -4.65, 1.72), mat_wood)
        add_soft_box(f"PostPlinth_{px}", (0.36, 0.36), (0.28, 0.28), 0.30, (px, -4.65, 0.52), mat_stone, 0.04, 2)
        add_soft_box(f"Brace_{px}", (0.10, 0.58), (0.10, 0.58), 0.12, (px, -4.35, 2.55), mat_wood, 0.02, 1, (0.65, 0, 0))
    for rx in [-2.58, 2.58]:
        add_soft_box(f"VerandaRail_{rx}", (2.25, 0.10), (2.25, 0.10), 0.12, (rx, -4.65, 1.22), mat_wood, 0.02, 1)
        add_soft_box(f"VerandaMid_{rx}", (2.25, 0.08), (2.25, 0.08), 0.08, (rx, -4.65, 0.86), mat_wood, 0.015, 1)

    # Hanging glowing brass entrance lantern!
    add_cyl("LanternChain", 0.025, 0.025, 0.45, 6, (0.0, -4.55, 2.55), mat_dark)
    add_cyl("LanternGlow", 0.16, 0.13, 0.32, 8, (0.0, -4.55, 2.22), mat_glow)
    add_cyl("LanternCap", 0.22, 0.05, 0.12, 8, (0.0, -4.55, 2.40), mat_brass)

    # Cozy wooden cafe benches, chai table, brass teapot & enamel mugs
    for sx in [-2.45, 2.45]:
        add_soft_box(f"BenchTop_{sx}", (2.15, 0.58), (2.15, 0.58), 0.11, (sx, -3.75, 0.90), mat_wood, 0.02, 2, uv_scale=0.5)
        add_soft_box(f"BenchLegA_{sx}", (0.14, 0.48), (0.12, 0.44), 0.44, (sx - 0.80, -3.75, 0.64), mat_dark, 0.015, 1)
        add_soft_box(f"BenchLegB_{sx}", (0.14, 0.48), (0.12, 0.44), 0.44, (sx + 0.80, -3.75, 0.64), mat_dark, 0.015, 1)
    add_soft_box("ChaiTable", (1.05, 0.68), (1.05, 0.68), 0.58, (2.45, -3.02, 0.74), mat_wood, 0.025, 2, uv_scale=0.5)
    add_cyl("TeapotBody", 0.17, 0.11, 0.26, 12, (2.35, -3.02, 1.15), mat_brass)
    add_cyl("TeaMug1", 0.06, 0.06, 0.11, 10, (2.68, -2.95, 1.09), mat_mug)
    add_cyl("TeaMug2", 0.06, 0.06, 0.11, 10, (2.62, -3.16, 1.09), mat_mug)

    # Rustic chalkboard A-frame menu easel right outside the steps!
    add_soft_box("EaselFront", (0.78, 0.08), (0.74, 0.08), 1.12, (2.35, -5.25, 0.68), mat_dark, 0.02, 1, (-0.18, 0, -0.25))
    add_soft_box("EaselBack", (0.78, 0.08), (0.74, 0.08), 1.12, (2.42, -5.02, 0.68), mat_wood, 0.02, 1, (0.18, 0, -0.25))

    # Cafe door + 2 detailed multi-pane glowing windows
    add_soft_box("CafeDoor", (1.32, 0.24), (1.28, 0.24), 2.15, (0.0, -2.22, 1.56), mat_wood, 0.03, 2, uv_scale=0.5)
    add_soft_box("CafeDoorBrow", (1.72, 0.36), (1.78, 0.38), 0.24, (0.0, -2.30, 2.74), mat_frieze, 0.03, 2)
    add_detailed_window("CafeWinL", -2.25, -2.22, 2.08, 0.0, mat_wood, mat_frieze, mat_brass, mat_glow, 1.08)
    add_detailed_window("CafeWinR", 2.25, -2.22, 2.08, 0.0, mat_wood, mat_frieze, mat_brass, mat_glow, 1.08)

    # Stacked red fuel jerrycans + iron woodstove chimney + shrubs hugging foundation
    for i in range(4):
        add_soft_box(f"FuelCan_{i}", (0.40, 0.25), (0.38, 0.23), 0.58, (-4.35, -2.4 + i * 0.42, 0.74), mat_can, 0.035, 2, (0, 0, 0.12 * i))
        add_cyl(f"CanCap_{i}", 0.055, 0.055, 0.09, 8, (-4.30, -2.4 + i * 0.42, 1.06), mat_dark)
    add_cyl("CafeChimney", 0.18, 0.15, 1.65, 10, (-2.7, 1.9, 4.75), mat_dark)
    add_bush_puff("TeaShrubL", (-4.45, -4.45, 0.62), (0.95, 0.85, 0.70), 31, mat_shrub)
    add_bush_puff("TeaShrubR", (4.55, -3.95, 0.58), (0.88, 0.80, 0.64), 37, mat_shrub)

    export_glb("hanle_tea_house.glb")


def build_hanle_monastery():
    """Grand 17th-century Hanle Drukpa Gompa: battered stone citadel, tiered plastered halls, prayer-wheel gallery, saffron Dukhang & golden Dharma crown."""
    clear_scene()
    mat_stone = make_mat("GompaStone", (0.64, 0.56, 0.46), "ladakhi_stone_masonry.png")
    mat_plaster = make_mat("GompaPlaster", (0.95, 0.92, 0.85), "ladakhi_plaster.png")
    mat_saffron = make_mat("GompaSaffron", (0.88, 0.52, 0.18), "saffron_plaster.png")
    mat_frieze = make_mat("GompaFrieze", (0.52, 0.14, 0.13), "tibetan_frieze.png")
    mat_wood = make_mat("GompaWood", (0.34, 0.22, 0.14), "carved_timber.png")
    mat_gold = make_mat("GompaGold", (0.96, 0.78, 0.18), roughness=0.35, metallic=0.35)
    mat_glow = make_mat("WarmWindowGlow", (1.0, 0.78, 0.36), roughness=0.35, emissive=True)

    # Massive battered stone citadel crag foundation (-3.0m deep)
    add_soft_box("CitadelBase", (25.5, 19.0), (21.6, 15.8), 5.6, (0.0, 0.0, -0.2), mat_stone, 0.22, 3, uv_scale=0.18)
    # Processional stone stairs + crimson entrance portico
    add_soft_box("CourtyardDeck", (10.2, 6.0), (9.2, 5.2), 2.9, (0.0, -9.2, 0.85), mat_stone, 0.14, 3, uv_scale=0.22)
    for st in range(6):
        add_soft_box(f"Stair_{st}", (4.8, 0.85), (4.8, 0.85), 0.38, (0.0, -12.2 + st * 0.65, 0.25 + st * 0.36), mat_plaster, 0.04, 2, uv_scale=0.35)
    # Ornate monastery entrance portico with twin carved columns
    add_soft_box("PorticoLintel", (5.2, 2.2), (5.5, 2.4), 0.65, (0.0, -7.8, 5.8), mat_frieze, 0.06, 2, uv_scale=0.38)
    for px in [-2.1, 2.1]:
        add_cyl(f"PorticoCol_{px}", 0.24, 0.20, 3.2, 10, (px, -8.5, 4.0), mat_frieze)

    # Golden spinning Prayer-Wheel Gallery along front courtyard terrace!
    for pw in range(7):
        wx = -4.2 + pw * 1.4
        if abs(wx) < 1.8:
            continue
        add_cyl(f"PrayerWheel_{pw}", 0.28, 0.28, 0.82, 10, (wx, -10.8, 2.85), mat_gold)
        add_soft_box(f"PWRoof_{pw}", (0.72, 0.68), (0.65, 0.60), 0.14, (wx, -10.8, 3.42), mat_frieze, 0.02, 1)

    # Lower Monk Assembly Quarters (battered white plaster + ornate crimson frieze)
    add_soft_box("LowerHall", (21.2, 15.2), (19.0, 13.4), 5.8, (0.0, 0.0, 5.2), mat_plaster, 0.18, 3, uv_scale=0.16)
    add_soft_box("LowerFrieze", (19.4, 13.8), (19.9, 14.3), 0.95, (0.0, 0.0, 8.35), mat_frieze, 0.07, 2, uv_scale=0.34)
    for sx in [-8.8, 8.8]:
        add_soft_box(f"WingTower_{sx}", (5.8, 10.2), (5.0, 9.0), 6.6, (sx, -1.2, 5.8), mat_plaster, 0.16, 3, uv_scale=0.18)
        add_soft_box(f"WingFrieze_{sx}", (5.2, 9.2), (5.5, 9.5), 0.80, (sx, -1.2, 9.35), mat_frieze, 0.06, 2, uv_scale=0.36)

    # Mid Sacred Assembly Tier + Cantilevered Timber Balcony
    add_soft_box("MidHall", (14.6, 11.0), (13.0, 9.6), 4.8, (0.0, 0.6, 10.7), mat_plaster, 0.16, 3, uv_scale=0.18)
    add_soft_box("MidFrieze", (13.3, 9.9), (13.8, 10.4), 0.85, (0.0, 0.6, 13.35), mat_frieze, 0.06, 2, uv_scale=0.35)
    add_soft_box("MonkBalcony", (6.8, 1.35), (7.0, 1.45), 0.95, (0.0, -5.05, 10.6), mat_wood, 0.05, 2, uv_scale=0.38)

    # Upper Saffron-Plaster Dukhang Sanctum + Gilded Dharma Wheel Crown!
    add_soft_box("TopShrine", (9.2, 7.6), (8.2, 6.6), 4.0, (0.0, 0.8, 15.6), mat_saffron, 0.14, 3, uv_scale=0.20)
    add_soft_box("TopFrieze", (8.6, 7.0), (9.1, 7.5), 0.78, (0.0, 0.8, 17.85), mat_frieze, 0.06, 2, uv_scale=0.38)
    add_soft_box("GoldCornice", (9.5, 7.9), (9.6, 8.0), 0.28, (0.0, 0.8, 18.35), mat_gold, 0.04, 2)
    add_cyl("GanjiraBase", 1.25, 0.80, 0.72, 14, (0.0, 0.8, 18.85), mat_gold)
    add_cyl("GanjiraSpire", 0.45, 0.12, 2.55, 14, (0.0, 0.8, 20.40), mat_gold)
    # Golden Dharma Wheel medallion on front sanctum parapet!
    add_cyl("DharmaWheel", 0.95, 0.95, 0.18, 16, (0.0, -3.25, 19.35), mat_gold, (math.pi * 0.5, 0, 0))
    for cx in [-4.0, 4.0]:
        for cy in [-2.6, 4.2]:
            add_cyl(f"CornerFinial_{cx}_{cy}", 0.28, 0.10, 1.25, 10, (cx, cy, 19.10), mat_gold)

    # Detailed multi-pane painted Tibetan windows on every tier!
    for wx in [-6.8, -4.1, -1.4, 1.4, 4.1, 6.8]:
        add_detailed_window(f"LowWin_{wx}", wx, -7.2, 6.0, 0.0, mat_wood, mat_frieze, mat_gold, mat_glow, 1.22)
    for wx in [-4.4, -1.5, 1.5, 4.4]:
        add_detailed_window(f"MidWin_{wx}", wx, -4.65, 11.2, 0.0, mat_wood, mat_frieze, mat_gold, mat_glow, 1.18)
    for wx in [-2.2, 0.0, 2.2]:
        add_detailed_window(f"TopWin_{wx}", wx, -2.75, 15.8, 0.0, mat_wood, mat_frieze, mat_gold, mat_glow, 1.02)

    export_glb("hanle_monastery.glb")


def build_iao_observatory():
    """Detailed Mt. Saraswati IAO Sky Observatory (4,500 m): paneled 2m HCT geodesic dome, open shutter revealing telescope, spiral stairs, weather mast, sat dish, solar array & GROWTH-India aux dome!"""
    clear_scene()
    mat_stone = make_mat("IAOStone", (0.62, 0.58, 0.52), "ladakhi_stone_masonry.png")
    mat_panel = make_mat("IAODomePanels", (0.95, 0.96, 0.98), "observatory_panels.png", roughness=0.45)
    mat_plaster = make_mat("IAOWingPlaster", (0.92, 0.90, 0.86), "ladakhi_plaster.png")
    mat_steel = make_mat("IAOSteel", (0.30, 0.36, 0.44), roughness=0.50, metallic=0.35)
    mat_dark = make_mat("IAODark", (0.14, 0.18, 0.24), roughness=0.45)
    mat_orange = make_mat("IAOSafetyOrange", (0.92, 0.46, 0.14))
    mat_gold = make_mat("MirrorGold", (0.96, 0.80, 0.28), roughness=0.25, metallic=0.55)
    mat_glass = make_mat("IAOGlowWin", (0.80, 0.92, 1.0), roughness=0.3, emissive=True)
    mat_solar = make_mat("IAOSolar", (0.10, 0.26, 0.52), roughness=0.32, metallic=0.25)

    # Broad coursed-stone hillside foundation terrace (-1.8m deep)
    add_cyl("SummitPad", 12.2, 11.4, 2.8, 24, (0.0, 0.0, -0.6), mat_stone, smooth=False, uv_scale=0.22)
    # Main 2m HCT paneled drum + elevated steel catwalk balcony + full safety handrail
    add_cyl("MainDrum", 7.6, 7.4, 6.4, 24, (0.0, 0.0, 4.0), mat_panel, smooth=True, uv_scale=0.20)
    add_cyl("DrumBaseBand", 7.8, 7.7, 1.1, 24, (0.0, 0.0, 1.3), mat_steel, smooth=False)
    add_cyl("CatwalkDeck", 9.0, 8.9, 0.38, 24, (0.0, 0.0, 7.05), mat_steel, smooth=False)
    add_cyl("CatwalkTopRail", 8.92, 8.92, 0.10, 24, (0.0, 0.0, 8.05), mat_orange, smooth=False)
    add_cyl("CatwalkMidRail", 8.92, 8.92, 0.07, 24, (0.0, 0.0, 7.60), mat_steel, smooth=False)
    for i in range(20):
        ang = math.tau * i / 20
        add_cyl(f"Stanchion_{i}", 0.06, 0.06, 1.05, 6, (math.cos(ang) * 8.85, math.sin(ang) * 8.85, 7.55), mat_steel)

    # Exterior curving steel access stairs climbing from terrace to catwalk!
    for st in range(14):
        ang = -0.35 - st * 0.14
        r = 8.45
        sz = 1.15 + st * 0.42
        add_soft_box(f"CatStep_{st}", (1.35, 0.42), (1.35, 0.42), 0.10, (math.cos(ang) * r, math.sin(ang) * r, sz), mat_steel, 0.015, 1, (0, 0, ang), smooth=False)

    # Paneled geodesic hemispherical 2m HCT main observatory dome!
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=28, v_segments=16, radius=7.45)
    for v in list(bm.verts):
        if v.co.z < -0.1:
            v.co.z = 0.0
    bm.normal_update()
    apply_spherical_uv(bm, 4.0, 2.0)
    mesh = bpy.data.meshes.new("MainGeodesicDome")
    bm.to_mesh(mesh)
    bm.free()
    dome = bpy.data.objects.new("MainGeodesicDome", mesh)
    dome.location = Vector((0.0, 0.0, 7.15))
    dome.data.materials.append(mat_panel)
    bpy.context.collection.objects.link(dome)
    set_smooth(dome, True)

    # Twin raised shutter arch ribs + recessed dark viewing aperture + telescope barrel & golden mirror glint!
    add_soft_box("ShutterWell", (2.2, 15.2), (2.0, 14.8), 7.6, (0.0, 0.0, 10.9), mat_dark, 0.12, 2)
    add_soft_box("ShutterDoorL", (0.72, 15.6), (0.68, 15.2), 7.9, (-1.45, 0.0, 11.0), mat_steel, 0.06, 2)
    add_soft_box("ShutterDoorR", (0.72, 15.6), (0.68, 15.2), 7.9, (1.45, 0.0, 11.0), mat_steel, 0.06, 2)
    add_cyl("HCTTelescopeTube", 0.95, 0.85, 5.2, 14, (0.0, -3.6, 11.4), mat_steel, (0.95, 0.0, 0.0))
    add_cyl("HCTMirrorGlint", 0.78, 0.78, 0.18, 14, (0.0, -5.8, 12.8), mat_gold, (0.95, 0.0, 0.0))

    # Detailed Science Control Wing (stone base, plastered walls, panoramic bay windows, weather mast & sat dish!)
    add_soft_box("CtrlPlinth", (12.2, 7.4), (11.8, 7.0), 2.2, (12.0, 0.0, -0.2), mat_stone, 0.12, 2, uv_scale=0.28)
    add_soft_box("CtrlWing", (11.4, 6.6), (11.0, 6.2), 4.8, (12.0, 0.0, 3.1), mat_plaster, 0.12, 3, uv_scale=0.22)
    add_soft_box("CtrlRoof", (12.0, 7.2), (12.0, 7.2), 0.36, (12.0, 0.0, 5.65), mat_steel, 0.06, 2)
    add_soft_box("CtrlOrangeBand", (11.5, 6.7), (11.5, 6.7), 0.44, (12.0, 0.0, 5.15), mat_orange, 0.03, 2)
    for wx in [8.4, 12.0, 15.6]:
        add_soft_box(f"CtrlWinFrame_{wx}", (2.6, 0.30), (2.6, 0.30), 1.65, (wx, -3.22, 3.45), mat_steel, 0.03, 2)
        add_soft_box(f"CtrlWinGlow_{wx}", (2.3, 0.28), (2.3, 0.28), 1.35, (wx, -3.28, 3.45), mat_glass, 0.01, 1, smooth=False)
    # Rooftop weather mast + anemometer crossarm + white sat comms dish!
    add_cyl("WeatherMast", 0.10, 0.06, 4.4, 8, (16.4, 1.8, 7.9), mat_panel)
    add_cyl("AnemometerArm", 0.04, 0.04, 1.8, 6, (16.4, 1.8, 9.6), mat_orange, (0, math.pi * 0.5, 0))
    add_cyl("SatMount", 0.18, 0.14, 1.4, 8, (10.2, 1.6, 6.4), mat_steel)
    add_cyl("SatDish", 1.35, 0.25, 0.55, 16, (10.2, 1.4, 7.35), mat_panel, (0.72, 0.25, 0.0))

    # Secondary GROWTH-India Robotic Telescope Dome (paneled + catwalk)
    add_cyl("AuxPad", 5.8, 5.4, 2.2, 18, (-12.0, 4.2, -0.3), mat_stone, smooth=False, uv_scale=0.25)
    add_cyl("AuxDrum", 4.4, 4.2, 4.6, 18, (-12.0, 4.2, 2.8), mat_panel, smooth=True, uv_scale=0.24)
    add_cyl("AuxCatwalk", 5.1, 5.0, 0.26, 18, (-12.0, 4.2, 4.95), mat_orange, smooth=False)
    bm2 = bmesh.new()
    bmesh.ops.create_uvsphere(bm2, u_segments=20, v_segments=12, radius=4.3)
    for v in list(bm2.verts):
        if v.co.z < -0.1:
            v.co.z = 0.0
    bm2.normal_update()
    apply_spherical_uv(bm2, 3.0, 1.6)
    m2 = bpy.data.meshes.new("AuxGeodesicDome")
    bm2.to_mesh(m2)
    bm2.free()
    d2 = bpy.data.objects.new("AuxGeodesicDome", m2)
    d2.location = Vector((-12.0, 4.2, 5.05))
    d2.data.materials.append(mat_panel)
    bpy.context.collection.objects.link(d2)
    set_smooth(d2, True)
    add_soft_box("AuxSlit", (1.45, 8.8), (1.35, 8.6), 4.4, (-12.0, 4.2, 7.2), mat_dark, 0.08, 2)

    # Photovoltaic Solar Array Banks powering the observatory!
    for s_i in range(4):
        sx = 6.2 + s_i * 3.1
        add_cyl(f"SolarPost_{s_i}", 0.10, 0.09, 1.3, 6, (sx, -6.4, 0.85), mat_steel)
        add_soft_box(f"SolarBank_{s_i}", (2.6, 1.75), (2.6, 1.75), 0.10, (sx, -6.4, 1.55), mat_solar, 0.02, 1, (-0.48, 0, 0))

    export_glb("iao_observatory.glb")


def build_mace_telescope():
    """Detailed MACE 21m Cherenkov Gamma-Ray Telescope with lattice A-frame, bogie trucks, concave honeycomb dish & camera baffle."""
    clear_scene()
    mat_stone = make_mat("MacePad", (0.64, 0.60, 0.54), "ladakhi_stone_masonry.png")
    mat_steel = make_mat("MaceSteel", (0.56, 0.62, 0.68), roughness=0.50, metallic=0.35)
    mat_dark = make_mat("MaceDark", (0.22, 0.26, 0.32), roughness=0.50, metallic=0.4)
    mat_mirror = make_mat("MaceMirror", (0.86, 0.92, 0.98), "observatory_panels.png", roughness=0.22, metallic=0.45)
    mat_cam = make_mat("MaceCamPod", (0.95, 0.74, 0.16), roughness=0.45)

    add_cyl("MacePad", 15.0, 14.2, 2.4, 24, (0.0, 0.0, -0.5), mat_stone, smooth=False, uv_scale=0.18)
    add_cyl("AzimuthRail", 11.6, 11.6, 0.55, 24, (0.0, 0.0, 0.85), mat_dark, smooth=False)

    # Open lattice A-frame towers with bogie wheel trucks & horizontal cross-ties!
    for sx in [-1.0, 1.0]:
        add_soft_box(f"BogieF_{sx}", (2.0, 2.6), (1.8, 2.4), 1.1, (sx * 8.0, -3.4, 1.45), mat_dark, 0.06, 2)
        add_soft_box(f"BogieR_{sx}", (2.0, 2.6), (1.8, 2.4), 1.1, (sx * 8.0, 3.8, 1.45), mat_dark, 0.06, 2)
        add_soft_box(f"LegF_{sx}", (0.95, 1.1), (0.72, 0.85), 12.6, (sx * 6.9, -2.2, 7.0), mat_steel, 0.04, 2, (-0.22, sx * 0.12, 0))
        add_soft_box(f"LegR_{sx}", (0.95, 1.1), (0.72, 0.85), 12.6, (sx * 6.9, 2.6, 7.0), mat_steel, 0.04, 2, (0.22, sx * 0.12, 0))
        # Mid-height steel cross-braces
        add_soft_box(f"CrossTie1_{sx}", (0.45, 5.2), (0.45, 5.2), 0.48, (sx * 7.2, 0.2, 4.8), mat_steel, 0.02, 1)
        add_soft_box(f"CrossTie2_{sx}", (0.45, 3.6), (0.45, 3.6), 0.45, (sx * 6.6, 0.2, 8.6), mat_steel, 0.02, 1)
        add_soft_box(f"TowerCap_{sx}", (1.8, 3.0), (1.6, 2.8), 1.5, (sx * 5.9, 0.2, 12.8), mat_dark, 0.06, 2)

    add_cyl("MainAxle", 0.68, 0.68, 15.0, 14, (0.0, 0.2, 12.8), mat_dark, (0, math.pi * 0.5, 0))

    # Concave parabolic 21m mirror dish with honeycomb panel texture!
    tilt = 0.54
    pivot = Vector((0.0, 0.2, 13.3))
    rot_m = Euler((tilt, 0.0, 0.0), "XYZ").to_matrix().to_4x4()

    bm = bmesh.new()
    c_v = bm.verts.new((0.0, 0.0, 0.0))
    rings = []
    for r_idx, rad in enumerate([3.5, 7.0, 10.6]):
        segs = 6 * (r_idx + 1)
        depth = (rad * rad) / 44.0
        rings.append([bm.verts.new((rad * math.cos(math.tau * s / segs), -depth, rad * math.sin(math.tau * s / segs))) for s in range(segs)])
    for s in range(len(rings[0])):
        bm.faces.new((c_v, rings[0][s], rings[0][(s + 1) % len(rings[0])]))
    for ri in range(len(rings) - 1):
        ra, rb = rings[ri], rings[ri + 1]
        na, nb = len(ra), len(rb)
        for j in range(nb):
            jn = (j + 1) % nb
            ia = int(j * na / nb) % na
            ian = int(jn * na / nb) % na
            bm.faces.new((ra[ia], rb[j], rb[jn]) if ia == ian else (ra[ia], rb[j], rb[jn], ra[ian]))
    bmesh.ops.transform(bm, matrix=rot_m, verts=bm.verts)
    for v in bm.verts:
        v.co += pivot
    bm.normal_update()
    apply_box_uv(bm, 0.14)
    dish_mesh = bpy.data.meshes.new("ParabolicMirrorDish")
    bm.to_mesh(dish_mesh)
    bm.free()
    dish_obj = bpy.data.objects.new("ParabolicMirrorDish", dish_mesh)
    dish_obj.data.materials.append(mat_mirror)
    bpy.context.collection.objects.link(dish_obj)
    set_smooth(dish_obj, False)

    # Space-frame backing ring + counterweights
    back_pos = pivot + (rot_m @ Vector((0.0, 1.0, 0.0)))
    add_cyl("BackingTruss", 9.8, 9.0, 0.90, 12, back_pos, mat_dark, (math.pi * 0.5 + tilt, 0.0, 0.0), False)
    cw_pos = pivot + (rot_m @ Vector((0.0, 3.2, -3.2)))
    add_soft_box("Counterweight", (5.4, 1.6), (5.2, 1.5), 1.8, cw_pos, mat_dark, 0.08, 2, (tilt, 0, 0))

    # Focal Cherenkov camera pod + baffled hood + quad struts
    cam_world = pivot + (rot_m @ Vector((0.0, -14.2, 0.0)))
    add_soft_box("FocalCameraPod", (2.5, 1.9), (2.3, 1.7), 2.5, cam_world, mat_cam, 0.10, 2, (tilt, 0, 0))
    hood_world = pivot + (rot_m @ Vector((0.0, -13.1, 0.0)))
    add_soft_box("CameraHood", (2.1, 0.7), (1.9, 0.7), 2.1, hood_world, mat_dark, 0.05, 1, (tilt, 0, 0))
    for i in range(4):
        ang = math.pi * 0.25 + i * math.pi * 0.5
        p0 = pivot + (rot_m @ Vector((math.cos(ang) * 9.3, -1.8, math.sin(ang) * 9.3)))
        mid = (p0 + cam_world) * 0.5
        vec = cam_world - p0
        quat = Vector((0, 0, 1)).rotation_difference(vec.normalized())
        add_cyl(f"Strut_{i}", 0.15, 0.11, vec.length, 6, mid, mat_steel, quat.to_euler("XYZ"), False)

    export_glb("mace_telescope.glb")


def build_bro_bunker():
    """Textured river-stone & corrugated BRO yellow-roof High-Altitude Cafe / Summit Oxygen Shelter."""
    clear_scene()
    mat_stone = make_mat("BunkerStone", (0.58, 0.55, 0.50), "ladakhi_stone_masonry.png")
    mat_yellow = make_mat("BROYellowRoof", (0.96, 0.78, 0.14), "corrugated_yellow.png")
    mat_navy = make_mat("BRONavy", (0.16, 0.24, 0.38))
    mat_wood = make_mat("BunkerWood", (0.36, 0.24, 0.14), "carved_timber.png")
    mat_glow = make_mat("WarmWindowGlow", (1.0, 0.78, 0.38), roughness=0.35, emissive=True)
    mat_can = make_mat("FuelCanRed", (0.82, 0.18, 0.14))
    mat_o2 = make_mat("OxygenCylinder", (0.14, 0.58, 0.74))

    add_soft_box("StonePad", (9.6, 6.8), (9.0, 6.2), 1.75, (0.0, -0.3, -0.35), mat_stone, 0.14, 3, uv_scale=0.32)
    add_soft_box("StoneWalls", (8.4, 5.2), (7.9, 4.8), 3.2, (0.0, 0.0, 1.98), mat_stone, 0.14, 3, uv_scale=0.30)
    add_soft_box("NavyBand", (8.25, 5.15), (8.15, 5.05), 0.65, (0.0, 0.0, 0.90), mat_navy, 0.05, 2)
    # Corrugated BRO yellow pitched snow roof!
    add_soft_box("YellowRoofL", (9.2, 3.5), (9.2, 3.5), 0.28, (0.0, -1.52, 3.78), mat_yellow, 0.05, 2, (-0.24, 0, 0), 0.30)
    add_soft_box("YellowRoofR", (9.2, 3.5), (9.2, 3.5), 0.28, (0.0, 1.52, 3.78), mat_yellow, 0.05, 2, (0.24, 0, 0), 0.30)
    add_soft_box("RoofCap", (9.3, 0.48), (9.3, 0.32), 0.24, (0.0, 0.0, 4.22), mat_navy, 0.04, 2)
    # Timber porch deck, glowing windows, oxygen cylinders & fuel cans
    add_soft_box("PorchDeck", (3.2, 1.4), (3.1, 1.3), 0.30, (-2.2, -3.05, 0.52), mat_wood, 0.04, 2, uv_scale=0.45)
    add_soft_box("BunkerDoor", (1.26, 0.24), (1.22, 0.24), 2.10, (-2.2, -2.52, 1.58), mat_wood, 0.03, 2, uv_scale=0.5)
    add_detailed_window("BunkWin1", 0.55, -2.52, 2.10, 0.0, mat_navy, mat_yellow, mat_navy, mat_glow, 1.05)
    add_detailed_window("BunkWin2", 2.55, -2.52, 2.10, 0.0, mat_navy, mat_yellow, mat_navy, mat_glow, 1.05)
    add_cyl("StovePipe", 0.16, 0.14, 1.55, 8, (2.9, 1.4, 4.55), mat_navy)
    for i in range(3):
        add_soft_box(f"BROCan_{i}", (0.38, 0.25), (0.36, 0.24), 0.56, (4.55, -1.3 + i * 0.48, 0.78), mat_can, 0.03, 2)
    for i in range(2):
        add_cyl(f"O2Tank_{i}", 0.14, 0.14, 1.15, 10, (-4.45, -1.2 + i * 0.42, 1.05), mat_o2)

    export_glb("bro_bunker.glb")


def build_demchok_gate():
    """Ornate hand-textured Tibetan-Ladakhi Demchok Frontier Welcome Archway."""
    clear_scene()
    mat_stone = make_mat("GateStone", (0.64, 0.58, 0.48), "ladakhi_stone_masonry.png")
    mat_plaster = make_mat("GatePlaster", (0.95, 0.92, 0.85), "ladakhi_plaster.png")
    mat_frieze = make_mat("GateFrieze", (0.54, 0.14, 0.13), "tibetan_frieze.png")
    mat_wood = make_mat("GateWood", (0.36, 0.23, 0.14), "carved_timber.png")
    mat_gold = make_mat("GateGold", (0.96, 0.78, 0.18), roughness=0.38, metallic=0.35)

    for sy in [-6.5, 6.5]:
        add_soft_box(f"PillarPlinth_{sy}", (2.4, 2.4), (2.0, 2.0), 1.9, (0.0, sy, -0.1), mat_stone, 0.12, 3, uv_scale=0.34)
        add_soft_box(f"PillarShaft_{sy}", (1.75, 1.75), (1.42, 1.42), 4.9, (0.0, sy, 3.2), mat_plaster, 0.12, 3, uv_scale=0.25)
        add_soft_box(f"PillarCollar_{sy}", (1.68, 1.68), (1.85, 1.85), 0.60, (0.0, sy, 5.65), mat_frieze, 0.06, 2, uv_scale=0.45)

    add_soft_box("MainBeam", (1.55, 14.8), (1.65, 15.2), 0.96, (0.0, 0.0, 6.08), mat_frieze, 0.08, 2, uv_scale=0.36)
    add_soft_box("CarvedTrim", (1.92, 15.6), (2.08, 16.0), 0.38, (0.0, 0.0, 6.68), mat_wood, 0.05, 2, uv_scale=0.40)
    add_soft_box("GoldEave", (2.55, 16.4), (1.95, 15.4), 0.48, (0.0, 0.0, 7.08), mat_gold, 0.08, 2)
    add_soft_box("UpperCrown", (1.40, 8.6), (1.22, 8.1), 0.72, (0.0, 0.0, 7.62), mat_frieze, 0.06, 2, uv_scale=0.40)
    add_soft_box("UpperRoof", (2.10, 9.4), (1.55, 8.6), 0.40, (0.0, 0.0, 8.12), mat_gold, 0.06, 2)
    add_cyl("CenterFinial", 0.36, 0.10, 1.25, 12, (0.0, 0.0, 8.90), mat_gold)

    export_glb("demchok_gate.glb")


def build_village_dressing_assets():
    """Reusable lived-in village dressing assets: pillowy Ghibli bush cluster, stone courtyard wall, golden prayer-wheel kiosk."""
    # 1. Cozy Village Bush Cluster
    clear_scene()
    m1 = make_mat("BushSun", (0.34, 0.56, 0.24))
    m2 = make_mat("BushDeep", (0.22, 0.42, 0.20))
    m3 = make_mat("BushGold", (0.64, 0.62, 0.22))
    add_bush_puff("BushMain", (0.0, 0.0, 0.65), (1.15, 1.05, 0.85), 51, m1)
    add_bush_puff("BushSideA", (0.85, 0.40, 0.48), (0.82, 0.76, 0.62), 57, m2)
    add_bush_puff("BushSideB", (-0.75, -0.35, 0.52), (0.78, 0.72, 0.64), 63, m3)
    export_glb("village_bush.glb")

    # 2. Hand-laid River-Stone Courtyard Wall (5.5 m long, Image 1 masonry charm!)
    clear_scene()
    mat_stone = make_mat("YardStone", (0.64, 0.58, 0.48), "ladakhi_stone_masonry.png")
    mat_cap = make_mat("YardCap", (0.76, 0.70, 0.60), "ladakhi_stone_masonry.png")
    add_soft_box("WallBody", (5.6, 0.78), (5.5, 0.62), 1.35, (0.0, 0.0, 0.42), mat_stone, 0.10, 3, uv_scale=0.38)
    add_soft_box("WallCap", (5.75, 0.82), (5.65, 0.76), 0.18, (0.0, 0.0, 1.16), mat_cap, 0.04, 2, uv_scale=0.40)
    export_glb("village_stone_wall.glb")

    # 3. Cozy Covered Golden Tibetan Prayer Wheel Shrine Kiosk!
    clear_scene()
    mat_stone = make_mat("KioskStone", (0.64, 0.58, 0.48), "ladakhi_stone_masonry.png")
    mat_frieze = make_mat("KioskFrieze", (0.54, 0.14, 0.13), "tibetan_frieze.png")
    mat_wood = make_mat("KioskWood", (0.36, 0.23, 0.14), "carved_timber.png")
    mat_gold = make_mat("KioskGold", (0.96, 0.78, 0.18), roughness=0.35, metallic=0.35)
    add_soft_box("KioskBase", (2.6, 2.6), (2.3, 2.3), 0.9, (0.0, 0.0, 0.18), mat_stone, 0.10, 2, uv_scale=0.4)
    for sx in [-0.95, 0.95]:
        for sy in [-0.95, 0.95]:
            add_cyl(f"KPost_{sx}_{sy}", 0.10, 0.09, 2.4, 8, (sx, sy, 1.8), mat_wood)
    add_cyl("GiantPrayerWheel", 0.64, 0.64, 1.65, 16, (0.0, 0.0, 1.72), mat_gold)
    add_cyl("WheelAxle", 0.08, 0.08, 2.4, 8, (0.0, 0.0, 1.72), mat_wood)
    add_soft_box("KioskFrieze", (2.5, 2.5), (2.7, 2.7), 0.44, (0.0, 0.0, 3.10), mat_frieze, 0.05, 2, uv_scale=0.45)
    add_soft_box("KioskRoof", (3.1, 3.1), (2.2, 2.2), 0.48, (0.0, 0.0, 3.55), mat_gold, 0.07, 2)
    add_cyl("KioskFinial", 0.22, 0.06, 0.72, 10, (0.0, 0.0, 4.10), mat_gold)
    export_glb("prayer_wheel_shrine.glb")


if __name__ == "__main__":
    build_ladakhi_house()
    build_hanle_tea_house()
    build_hanle_monastery()
    build_iao_observatory()
    build_mace_telescope()
    build_bro_bunker()
    build_demchok_gate()
    build_village_dressing_assets()
    print("[LANDMARKS] All 10 textured Ghibli landmarks & village dressing GLBs generated successfully!")
