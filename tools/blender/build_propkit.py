"""Dead Sailors environment prop kit - Blender build script (Phase 2A).

Run:  "C:/Program Files/Blender Foundation/Blender 4.3/blender.exe" -b --factory-startup --python tools/blender/build_propkit.py -- [--render DIR]

Writes
  assets/prefabs/propkit.blend   editable source scene
  assets/prefabs/propkit.glb     every piece (one object per asset x material) for the Open Cloud upload
  assets/prefabs/propkit.json    piece metadata (asset, piece, centre, size, colour, Roblox material) for
                                 tools/meshes/gen_mesh_manifest.js -> src/shared/World/MeshManifest.luau

Each asset is modelled in Roblox ASSET space (studs; X right, Y up, forward -Z; origin = ground / waterline centre),
split into one piece per material, so a MeshPart gets one colour and material (prefabs recolour pieces per biome).
Organic things (rocks, trees, coral, crystals, bones), the sculptures (Dagon's monolith, the Colossus, R'lyeh's
pillars, blocks, arch and tentacle, the idol) and the derelict hull shells live here; buildings are parts
(server/World/Prefabs/Architecture.luau). The hull shells use Boat Rivals' parametric Hull (br_hull.py) with the same
lines as src/server/World/Prefabs/Hulls.luau.
"""
import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bmesh  # noqa: E402
import bpy  # noqa: E402
from mathutils import Vector, noise  # noqa: E402

import shipkit as K  # noqa: E402
from shipkit import R, V, clamp, lerp, smooth  # noqa: E402
import br_hull as BH  # noqa: E402
import ds_export  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_DIR = os.path.join(ROOT, "assets", "prefabs")

# Materials: name -> (rgb, Roblox material). Colours are defaults; prefabs recolour per biome.
MATS = {
    "Rock": ((112, 108, 102), "Rock"),
    "Bark": ((92, 72, 54), "Wood"),
    "PalmBark": ((122, 100, 72), "Wood"),
    "Leaves": ((74, 96, 58), "SmoothPlastic"),
    "PalmLeaves": ((86, 118, 62), "SmoothPlastic"),
    "PineLeaves": ((52, 74, 56), "SmoothPlastic"),
    "DeadWood": ((70, 62, 56), "Wood"),
    "Coral": ((206, 110, 96), "Slate"),
    "Crystal": ((176, 120, 255), "Glass"),
    "Bone": ((214, 204, 178), "Limestone"),
    "Socket": ((26, 22, 20), "SmoothPlastic"),
    "Stone": ((76, 84, 78), "Slate"),
    "StoneLight": ((112, 118, 106), "Slate"),
    "Shadow": ((14, 14, 16), "SmoothPlastic"),
    "Glyph": ((120, 255, 200), "Neon"),
    "Iron": ((60, 56, 54), "CorrodedMetal"),
    "Ice": ((196, 226, 240), "Glacier"),
    "Obsidian": ((24, 20, 30), "Glass"),
    # hull shells
    "Topsides": ((40, 40, 44), "Metal"),
    "Boot": ((150, 44, 38), "Metal"),
    "Antifouling": ((110, 46, 36), "Metal"),
    "Bulwark": ((48, 48, 52), "Metal"),
    "BulwarkInner": ((96, 92, 86), "Metal"),
    "Cap": ((70, 60, 50), "Wood"),
    "Planking": ((88, 66, 48), "WoodPlanks"),
    "Wale": ((40, 32, 28), "Wood"),
    "DeckScratch": ((100, 100, 100), "SmoothPlastic"),
    "GunGrey": ((92, 96, 98), "Metal"),
}


def setup_materials():
    for name, (rgb, roblox) in MATS.items():
        K.define_material(name, rgb, roughness=0.8, roblox=roblox)


# Helpers --------------------------------------------------------------------------------------------------------------

def rnd(seed):
    return random.Random(seed)


def ico(name, center, radius, mat, subdiv=2, amp=0.25, freq=0.35, scale=(1, 1, 1), seed=0, floor=None, flat_shade=False):
    """A displaced icosphere (rocks, canopies, bushes, icebergs). Roblox-space centre and scale."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=radius)
    off = Vector((seed * 13.1, seed * 7.7, seed * 3.3))
    for v in bm.verts:
        n = v.co.normalized()
        d = noise.noise(v.co * freq + off) * amp * radius + noise.noise(v.co * freq * 2.7 + off) * amp * 0.4 * radius
        v.co = v.co + n * d
        v.co.x *= scale[0]
        v.co.y *= scale[2]
        v.co.z *= scale[1]
    c = V(*center)
    for v in bm.verts:
        v.co += c
        if floor is not None and v.co.z < floor:
            v.co.z = floor
    obj = K.mesh_object(name, bm, mat, 25 if flat_shade else 60)
    return obj


def ring_points(center, tangent, radius, sides, phase=0.0, squash=1.0):
    """A ring of Roblox-space points around `center` perpendicular to `tangent`."""
    t = Vector(tangent).normalized()
    up = Vector((0, 1, 0)) if abs(t.y) < 0.95 else Vector((1, 0, 0))
    a = t.cross(up).normalized()
    b = a.cross(t).normalized()
    pts = []
    for i in range(sides):
        ang = phase + 2 * math.pi * i / sides
        p = Vector(center) + a * math.cos(ang) * radius + b * math.sin(ang) * radius * squash
        pts.append((p.x, p.y, p.z))
    return pts


def tube(name, path, radii, mat, sides=8, cap=True, squash=1.0, jitter=0.0, seed=0):
    """A tapering tube along a Roblox-space path (trunks, branches, ribs, tentacles)."""
    r = rnd(seed)
    rings = []
    for i, p in enumerate(path):
        if i == 0:
            t = Vector(path[1]) - Vector(p)
        elif i == len(path) - 1:
            t = Vector(p) - Vector(path[i - 1])
        else:
            t = Vector(path[i + 1]) - Vector(path[i - 1])
        rad = radii[i] if isinstance(radii, (list, tuple)) else radii
        ring = ring_points(p, t, rad, sides, squash=squash)
        if jitter:
            ring = [(x + r.uniform(-jitter, jitter) * rad, y + r.uniform(-jitter, jitter) * rad, z + r.uniform(-jitter, jitter) * rad) for x, y, z in ring]
        rings.append(ring)
    obj = K.loft_rings(name, rings, lambda k: mat, cap_bottom=cap, cap_top=cap)
    return obj


def curve(p0, p1, p2, n):
    """Quadratic bezier points."""
    out = []
    for i in range(n + 1):
        t = i / n
        a = Vector(p0).lerp(Vector(p1), t)
        b = Vector(p1).lerp(Vector(p2), t)
        q = a.lerp(b, t)
        out.append((q.x, q.y, q.z))
    return out


def prism(name, center, radius, height, mat, sides=6, tip=0.3, tilt=(0, 0, 0), seed=0):
    """A pointed crystal / shard prism standing on center, tilted (degrees about X, Z)."""
    bm = bmesh.new()
    rings = []
    for y, r in ((0, radius), (height * (1 - tip), radius * 0.92)):
        rings.append([Vector((math.cos(2 * math.pi * i / sides) * r, math.sin(2 * math.pi * i / sides) * r, y)) for i in range(sides)])
    vs = [[bm.verts.new(p) for p in ring] for ring in rings]
    for i in range(sides):
        j = (i + 1) % sides
        bm.faces.new((vs[0][i], vs[0][j], vs[1][j], vs[1][i]))
    apex = bm.verts.new(Vector((0, 0, height)))
    for i in range(sides):
        bm.faces.new((vs[1][i], vs[1][(i + 1) % sides], apex))
    bm.faces.new(list(reversed(vs[0])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj = K.mesh_object(name, bm, mat, 20)
    obj.rotation_euler = (math.radians(tilt[0]), math.radians(tilt[2]), math.radians(tilt[1]))
    obj.location = V(*center)
    K.bake_transform(obj)
    return obj


def bake_scaled(obj, scale):
    for v in obj.data.vertices:
        v.co = Vector((v.co.x * scale[0], v.co.y * scale[2], v.co.z * scale[1]))


ASSETS = {}  # asset -> list of piece objects (one per material after finalize)


def finalize_asset(asset, objs):
    """Splits the asset's objects by material and joins them per material into '<asset>__<Material>' pieces."""
    objs = [o for o in objs if o and o.type == "MESH"]
    split = []
    for o in objs:
        if len(o.data.materials) > 1:
            bpy.ops.object.select_all(action="DESELECT")
            before = set(bpy.context.scene.objects)
            o.select_set(True)
            bpy.context.view_layer.objects.active = o
            bpy.ops.object.mode_set(mode="EDIT")
            bpy.ops.mesh.select_all(action="SELECT")
            bpy.ops.mesh.separate(type="MATERIAL")
            bpy.ops.object.mode_set(mode="OBJECT")
            split.extend([x for x in bpy.context.scene.objects if x not in before])
    objs = objs + split
    groups = {}
    for o in objs:
        if len(o.data.polygons) == 0:
            bpy.data.objects.remove(o)
            continue
        groups.setdefault(o.data.materials[0].name, []).append(o)
    pieces = []
    for mat, gobjs in groups.items():
        p = K.join(gobjs, f"{asset}__{mat}")
        ds_export.apply_box_uvs(p)
        pieces.append(p)
    ASSETS[asset] = pieces
    # park finished pieces in their own collection so later assets don't pick them up
    coll = bpy.data.collections.get("Done") or bpy.data.collections.new("Done")
    if coll.name not in bpy.context.scene.collection.children:
        bpy.context.scene.collection.children.link(coll)
    for p in pieces:
        for c in list(p.users_collection):
            c.objects.unlink(p)
        coll.objects.link(p)
    return pieces


# Nature ---------------------------------------------------------------------------------------------------------------

def build_rocks():
    for i, name in enumerate(("rock_a", "rock_b", "rock_c")):
        sc = [(1.0, 0.62, 0.9), (1.2, 0.5, 0.8), (0.85, 0.85, 0.8)][i]
        o = ico(name + "_r", (0, 1.5, 0), 5, "Rock", subdiv=3, amp=0.32, freq=0.28 + i * 0.05, scale=sc, seed=11 + i * 5, floor=-0.6)
        finalize_asset(name, [o])


def build_palm():
    r = rnd(3)
    path = [(0, 0, 0)]
    for i in range(1, 9):
        t = i / 8
        path.append((math.sin(t * 1.4) * 2.6, t * 18, t * t * 1.2))
    radii = [0.95 - 0.45 * i / 8 for i in range(9)]
    trunk = tube("palm_trunk", path, radii, "PalmBark", sides=8, jitter=0.03, seed=1)
    top = Vector(path[-1])
    fronds = []
    for k in range(9):
        ang = k / 9 * 2 * math.pi + r.uniform(-0.2, 0.2)
        d = Vector((math.cos(ang), 0, math.sin(ang)))
        length = r.uniform(8, 10)
        # a drooping leaf: a strip of quads with a fold along the rib
        rows = []
        for s in range(7):
            t = s / 6
            centre = top + d * length * t + Vector((0, 1.2 * math.sin(t * math.pi * 0.7) - 4.2 * t * t, 0))
            side = d.cross(Vector((0, 1, 0))).normalized()
            w = 1.5 * math.sin(math.pi * min(1, t * 1.15)) + 0.12
            rows.append([V(*(centre - side * w + Vector((0, -0.25 * w, 0)))), V(*centre), V(*(centre + side * w + Vector((0, -0.25 * w, 0))))])
        bm = bmesh.new()
        K.grid_surface(bm, rows)
        # second skin facing the other way (double-sided leaves)
        K.grid_surface(bm, rows, flip=True)
        fronds.append(K.mesh_object(f"palm_frond{k}", bm, "PalmLeaves", 50))
    finalize_asset("palm", [trunk] + fronds)


def build_tree_broad():
    path = [(0, 0, 0), (0.4, 5, 0.2), (0.9, 9, -0.3), (0.6, 12, 0.2)]
    trunk = tube("tree_trunk", path, [1.3, 1.0, 0.8, 0.6], "Bark", sides=9, jitter=0.05, seed=2)
    branches = []
    r = rnd(5)
    for k in range(4):
        ang = k * 1.7
        p0 = Vector((0.6, 9 + k * 0.6, 0))
        p1 = p0 + Vector((math.cos(ang) * 4, 3, math.sin(ang) * 4))
        branches.append(tube(f"tree_branch{k}", [tuple(p0), tuple((p0 + p1) / 2 + Vector((0, 0.8, 0))), tuple(p1)], [0.45, 0.32, 0.2], "Bark", sides=6))
    canopy = []
    for k in range(6):
        ang = k * 1.05
        c = (math.cos(ang) * r.uniform(2.5, 4.5), 15 + r.uniform(-1.5, 2.5), math.sin(ang) * r.uniform(2.5, 4.5))
        canopy.append(ico(f"tree_leaf{k}", c, r.uniform(3.8, 5.2), "Leaves", subdiv=2, amp=0.3, freq=0.5, seed=20 + k))
    canopy.append(ico("tree_leaf_top", (0.5, 18.5, 0), 4.5, "Leaves", subdiv=2, amp=0.3, freq=0.5, seed=31))
    finalize_asset("tree_broad", [trunk] + branches + canopy)


def build_tree_pine():
    trunk = tube("pine_trunk", [(0, 0, 0), (0, 10, 0), (0, 21, 0)], [0.8, 0.6, 0.15], "Bark", sides=8)
    cones = []
    for k in range(5):
        y = 5 + k * 3.4
        rad = 6.2 - k * 1.1
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=10, radius1=rad, radius2=0.2, depth=5.5)
        for v in bm.verts:
            ang = math.atan2(v.co.y, v.co.x)
            if v.co.z < 0:
                v.co.x += math.cos(ang) * 0.5 * math.sin(ang * 5 + k)
                v.co.y += math.sin(ang) * 0.5 * math.sin(ang * 5 + k)
                v.co.z -= 0.6 * abs(math.sin(ang * 5 + k))
        o = K.mesh_object(f"pine_cone{k}", bm, "PineLeaves", 40)
        o.location = V(0, y, 0)
        K.bake_transform(o)
        cones.append(o)
    finalize_asset("tree_pine", [trunk] + cones)


def build_tree_dead():
    r = rnd(9)
    parts = [tube("dead_trunk", [(0, 0, 0), (0.6, 6, 0.3), (-0.4, 11, 0.6), (0.3, 16, 0)], [1.1, 0.8, 0.55, 0.15], "DeadWood", sides=8, jitter=0.08, seed=4)]
    for k in range(6):
        y = r.uniform(6, 14)
        ang = r.uniform(0, 6.28)
        p0 = Vector((0, y, 0))
        p1 = p0 + Vector((math.cos(ang) * 3.5, r.uniform(1, 3), math.sin(ang) * 3.5))
        p2 = p1 + Vector((math.cos(ang + 0.6) * 2.5, r.uniform(0.5, 2.5), math.sin(ang + 0.6) * 2.5))
        parts.append(tube(f"dead_branch{k}", [tuple(p0), tuple(p1), tuple(p2)], [0.38, 0.22, 0.06], "DeadWood", sides=6))
        if k % 2 == 0:
            p3 = p1 + Vector((math.cos(ang - 0.9) * 1.8, 1.5, math.sin(ang - 0.9) * 1.8))
            parts.append(tube(f"dead_twig{k}", [tuple(p1), tuple(p3)], [0.18, 0.05], "DeadWood", sides=5))
    finalize_asset("tree_dead", parts)


def build_bush():
    r = rnd(12)
    blobs = [ico(f"bush{k}", (r.uniform(-1, 1), 1.6 + r.uniform(0, 0.6), r.uniform(-1, 1)), r.uniform(1.4, 2.0), "Leaves", subdiv=2, amp=0.3, freq=0.8, seed=40 + k, floor=0) for k in range(4)]
    finalize_asset("bush", blobs)


def build_coral():
    r = rnd(14)
    branches = []
    def grow(p, d, length, rad, depth, k):
        p1 = Vector(p) + Vector(d) * length
        branches.append(tube(f"coral_b{k}_{depth}_{len(branches)}", [tuple(p), tuple(Vector(p).lerp(p1, 0.5) + Vector((r.uniform(-0.3, 0.3), 0, r.uniform(-0.3, 0.3)))), tuple(p1)], [rad, rad * 0.85, rad * 0.6], "Coral", sides=6))
        if depth < 2:
            for s in (-1, 1):
                nd = (Vector(d) + Vector((s * r.uniform(0.3, 0.7), 0.2, r.uniform(-0.5, 0.5)))).normalized()
                grow(p1, nd, length * 0.7, rad * 0.65, depth + 1, k)
    for k in range(3):
        ang = k * 2.1
        grow((math.cos(ang) * 0.6, 0, math.sin(ang) * 0.6), (math.cos(ang) * 0.4, 1, math.sin(ang) * 0.4), 2.2, 0.35, 0, k)
    finalize_asset("coral_branch", branches)
    # fan: a wavy disc on edge
    bm = bmesh.new()
    rows = []
    for i in range(8):
        a = math.pi * (0.1 + 0.8 * i / 7)
        rows.append([V(math.cos(a) * rr, math.sin(a) * rr, 0.25 * math.sin(rr * 2 + i)) for rr in (0.3, 1.5, 3.0, 4.2)])
    K.grid_surface(bm, rows)
    K.grid_surface(bm, rows, flip=True)
    fan = K.mesh_object("coral_fan_f", bm, "Coral", 50)
    stalk = tube("coral_fan_s", [(0, 0, 0), (0, 0.6, 0)], [0.4, 0.3], "Coral", sides=6)
    finalize_asset("coral_fan", [fan, stalk])
    # brain: squashed ball with grooves
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=2.4)
    for v in bm.verts:
        n = v.co.normalized()
        g = math.sin(v.co.x * 3.2 + math.sin(v.co.y * 2.5) * 2) * 0.12
        v.co = v.co + n * g
        v.co.z = max(v.co.z * 0.6, -0.3) + 1.2
    finalize_asset("coral_brain", [K.mesh_object("coral_brain_b", bm, "Coral", 60)])


def build_crystals():
    r = rnd(21)
    cl = []
    for k in range(9):
        ang = r.uniform(0, 6.28)
        d = r.uniform(0, 2.5)
        h = r.uniform(2.5, 7) * (1.4 if k == 0 else 1)
        cl.append(prism(f"crys{k}", (math.cos(ang) * d, -0.5, math.sin(ang) * d), h * 0.16, h, "Crystal", sides=6, tip=0.25, tilt=(r.uniform(-30, 30), 0, r.uniform(-30, 30))))
    finalize_asset("crystal_cluster", cl)
    sp = [prism("spire0", (0, -1, 0), 1.6, 12, "Crystal", sides=6, tip=0.2, tilt=(4, 0, -6))]
    for k in range(4):
        ang = k * 1.6
        sp.append(prism(f"spire{k + 1}", (math.cos(ang) * 1.8, -0.8, math.sin(ang) * 1.8), 0.6, r.uniform(3, 6), "Crystal", sides=6, tip=0.3, tilt=(math.cos(ang) * 28, 0, math.sin(ang) * 28)))
    finalize_asset("crystal_spire", sp)


def build_iceberg_obsidian():
    a = ico("berg_a", (0, 4, 0), 18, "Ice", subdiv=3, amp=0.28, freq=0.08, scale=(1.4, 0.9, 1.0), seed=51, flat_shade=True)
    for v in a.data.vertices:
        if v.co.z > 14:
            v.co.z = 14 + (v.co.z - 14) * 0.15  # flat-ish top
    finalize_asset("iceberg_a", [a])
    b = ico("berg_b", (0, 6, 0), 12, "Ice", subdiv=3, amp=0.4, freq=0.12, scale=(0.9, 1.6, 0.8), seed=57, flat_shade=True)
    finalize_asset("iceberg_b", [b])
    r = rnd(33)
    shards = [prism(f"obs{k}", (r.uniform(-2, 2), -0.5, r.uniform(-2, 2)), r.uniform(0.8, 1.6), r.uniform(5, 11), "Obsidian", sides=5, tip=0.35, tilt=(r.uniform(-25, 25), 0, r.uniform(-25, 25))) for k in range(6)]
    finalize_asset("obsidian_shard", shards)


# Bones and horror -------------------------------------------------------------------------------------------------------

def build_bones():
    # a giant rib (asset scale: 30 studs, arcing out along +X and up)
    path = []
    for i in range(10):
        t = i / 9
        a = t * math.radians(105)
        path.append((math.sin(a) * 13, math.sin(t * math.pi * 0.92) * 24, 0))
    radii = [1.6 - 1.2 * (i / 9) ** 1.3 for i in range(10)]
    finalize_asset("bone_rib", [tube("rib", path, radii, "Bone", sides=8, squash=0.7)])
    # vertebra: centrum, neural spine, transverse processes
    v = [K.cylinder("vert_c", (0, 0, 0), "z", 2.6, 4, "Bone", sides=14)]
    v.append(tube("vert_spine", [(0, 1.5, 0), (0, 5, 0.6), (0, 8, 1.4)], [1.0, 0.7, 0.3], "Bone", sides=6, squash=0.5))
    for s in (-1, 1):
        v.append(tube(f"vert_tp{s}", [(0, 0.8, 0), (s * 3.5, 1.6, 0), (s * 5.5, 1.2, 0)], [0.8, 0.6, 0.3], "Bone", sides=6))
    finalize_asset("bone_vertebra", v)
    # leviathan skull, ~60 long: cranium, long snout, jaw, sockets, teeth
    rings = []
    stations = [(-30, 9, 7), (-22, 12, 9.5), (-12, 14, 12), (0, 15, 15), (8, 13, 16), (16, 10, 13), (22, 7, 9), (26, 4, 5)]
    for z, half_h, half_w in stations:
        ring = []
        for i in range(14):
            a = 2 * math.pi * i / 14
            ring.append((math.cos(a) * half_w, 9 + math.sin(a) * half_h * (0.7 if math.sin(a) < 0 else 1), -z))
        rings.append(ring)
    cranium = K.loft_rings("skull_body", rings, lambda k: "Bone", cap_bottom=True, cap_top=True)
    jaw_path = [(0, 1.5, -26), (0, 1.2, -10), (0, 2.5, 8)]
    jaw = []
    for s in (-1, 1):
        jaw.append(tube(f"skull_jaw{s}", [(s * 6, p[1], p[2]) for p in jaw_path], [1.6, 2.4, 3.0], "Bone", sides=8, squash=0.6))
    sockets = [K.sphere(f"skull_socket{s}", (s * 10, 13, -2), 4.2, "Socket", scale=(0.6, 1, 1.1), segs=(12, 8)) for s in (-1, 1)]
    teeth = []
    for k in range(10):
        z = -24 + k * 3.2
        for s in (-1, 1):
            o = prism(f"tooth{k}{s}", (s * 6.5, 2.5, z), 0.5, 3.2, "Bone", sides=5, tip=0.6, tilt=(180, 0, 0))
            teeth.append(o)
    finalize_asset("leviathan_skull", [cranium] + jaw + sockets + teeth)
    # human skull and a bone pile
    sk = [K.sphere("hs_cr", (0, 0.65, 0.05), 0.55, "Bone", scale=(0.85, 0.9, 1.0), segs=(12, 8)), K.box("hs_jaw", (0, 0.25, -0.3), (0.6, 0.3, 0.45), "Bone", 0.08)]
    sk += [K.sphere(f"hs_eye{s}", (s * 0.2, 0.6, -0.42), 0.13, "Socket", segs=(6, 4)) for s in (-1, 1)]
    finalize_asset("skull", sk)
    r = rnd(44)
    pile = [tube(f"pile{k}", [(r.uniform(-1.5, 1.5), 0.2, r.uniform(-1.5, 1.5)), (r.uniform(-1.5, 1.5), 0.3, r.uniform(-1.5, 1.5))], [0.16, 0.13], "Bone", sides=5) for k in range(8)]
    pile.append(K.sphere("pile_skull", (0.3, 0.45, 0.2), 0.45, "Bone", scale=(0.85, 0.9, 1.0), segs=(10, 6)))
    finalize_asset("bone_pile", pile)


def build_idol_anchor():
    # idol: a squat winged thing with a tentacled face on a plinth (3 studs)
    parts = [K.box("idol_plinth", (0, 0.3, 0), (1.6, 0.6, 1.4), "Stone", 0.05)]
    parts.append(K.sphere("idol_body", (0, 1.25, 0), 0.75, "Stone", scale=(1.0, 1.1, 0.85), segs=(12, 8)))
    parts.append(K.sphere("idol_head", (0, 2.3, -0.1), 0.55, "Stone", scale=(1.0, 1.0, 0.9), segs=(12, 8)))
    for k in range(5):
        x = (k - 2) * 0.16
        parts.append(tube(f"idol_t{k}", [(x, 2.05, -0.5), (x * 1.3, 1.6, -0.7), (x * 1.6, 1.2, -0.6)], [0.09, 0.07, 0.03], "Stone", sides=5))
    for s in (-1, 1):
        parts.append(tube(f"idol_wing{s}", [(s * 0.6, 1.6, 0.3), (s * 1.2, 2.4, 0.5), (s * 1.0, 2.9, 0.6)], [0.25, 0.15, 0.04], "Stone", sides=5, squash=0.3))
        parts.append(K.sphere(f"idol_eye{s}", (s * 0.2, 2.42, -0.55), 0.08, "Glyph", segs=(6, 4)))
    finalize_asset("idol", parts)
    # anchor (6 studs)
    a = [K.cylinder("anc_shank", (0, 3, 0), "y", 0.32, 5.2, "Iron", sides=10)]
    a.append(K.cylinder("anc_stock", (0, 5.3, 0), "z", 0.22, 4.2, "Iron", sides=8))
    arm = []
    for i in range(9):
        t = i / 8
        ang = math.radians(-70 + 140 * t)
        arm.append((math.sin(ang) * 2.4, 2.2 - math.cos(ang) * 2.0, 0))
    a.append(tube("anc_arms", arm, 0.3, "Iron", sides=8))
    for s in (-1, 1):
        p = arm[0] if s < 0 else arm[-1]
        a.append(prism(f"anc_fluke{s}", (p[0], p[1] - 0.2, p[2]), 0.55, 1.6, "Iron", sides=4, tip=0.5, tilt=(0, 0, s * -40)))
    a.append(tube("anc_ring", [(0, 5.9, 0)] + [(math.sin(t) * 0.55, 6.45 - math.cos(t) * 0.55 + 0.55 - 0.55, 0) for t in [i / 8 * 2 * math.pi for i in range(1, 9)]], 0.12, "Iron", sides=6, cap=False))
    finalize_asset("anchor", a)


# Sculptures ---------------------------------------------------------------------------------------------------------------

def build_monolith():
    """Dagon's monolith (60 studs): a weathered, slightly leaning slab, carved on both faces with hunched fish-men and
    waves in low relief, glyph bands at the top."""
    r = rnd(61)
    rings = []
    for y, sc in ((0, 1.08), (3, 1.0), (30, 0.98), (52, 0.9), (60, 0.82)):
        w, d = 7.5 * sc, 2.6 * sc
        ring = [(-w, y, -d), (w, y, -d), (w, y, d), (-w, y, d)]
        rings.append([(x + r.uniform(-0.15, 0.15), yy, z + r.uniform(-0.1, 0.1)) for x, yy, z in ring])
    body = K.loft_rings("mono_body", rings, lambda k: "Stone", cap_bottom=True, cap_top=True)
    K.set_smooth(body, 20)
    relief = []
    for face in (-1, 1):
        zf = face * 2.62
        for row in range(4):
            y0 = 8 + row * 11
            for i in range(3):
                x = -4.5 + i * 4.5 + (row % 2) * 1.2
                # a hunched figure: head, back, arm reaching, a fishy tail
                relief.append(K.sphere(f"mono_h{face}{row}{i}", (x, y0 + 6.2, zf), 0.9, "StoneLight", scale=(1.0, 0.9, 0.35), segs=(8, 5)))
                relief.append(tube(f"mono_b{face}{row}{i}", [(x - 0.2, y0 + 5.4, zf), (x + 0.6, y0 + 3.2, zf), (x + 0.1, y0 + 1.2, zf)], [0.8, 1.0, 0.6], "StoneLight", sides=6, squash=0.35))
                relief.append(tube(f"mono_a{face}{row}{i}", [(x + 0.4, y0 + 4.6, zf), (x - 1.4, y0 + 3.8, zf), (x - 2.0, y0 + 2.6, zf)], [0.35, 0.3, 0.2], "StoneLight", sides=5, squash=0.4))
                relief.append(tube(f"mono_t{face}{row}{i}", [(x + 0.1, y0 + 1.2, zf), (x + 1.4, y0 + 0.4, zf), (x + 2.2, y0 + 1.0, zf)], [0.5, 0.3, 0.1], "StoneLight", sides=5, squash=0.4))
            # wave band under each row
            wave = [(-7 + t * 0.5, y0 - 0.4 + math.sin(t * 0.9) * 0.4, zf) for t in range(29)]
            relief.append(tube(f"mono_w{face}{row}", wave, 0.22, "StoneLight", sides=5, squash=0.4))
        for g in range(3):
            y = 52 + g * 2
            relief.append(K.box(f"mono_g{face}{g}", (r.uniform(-1, 1), y, zf), (r.uniform(6, 10), 0.35, 0.25), "Glyph", 0.02))
    finalize_asset("monolith_dagon", [body] + relief)


def build_colossus():
    """The Colossus (~140 studs): a hooded robed figure buried to the knees, right arm raised to the sky, a tentacled
    shadow where the face should be. Origin at the ground plane where the robe disappears into the hill."""
    r = rnd(71)
    rings = []
    profile = [(-6, 23), (10, 22), (30, 20), (55, 18), (78, 16.5), (92, 17.5), (98, 15), (104, 9)]
    for y, rad in profile:
        ring = []
        for i in range(20):
            a = 2 * math.pi * i / 20
            fold = 1 + 0.06 * math.sin(a * 7 + y * 0.05) + r.uniform(-0.02, 0.02)
            ring.append((math.cos(a) * rad * fold, y, math.sin(a) * rad * 0.72 * fold + y * 0.04))
        rings.append(ring)
    robe = K.loft_rings("col_robe", rings, lambda k: "Stone", cap_bottom=True, cap_top=False)
    hood_rings = []
    for y, rad in ((102, 10), (110, 11.5), (118, 10.5), (124, 7), (128, 2.5)):
        ring = []
        for i in range(16):
            a = 2 * math.pi * i / 16
            ring.append((math.cos(a) * rad, y, math.sin(a) * rad + 2.5 + (y - 102) * 0.18))
        hood_rings.append(ring)
    hood = K.loft_rings("col_hood", hood_rings, lambda k: "Stone", cap_bottom=True, cap_top=True)
    face = K.sphere("col_face", (0, 112, -6.5), 6.5, "Shadow", scale=(1.0, 1.15, 0.5), segs=(16, 10))
    beard = []
    for k in range(7):
        x = (k - 3) * 1.5
        beard.append(tube(f"col_tent{k}", [(x, 108, -8.5), (x * 1.2, 101, -10 - abs(x) * 0.3), (x * 1.5 + r.uniform(-1, 1), 94, -9), (x * 1.7, 88, -10.5 + r.uniform(-1, 1))], [1.1, 0.9, 0.6, 0.15], "Stone", sides=7))
    # right arm raised: sleeve and forearm, open hand reaching up
    arm = tube("col_arm_r", [(17, 92, 0), (23, 104, -3), (25, 120, -6), (24, 138, -8)], [6.5, 5.5, 3.6, 2.8], "Stone", sides=10)
    hand = [K.box("col_palm", (24, 141, -8.5), (5, 6.5, 2.6), "Stone", 0.5)]
    for k in range(4):
        hand.append(tube(f"col_finger{k}", [(22.2 + k * 1.2, 144, -8.5), (22.0 + k * 1.3, 147.5, -9.2), (21.8 + k * 1.4, 150, -10.5)], [0.65, 0.55, 0.4], "Stone", sides=6))
    hand.append(tube("col_thumb", [(26.5, 140, -8.5), (28.5, 142.5, -9.5), (29.0, 145, -10.6)], [0.75, 0.6, 0.4], "Stone", sides=6))
    # left arm hanging, hand on a staff planted in the hill
    larm = tube("col_arm_l", [(-17, 92, 0), (-21, 78, -3), (-20, 64, -7)], [6.2, 5, 3.4], "Stone", sides=10)
    staff = K.cylinder("col_staff", (-20, 60, -9), "y", 1.6, 120, "Stone", sides=10)
    finalize_asset("colossus", [robe, hood, face, arm, larm, staff] + beard + hand)
    # the broken hand on the beach (~20 studs)
    bh = [K.box("bh_palm", (0, 3, 0), (10, 4.5, 11), "Stone", 0.8)]
    for k in range(4):
        x = -3.9 + k * 2.6
        bh.append(tube(f"bh_f{k}", [(x, 3.4, -5.5), (x, 5.5, -10), (x, 4.5, -14), (x, 2.4, -15.5)], [1.15, 1.05, 0.9, 0.7], "Stone", sides=7))
    bh.append(tube("bh_thumb", [(5.5, 3.2, -2), (8, 4.5, -5.5), (8.6, 3.6, -8.5)], [1.3, 1.1, 0.8], "Stone", sides=7))
    bh.append(K.cylinder("bh_wrist", (0, 3.2, 7.5), "z", 4.2, 5, "Stone", sides=12))
    finalize_asset("colossus_hand", bh)


def build_rlyeh():
    """R'lyeh pieces: a twisted pillar (100), a skewed titan block (40), a broken arch, a tentacle (40)."""
    r = rnd(81)
    rings = []
    for i in range(12):
        t = i / 11
        y = -20 + t * 120
        twist = t * math.radians(75)
        w = 7.5 * (1 - 0.25 * t) * (1 + 0.12 * math.sin(t * 7))
        bulge = 1.6 * math.sin(t * math.pi * 3)
        ring = []
        for (cx, cz) in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            x = cx * w
            z = cz * w * 0.8
            xr = x * math.cos(twist) - z * math.sin(twist) + bulge
            zr = x * math.sin(twist) + z * math.cos(twist)
            ring.append((xr, y, zr))
        rings.append(ring)
    pillar = K.loft_rings("ry_pillar", rings, lambda k: "Stone", cap_bottom=True, cap_top=True)
    K.set_smooth(pillar, 20)
    bands = []
    for k in (3, 7):
        ring = rings[k]
        y = ring[0][1]
        bands.append(K.box(f"ry_band{k}", (sum(p[0] for p in ring) / 4, y, sum(p[2] for p in ring) / 4), (13, 1.6, 11), "Glyph", 0.1))
    cap = K.box("ry_cap", (rings[-1][0][0] * 0.2, 101, 0), (14, 4, 12), "Stone", 0.4)
    finalize_asset("rlyeh_pillar", [pillar, cap] + bands)
    # skewed block: a cube whose top is sheared and rotated against its base
    bm = bmesh.new()
    base = [Vector((-20, -20, 0)), Vector((20, -20, 0)), Vector((20, 20, 0)), Vector((-20, 20, 0))]
    top = [Vector((-15, -22, 40)), Vector((22, -14, 38)), Vector((17, 21, 41)), Vector((-21, 16, 37))]
    vb = [bm.verts.new(v) for v in base]
    vt = [bm.verts.new(v) for v in top]
    bm.faces.new(list(reversed(vb)))
    bm.faces.new(vt)
    for i in range(4):
        j = (i + 1) % 4
        bm.faces.new((vb[i], vb[j], vt[j], vt[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    blk = K.mesh_object("ry_block", bm, "Stone", 10)
    glyphs = [K.box(f"ry_bg{k}", (r.uniform(-8, 8), 10 + k * 6, -20.3), (r.uniform(8, 18), 0.6, 0.4), "Glyph", 0.05) for k in range(4)]
    finalize_asset("rlyeh_block", [blk] + glyphs)
    # the arch: two leaning legs and a span that twists between them
    legs = [
        tube("ry_arch_l", [(-26, -10, 0), (-27, 30, 2), (-22, 62, 4)], [7, 6.2, 5.4], "Stone", sides=4),
        tube("ry_arch_r", [(28, -10, 2), (30, 24, -2), (26, 52, -6)], [7, 6, 5], "Stone", sides=4),
    ]
    span = tube("ry_arch_s", [(-22, 62, 4), (-6, 72, 0), (12, 66, -4), (26, 52, -6)], [5.4, 4.8, 4.8, 5], "Stone", sides=4)
    finalize_asset("rlyeh_arch", legs + [span])
    # tentacle sculpture: a coiling taper with suckers
    path = []
    for i in range(16):
        t = i / 15
        path.append((math.sin(t * 5) * (6 - 4 * t), t * 34, math.cos(t * 5) * (6 - 4 * t) + t * 4))
    radii = [3.2 * (1 - t / 15) ** 0.9 + 0.2 for t in range(16)]
    ten = tube("ry_tent", path, radii, "Stone", sides=10)
    suckers = []
    for i in range(1, 14, 2):
        p = Vector(path[i])
        suckers.append(K.sphere(f"ry_suck{i}", (p.x + radii[i] * 0.85, p.y, p.z), radii[i] * 0.32, "StoneLight", scale=(0.5, 1, 1), segs=(8, 5)))
    finalize_asset("tentacle", [ten] + suckers)


# Hull shells -------------------------------------------------------------------------------------------------------------

# Keep identical to src/server/World/Prefabs/Hulls.luau (Hulls.Specs).
HULLS = {
    "cargo": dict(zs=55, length=110, half=12, sheer_aft=9, sheer_bow=11.5, draft=5, bw=1.4, bow_start=0.62, stern_fill=0.82, entry=1.6, sheer_pow=2),
    "gunboat": dict(zs=30, length=60, half=8.5, sheer_aft=5.2, sheer_bow=7, draft=3.5, bw=1.1, bow_start=0.55, stern_fill=0.86, entry=1.8, sheer_pow=2),
    "sail": dict(zs=42, length=84, half=10.5, sheer_aft=11, sheer_bow=9.5, sheer_waist=6.5, draft=5, bw=2.4, bow_start=0.58, stern_fill=0.78, entry=1.5, sheer_pow=2),
}


def hull_shell(asset, spec, mats, paint, sail=False):
    if sail:
        def half(u):
            if u < 0.12:
                return spec["half"] * lerp(spec["stern_fill"], 1.0, smooth(u / 0.12))
            if u < spec["bow_start"]:
                return spec["half"]
            s = (u - spec["bow_start"]) / (1 - spec["bow_start"])
            return spec["half"] * max(1 - s ** spec["entry"], 0.0) ** 0.85

        def sheer(u):
            w = spec["sheer_waist"]
            return w + (spec["sheer_aft"] - w) * (1 - u) ** 3 + (spec["sheer_bow"] - w) * u ** 3

        def keel(u):
            if u < 0.1:
                return lerp(-spec["draft"] * 0.5, -spec["draft"], smooth(u / 0.1))
            s = clamp((u - 0.88) / 0.12)
            return -spec["draft"] + (sheer(1.0) - 0.1 + spec["draft"]) * s ** 1.6

        H = BH.Hull(spec["zs"], spec["length"], half, sheer, keel, chine=(0.8, 0.3), dead=(8, 40), flare=(1.1, 2.0), bow0=0.5,
                    round_bilge=True, crown=0.0, kscale=2.0, bw=lambda u: spec["bw"], bw_th=0.45, mats=mats, deck_t=(0.0,))
    else:
        H = BH.ship_hull(spec["zs"], spec["length"], spec["half"], spec["sheer_aft"], spec["sheer_bow"], spec["draft"],
                         bow_start=spec["bow_start"], stern_fill=spec["stern_fill"], entry=spec["entry"], sheer_pow=spec["sheer_pow"],
                         stem=0.1, stem_pow=3.0, bw=lambda u: spec["bw"], bw_th=0.4, crown=0.0, mats=mats, deck_t=(0.0,))
    hull = H.build(asset + "_hull", n=34, paint=paint, transom=mats["side"])
    BH.open_top(hull, mats["deck"])
    return hull


def build_hulls():
    cargo = hull_shell("hull_cargo", HULLS["cargo"], {"side": "Topsides", "deck": "DeckScratch", "bw": "Bulwark", "cap": "Cap", "inner": "BulwarkInner"},
                       (("Topsides",), [(0.0, "Antifouling"), (1.0, "Boot"), (99, "Topsides")]))
    finalize_asset("hull_cargo", [cargo])
    gb = hull_shell("hull_gunboat", HULLS["gunboat"], {"side": "GunGrey", "deck": "DeckScratch", "bw": "GunGrey", "cap": "Cap", "inner": "BulwarkInner"},
                    (("GunGrey",), [(0.0, "Antifouling"), (0.7, "Boot"), (99, "GunGrey")]))
    finalize_asset("hull_gunboat", [gb])
    sail = hull_shell("hull_sail", HULLS["sail"], {"side": "Planking", "deck": "DeckScratch", "bw": "Planking", "cap": "Wale", "inner": "Planking"},
                      (("Planking",), [(0.0, "Antifouling"), (99, "Planking")]), sail=True)
    # wales: two dark strakes along the hull
    finalize_asset("hull_sail", [sail])


# Export ----------------------------------------------------------------------------------------------------------------

def export_all():
    os.makedirs(OUT_DIR, exist_ok=True)
    meta = {"version": 1, "assets": {}}
    pieces = {}
    for asset, objs in ASSETS.items():
        lst = []
        for o in objs:
            me = o.data
            me.calc_loop_triangles()
            pts = [R(v.co) for v in me.vertices]
            used = {me.loops[li].vertex_index for lt in me.loop_triangles for li in lt.loops}
            lo = [min(pts[k][i] for k in used) for i in range(3)]
            hi = [max(pts[k][i] for k in used) for i in range(3)]
            mat = o.data.materials[0].name
            rgb, roblox = MATS[mat]
            lst.append({
                "name": mat,
                "mesh": o.name,
                "center": [round((lo[i] + hi[i]) / 2, 4) for i in range(3)],
                "size": [round(hi[i] - lo[i], 4) for i in range(3)],
                "color": list(rgb),
                "material": roblox,
                "triangles": len(me.loop_triangles),
            })
            pieces[o.name] = o
        meta["assets"][asset] = lst
    with open(os.path.join(OUT_DIR, "propkit.json"), "w") as f:
        json.dump(meta, f, indent=1)
    ds_export.export_glb(pieces, os.path.join(OUT_DIR, "propkit.glb"))
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT_DIR, "propkit.blend"))
    total = sum(p["triangles"] for a in meta["assets"].values() for p in a)
    print(f"[propkit] {len(meta['assets'])} assets, {len(pieces)} pieces, {total} triangles")
    for a, lst in meta["assets"].items():
        print(f"  {a}: " + ", ".join(f"{p['name']}({p['triangles']})" for p in lst))


def main():
    K.reset_scene()
    setup_materials()
    build_rocks()
    build_palm()
    build_tree_broad()
    build_tree_pine()
    build_tree_dead()
    build_bush()
    build_coral()
    build_crystals()
    build_iceberg_obsidian()
    build_bones()
    build_idol_anchor()
    build_monolith()
    build_colossus()
    build_rlyeh()
    build_hulls()
    export_all()
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if "--render" in args:
        render_dir = args[args.index("--render") + 1]
        only = args[args.index("--only") + 1].split(",") if "--only" in args else None
        render_contact(render_dir, only)


def render_contact(out_dir, only=None):
    """Quick review renders: every asset on its own, laid out on a grid."""
    os.makedirs(out_dir, exist_ok=True)
    K.setup_render(res=(960, 640), water=False)
    if not bpy.context.scene.camera:
        cam_data = bpy.data.cameras.new("Cam")
        cam_obj = bpy.data.objects.new("Cam", cam_data)
        bpy.context.scene.collection.objects.link(cam_obj)
        bpy.context.scene.camera = cam_obj
    done = bpy.data.collections["Done"]
    for asset, objs in ASSETS.items():
        if only and asset not in only:
            continue
        for o in done.objects:
            o.hide_render = o not in objs
        lo = Vector((1e9, 1e9, 1e9))
        hi = -lo
        for o in objs:
            for v in o.data.vertices:
                lo = Vector((min(lo.x, v.co.x), min(lo.y, v.co.y), min(lo.z, v.co.z)))
                hi = Vector((max(hi.x, v.co.x), max(hi.y, v.co.y), max(hi.z, v.co.z)))
        c = (lo + hi) / 2
        size = (hi - lo).length
        cam = bpy.context.scene.camera
        cam.location = c + Vector((size * 0.75, -size * 0.95, size * 0.45))
        d = c - cam.location
        cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        cam.data.clip_end = size * 10
        bpy.context.scene.render.filepath = os.path.join(out_dir, asset + ".png")
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    main()
