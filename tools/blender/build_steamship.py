"""Dead Sailors - default steamship ("Harbor Steamer"), built in Blender from code.

Run (from the repository root):
  py -I tools/textures/make_ship_textures.py      (once, or after editing the textures)
  "C:/Program Files/Blender Foundation/Blender 4.3/blender.exe" -b --factory-startup --python tools/blender/build_steamship.py -- [--render <dir>]

Outputs (all regenerated every run - this script is the source of truth for the ship's shape):
  assets/ships/steamship/steamship.blend     editable Blender source (textured materials)
  assets/ships/steamship/steamship.glb       textured import file -> real MeshParts (Open Cloud upload / Import 3D)
  assets/ships/steamship/manifest.json       piece names, sizes, triangle counts, texture assignments
  src/shared/Ships/Steamship/Mesh.luau       quantized visual geometry (client EditableMesh fallback, untextured)
  src/shared/Ships/Steamship/Layout.luau     collision volumes, ladder climb volumes and anchors

Design (v2, after owner review "not detailed enough / not the reference's shape or texture"): follow
"Steamboat reference.png" closely - a deep, chunky harbour tug with a strong sheer sweeping up to a tall flared bow, a
wide raised transom, rusty black topsides over red antifouling, a rounded white deckhouse with portholes, a railed roof
deck carrying a planked wooden wheelhouse, a fat black funnel with a striped red band, bitts, tyre fenders and rope
puddings. Gameplay changes to the reference: the deckhouse sits aft of a long open cargo deck, side walkways stay 5+
studs wide, and the roof deck is reached by a wide aft stair (plus a side ladder).

Hull space: X starboard, Y up, bow toward -Z, waterline Y 0, ship root at the origin. 1 stud = 1 Blender metre.
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import shipkit as K  # noqa: E402
from shipkit import V  # noqa: E402
import ds_export as X  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
TEX = os.path.join(ROOT, "assets", "ships", "textures")
SHIP = "Steamship"

# ---------------------------------------------------------------------------------------------------------------
# Principal dimensions (studs). R15 characters are ~5.2 tall and ~2 wide.
HB = 13.0            # half beam at the deck (beam 26)
DECK = 6.5           # main deck height amidships (a deep tug hull, as in the reference)
KEEL = -6.0
BOW_Z = -37.0
STERN_Z = 33.0
BW_T = 0.75          # bulwark thickness

DH = dict(x=6.2, z0=-3.0, z1=14.5, top=13.55)            # deckhouse; its roof is the railed bridge deck
WH = dict(x=4.6, z0=-2.0, z1=5.5, y0=13.55, y1=21.0)     # planked wheelhouse on the roof
WH_DOOR = (1.55, 4.25)                                   # two back-wall doors, |X| range
STAIR = dict(w=5.0, z_top=14.5, z_bot=23.0)
FUNNEL = dict(z=9.0, r=2.5, top=31.0, rake=0.06)
LADDER_Z = (-8.0, 17.0)                                  # hull ladders (both sides)
DH_LADDER_Z = 12.6                                       # side ladder up the deckhouse (starboard)
TRANSOM_INNER_Z = STERN_Z - BW_T - 0.06                  # inner face of the stern (transom) bulwark
SAMSON = dict(z=-30.5, top=14.5)
HELM_WHEEL_CENTER = (0.0, 13.55 + 3.35, -0.6)               # helm wheel hub (wheelhouse floor + 3.35)                         # forestay post on the foredeck
LADDER_STANDOFF = 0.75                                   # hull ladders: rung line this far outboard of the hull


def smooth(t):
    return K.smooth(t)


def deck_y(z):
    """The main deck rises gently toward the bow (the reference's sheered foredeck)."""
    return DECK + 1.6 * smooth((-12.0 - z) / 25.0) ** 1.5


def bulwark_top(z):
    return deck_y(z) + 3.0 + 2.6 * smooth((-10.0 - z) / 27.0) ** 1.6 + 0.9 * smooth((z - 18.0) / 15.0)


def half_beam(z):
    if z < -12.0:
        t = min(1.0, (-12.0 - z) / (-12.0 - BOW_Z))
        return max(0.35, HB * max(0.0, 1.0 - t ** 2.4) ** 0.55)
    if z > 18.0:
        t = min(1.0, (z - 18.0) / (STERN_Z - 18.0))
        return HB * (1.0 - 0.3 * t ** 2.2)
    return HB


def keel_y(z):
    if z < -14.0:
        t = min(1.0, (-14.0 - z) / (-14.0 - BOW_Z))
        return KEEL + (deck_y(z) - 1.5 - KEEL) * t ** 2.6
    if z > 16.0:
        t = (z - 16.0) / (STERN_Z - 16.0)
        return KEEL + (3.2 - KEEL) * smooth(t)
    return KEEL


def section_power(z):
    """Bilge roundness: round bilge and wall sides amidships, a flared V toward the bow."""
    return 3.2 - 1.9 * smooth((-10.0 - z) / 27.0) - 0.8 * smooth((z - 18.0) / 15.0)


def hull_side(z, s):
    """Point on the hull skin at section z, s = 0 (keel) .. 1 (just under the rubbing strake)."""
    b, ky, dy = half_beam(z), keel_y(z), deck_y(z)
    bb = 0.5 * b
    p = section_power(z)
    return bb + (b - bb) * (1.0 - (1.0 - s) ** p), ky + (dy - 0.75 - ky) * s


def hull_x_at(z, y):
    """Hull skin half-width at height y (for fittings on the side)."""
    if y > deck_y(z) - 0.75:
        return half_beam(z)
    best = None
    for k in range(101):
        x, yy = hull_side(z, k / 100.0)
        if best is None or abs(yy - y) < abs(best[1] - y):
            best = (x, yy)
    return best[0]


def hull_x_exact(z, y):
    """Hull skin half-width at height y, by bisection on the section parameter (smooth, for surface-hugging details)."""
    if y >= deck_y(z) - 0.75:
        return half_beam(z)
    lo, hi = 0.0, 1.0
    for _ in range(40):
        mid = (lo + hi) / 2
        if hull_side(z, mid)[1] < y:
            lo = mid
        else:
            hi = mid
    return hull_side(z, (lo + hi) / 2)[0]


NAME_DROP = 2.4          # the bow name sits this far below the deck edge, following the sheer
NAME_Z = (-31.0, -16.5)  # the stretch of bow it may use (forward of the fender at z -15)


def name_line():
    """Starboard bow name line: hull-surface frames (position + outward normal) every 0.5 studs, for per-letter
    placement at runtime. The letters then hug the curved, flared bow instead of a flat board cutting through it."""
    out = []
    z = NAME_Z[0]
    while z <= NAME_Z[1] + 1e-6:
        y = deck_y(z) - NAME_DROP
        x = hull_x_exact(z, y)
        dxdz = (hull_x_exact(z + 0.2, deck_y(z + 0.2) - NAME_DROP) - hull_x_exact(z - 0.2, deck_y(z - 0.2) - NAME_DROP)) / 0.4
        dxdy = (hull_x_exact(z, y + 0.2) - hull_x_exact(z, y - 0.2)) / 0.4
        n = Vector((1.0, -dxdy, -dxdz)).normalized()
        p = Vector((x, y, z)) + n * 0.07
        yaw = math.degrees(math.atan2(-n.x, -n.z))
        pitch = math.degrees(math.asin(max(-1.0, min(1.0, n.y))))
        out.append(dict(pos=(p.x, p.y, p.z), yaw=yaw, pitch=pitch))
        z += 0.5
    return out


# ---------------------------------------------------------------------------------------------------------------
# Materials: (sRGB tint, roughness, metallic, Roblox material, reflectance) + texture (file stem, studs per tile)

TEXTURES = {
    "HullPaint": ("hull_steel", 18), "Antifouling": ("antifouling", 12), "Rubrail": ("dark_wood", 6),
    "CapRail": ("dark_wood", 6), "WoodDark": ("dark_wood", 6), "BulwarkInner": ("cream_paint", 8),
    "DeckPlanks": ("deck_planks", 10), "BridgeDeck": ("deck_planks", 10), "DeckhouseWhite": ("white_paint", 8),
    "Cream": ("white_paint", 8), "RingWhite": ("white_paint", 4), "WheelhouseWood": ("wheelhouse_planks", 6),
    "Iron": ("iron", 6), "Soot": ("funnel_black", 10), "FunnelBlack": ("funnel_black", 10), "FunnelRed": ("red_paint", 8),
    "RingRed": ("red_paint", 4), "Flag": ("red_paint", 4), "Brass": ("brass", 4), "RailMetal": ("rail_metal", 4),
    "Rope": ("rope", 2), "Rubber": ("rubber", 3), "SearchYellow": ("brass", 4),
}


def materials():
    m = K.define_material
    m("HullPaint", (52, 52, 56), 0.75, 0.3, "Metal")
    m("Antifouling", (150, 36, 28), 0.8, 0.0, "SmoothPlastic")
    m("Rubrail", (82, 58, 40), 0.8, 0.0, "Wood")
    m("CapRail", (110, 76, 50), 0.75, 0.0, "Wood")
    m("BulwarkInner", (194, 182, 152), 0.75, 0.0, "SmoothPlastic")
    m("DeckPlanks", (150, 112, 76), 0.85, 0.0, "WoodPlanks")
    m("BridgeDeck", (138, 104, 72), 0.85, 0.0, "WoodPlanks")
    m("DeckhouseWhite", (214, 208, 192), 0.7, 0.0, "SmoothPlastic")
    m("WheelhouseWood", (128, 88, 56), 0.8, 0.0, "WoodPlanks")
    m("WoodDark", (74, 50, 34), 0.8, 0.0, "Wood")
    m("Glass", (120, 140, 146), 0.05, 0.0, "Glass", 0.15, transparency=0.72)  # clear enough to steer through
    m("Iron", (40, 40, 42), 0.6, 0.6, "Metal")
    m("FunnelBlack", (30, 30, 32), 0.7, 0.2, "SmoothPlastic")
    m("FunnelRed", (164, 42, 30), 0.7, 0.0, "SmoothPlastic")
    m("Cream", (214, 206, 182), 0.7, 0.0, "SmoothPlastic")
    m("Soot", (16, 15, 15), 0.95, 0.0, "SmoothPlastic")
    m("Brass", (196, 152, 72), 0.35, 0.9, "Metal", 0.15)
    m("Embers", (255, 116, 34), 0.5, 0.0, "Neon")
    m("Rubber", (30, 30, 30), 0.95, 0.0, "SmoothPlastic")
    m("Rope", (176, 146, 100), 0.95, 0.0, "Fabric")
    m("RingWhite", (236, 232, 222), 0.6, 0.0, "SmoothPlastic")
    m("RingRed", (196, 46, 36), 0.6, 0.0, "SmoothPlastic")
    m("RailMetal", (150, 148, 140), 0.45, 0.8, "Metal")
    m("LampGlow", (255, 214, 140), 0.3, 0.0, "Neon")
    m("Flag", (120, 28, 26), 0.95, 0.0, "Fabric")
    m("GaugeFace", (232, 226, 206), 0.5, 0.0, "SmoothPlastic")
    m("SearchYellow", (214, 168, 44), 0.5, 0.3, "SmoothPlastic")


def attach_textures():
    """Wire each material's colour + normal maps (the GLB embeds them; Roblox imports them as SurfaceAppearances)."""
    for mat_name, (tex, _) in TEXTURES.items():
        mat = bpy.data.materials.get(mat_name)
        if not mat:
            continue
        nt = mat.node_tree
        bsdf = nt.nodes["Principled BSDF"]
        col_path = os.path.join(TEX, tex + "_color.png")
        nor_path = os.path.join(TEX, tex + "_normal.png")
        if not os.path.exists(col_path):
            print("[build_steamship] missing texture", col_path, "- run tools/textures/make_ship_textures.py")
            continue
        img = nt.nodes.new("ShaderNodeTexImage")
        img.image = bpy.data.images.load(col_path, check_existing=True)
        nt.links.new(img.outputs["Color"], bsdf.inputs["Base Color"])
        nimg = nt.nodes.new("ShaderNodeTexImage")
        nimg.image = bpy.data.images.load(nor_path, check_existing=True)
        nimg.image.colorspace_settings.name = "Non-Color"
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(nimg.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])


# ---------------------------------------------------------------------------------------------------------------
# Geometry helpers on top of shipkit

def obox(name, center, size, material, rot=(0.0, 0.0, 0.0)):
    """Box at a Roblox-space centre with Roblox-space rotation (degrees: X, then Y, then Z)."""
    rx, ry, rz = (math.radians(a) for a in rot)
    rm = (Matrix.Rotation(ry, 3, "Y") @ Matrix.Rotation(rx, 3, "X") @ Matrix.Rotation(rz, 3, "Z"))
    bm = bmesh.new()
    hx, hy, hz = size[0] / 2, size[1] / 2, size[2] / 2
    corners = [Vector((sx * hx, sy * hy, sz * hz)) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
    vs = []
    c = Vector(center)
    for p in corners:
        q = rm @ p + c
        vs.append(bm.verts.new(V(q.x, q.y, q.z)))
    for f in [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]:
        bm.faces.new([vs[i] for i in f])
    obj = K.mesh_object(name, bm, material, 30)
    K.fix_normals(obj)
    return obj


def torus(name, center, axis, R, r, mats, segs=24, sides=10):
    bm = bmesh.new()
    rings = []
    for i in range(segs):
        a = 2 * math.pi * i / segs
        ring = []
        for j in range(sides):
            b = 2 * math.pi * j / sides
            rr = R + r * math.cos(b)
            h = r * math.sin(b)
            u, v = rr * math.cos(a), rr * math.sin(a)
            if axis == "x":
                p = (center[0] + h, center[1] + v, center[2] + u)
            elif axis == "y":
                p = (center[0] + u, center[1] + h, center[2] + v)
            else:
                p = (center[0] + u, center[1] + v, center[2] + h)
            ring.append(bm.verts.new(V(*p)))
        rings.append(ring)
    me = bpy.data.meshes.new(name)
    for i in range(segs):
        for j in range(sides):
            a, b = rings[i], rings[(i + 1) % segs]
            f = bm.faces.new([a[j], b[j], b[(j + 1) % sides], a[(j + 1) % sides]])
            f.material_index = ((i * 4) // segs) % len(mats)
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(obj)
    for m in mats:
        me.materials.append(bpy.data.materials[m])
    K.fix_normals(obj)
    K.set_smooth(obj, 50)
    return obj


def cyl(name, center, axis, radius, length, material, sides=16):
    return K.cylinder(name, center, axis, radius, length, material, sides=sides)


def tube(name, pts, radius, material, sides=8):
    return K.tube(name, pts, radius, material, sides=sides)


def bitt(x, z, y0):
    """Twin mooring bitt on a base plate (the reference has these fore and aft)."""
    obox("BittBase", (x, y0 + 0.12, z), (1.2, 0.24, 2.6), "Iron")
    for dz in (-0.7, 0.7):
        cyl("Bitt", (x, y0 + 0.85, z + dz), "y", 0.42, 1.3, "Iron", sides=14)
        cyl("BittCap", (x, y0 + 1.55, z + dz), "y", 0.52, 0.14, "Iron", sides=14)
    cyl("BittBar", (x, y0 + 1.0, z), "z", 0.14, 1.4, "Iron", sides=8)


# ---------------------------------------------------------------------------------------------------------------
# Hull

TAG_RANK = {"keel": 0, "hull": 1, "rub": 2, "rubtop": 3, "bulwark": 4, "cap": 5, "inner": 6, "deck": 7}
TAG_MAT = {"keel": "HullPaint", "hull": "HullPaint", "rub": "Rubrail", "rubtop": "Rubrail", "bulwark": "HullPaint",
           "cap": "CapRail", "inner": "BulwarkInner", "deck": "DeckPlanks"}


def hull_section(z):
    b, ky, dy, bt = half_beam(z), keel_y(z), deck_y(z), bulwark_top(z)
    pts = [(0.0, ky, "keel"), (0.35 * b, ky, "hull")]
    for k in range(1, 13):
        x, y = hull_side(z, k / 12.0)
        pts.append((x, y, "hull"))
    flare = 0.25 + 0.35 * smooth((-14.0 - z) / 22.0)  # the bow bulwark leans out (reference)
    pts += [
        (b + 0.35, dy - 0.6, "rub"),
        (b + 0.35, dy + 0.05, "rub"),
        (b + 0.05, dy + 0.25, "rubtop"),
        (b + flare, bt - 0.15, "bulwark"),
        (b + flare + 0.1, bt, "cap"),
        (max(0.0, b + flare - BW_T - 0.1), bt, "cap"),
        (max(0.0, b - BW_T), bt - 0.15, "inner"),
        (max(0.0, b - BW_T), dy, "inner"),
        (0.0, dy, "deck"),
    ]
    return pts


def build_hull():
    us = sorted(set([i / 90 for i in range(91)] + [1 - 0.004 * i for i in range(14)] + [0.004 * i for i in range(10)]))
    z_of = lambda u: STERN_Z + (BOW_Z - STERN_Z) * u  # noqa: E731
    mats = ["HullPaint", "Rubrail", "CapRail", "BulwarkInner", "DeckPlanks"]

    def quad_mat(ta, tb, u):
        t = ta if TAG_RANK[ta] > TAG_RANK[tb] else tb
        return TAG_MAT[t]

    hull = K.loft_hull("Hull", us, z_of, lambda u: hull_section(z_of(u)), quad_mat, mats, "HullPaint", smooth_angle=34)
    K.waterline_paint(hull, ["HullPaint"], [(1.1, "Antifouling"), (99.0, "HullPaint")])
    # Raised plate seams (horizontal strakes and vertical butts) so the rusty plating reads at a distance.
    for y in (1.8, 4.0):
        for side in (-1, 1):
            pts = []
            for z in [STERN_Z - 2.0 - k * 1.5 for k in range(46)]:
                if z < BOW_Z + 4.5 or keel_y(z) > y - 0.5:
                    continue
                pts.append((side * (hull_x_at(z, y) + 0.03), y, z))
            if len(pts) > 2:
                tube("PlateSeam", pts, 0.07, "HullPaint", sides=5)
    for z in [-28 + 4.0 * k for k in range(13)]:
        for side in (-1, 1):
            y0, y1 = max(keel_y(z) + 0.5, 1.3), deck_y(z) - 1.0
            if y1 - y0 < 1.0:
                continue
            pts = [(side * (hull_x_at(z, y) + 0.03), y, z) for y in (y0, (y0 + y1) / 2, y1)]
            tube("PlateSeamV", pts, 0.05, "HullPaint", sides=4)
    # Scuppers: dark slots at the foot of the bulwark.
    for z in [-24 + 6.0 * k for k in range(9)]:
        for side in (-1, 1):
            b = half_beam(z)
            obox("Scupper", (side * (b + 0.08), deck_y(z) + 0.35, z), (0.12, 0.4, 1.2), "Soot")
    return hull


def build_running_gear():
    obox("Rudder", (0, -1.4, 30.6), (0.4, 6.4, 2.6), "Iron")
    cyl("RudderStock", (0, 2.4, 30.0), "y", 0.2, 1.6, "Iron")
    obox("Skeg", (0, -4.8, 27.5), (0.4, 0.5, 6.0), "Iron")
    prop = [cyl("PropHub", (0, -3.4, 26.8), "z", 0.55, 1.3, "Brass", sides=12)]
    for k in range(4):
        a = k * 90.0
        ar = math.radians(a)
        c = (math.cos(ar) * 1.25, -3.4 + math.sin(ar) * 1.25, 26.8)
        blade = obox("PropBlade%d" % k, c, (1.6, 0.95, 0.12), "Brass", rot=(0.0, 0.0, a))
        axis = Vector((math.cos(ar), math.sin(ar), 0.0))
        rot = Matrix.Rotation(math.radians(28), 3, axis)
        cvec = Vector(c)
        for v in blade.data.vertices:
            p = Vector(K.R(v.co))
            q = rot @ (p - cvec) + cvec
            v.co = V(q.x, q.y, q.z)
        prop.append(blade)
    return prop


# ---------------------------------------------------------------------------------------------------------------
# Deckhouse, furnace, roof deck, wheelhouse, funnel, stair, fittings

DH_RADII = [3.0, 3.0, 1.4, 1.4]  # front corners well rounded (reference), aft corners tighter


def dh_corners(pad=0.0):
    x, z0, z1 = DH["x"] + pad, DH["z0"] - pad, DH["z1"] + pad
    return [(-x, z0), (x, z0), (x, z1), (-x, z1)]


def build_deckhouse():
    x, z0, z1, top = DH["x"], DH["z0"], DH["z1"], DH["top"]
    levels = [(DECK, 0), (DECK + 0.6, 0), (top - 0.3, 0), (top - 0.3, -0.35), (top + 0.05, -0.35), (top + 0.05, 0.0)]
    rings, tags = K.stack(lambda y: dh_corners(), DH_RADII, levels, segs=6, subdiv=4)
    band_mat = ["Iron", "DeckhouseWhite", "CapRail", "CapRail", "BridgeDeck"]
    K.plan_loft("Deckhouse", rings, tags, lambda k, tag: band_mat[min(k, len(band_mat) - 1)], cap_top=True)
    py = 11.0
    for side in (-1, 1):
        for z in (0.4, 5.6, 8.1):
            cyl("PortRim", (side * (x + 0.08), py, z), "x", 0.7, 0.22, "Brass", sides=16)
            cyl("PortGlass", (side * (x + 0.16), py, z), "x", 0.5, 0.12, "Glass", sides=16)
        obox("DoorFrame", (side * (x + 0.04), DECK + 2.9, 10.6), (0.1, 5.9, 3.0), "Iron")
        obox("Door", (side * (x + 0.09), DECK + 2.8, 10.6), (0.12, 5.6, 2.6), "WoodDark")
        cyl("DoorPort", (side * (x + 0.18), DECK + 4.3, 10.6), "x", 0.38, 0.1, "Glass", sides=12)
        cyl("DoorKnob", (side * (x + 0.22), DECK + 2.6, 11.5), "x", 0.12, 0.2, "Brass", sides=8)
        obox("RingBoard", (side * (x + 0.05), 10.0, 3.0), (0.1, 2.4, 2.4), "Cream")
        torus("LifeRing", (side * (x + 0.28), 10.0, 3.0), "x", 0.8, 0.24, ["RingWhite", "RingRed"], segs=24, sides=8)
        tube("HouseRail", [(side * (x + 0.35), 9.2, -0.5), (side * (x + 0.35), 9.2, 8.6)], 0.07, "RailMetal", sides=6)
        for z in (-0.5, 4.0, 8.6):
            tube("HouseRailBracket", [(side * (x + 0.35), 9.2, z), (side * x, 9.2, z)], 0.05, "RailMetal", sides=5)
    for px in (-4.2, 4.2):
        cyl("PortRim", (px, py, z1 + 0.08), "z", 0.7, 0.22, "Brass", sides=16)
        cyl("PortGlass", (px, py, z1 + 0.16), "z", 0.5, 0.12, "Glass", sides=16)
    for px in (-3.6, 3.6):
        tube("SteamPipe", [(px, DECK + 5.4, z0 - 0.2), (px, top - 0.1, z0 - 0.2)], 0.18, "Iron", sides=8)
    # Starboard side ladder to the roof (climbable: a truss collider sits behind it).
    lx = x + 0.45
    for dz in (-0.7, 0.7):
        tube("HouseLadderRail", [(lx, DECK, DH_LADDER_Z + dz), (lx, top + 2.2, DH_LADDER_Z + dz), (x - 0.3, top + 2.2, DH_LADDER_Z + dz)], 0.08, "RailMetal")
    y = DECK + 0.6
    while y < top:
        tube("HouseLadderRung", [(lx, y, DH_LADDER_Z - 0.7), (lx, y, DH_LADDER_Z + 0.7)], 0.06, "RailMetal")
        y += 1.0


def build_furnace():
    z0 = DH["z0"]
    z_front, z_back = z0 - 2.2, z0
    zc = (z_front + z_back) / 2
    depth = z_back - z_front
    y0 = DECK
    obox("FurnacePlinth", (0, y0 + 0.55, zc), (6.4, 1.1, depth), "Iron")
    for side in (-1, 1):
        obox("FurnaceJamb", (side * 2.4, y0 + 2.5, zc), (1.6, 2.8, depth), "Iron")
    obox("FurnaceLintel", (0, y0 + 4.95, zc), (6.4, 2.1, depth), "Iron")
    obox("FurnaceBand", (0, y0 + 6.05, zc), (6.8, 0.2, depth + 0.3), "WoodDark")
    obox("FurnaceTop", (0, y0 + 6.25, zc + 0.1), (6.0, 0.25, depth - 0.2), "Iron")
    for x in (-2.9, -1.0, 1.0, 2.9):
        for y in (y0 + 0.8, y0 + 5.4):
            K.sphere("Rivet", (x, y, z_front - 0.02), 0.13, "Iron", segs=(8, 4))
    obox("FireBack", (0, y0 + 2.5, z_back - 0.45), (3.2, 2.8, 0.3), "Embers")
    obox("CoalBed", (0, y0 + 1.35, zc + 0.2), (3.0, 0.5, depth - 0.6), "Embers")
    for (cx, cy, sx, sy) in ((0, y0 + 4.0, 3.6, 0.22), (0, y0 + 1.05, 3.6, 0.22), (-1.7, y0 + 2.5, 0.22, 3.1), (1.7, y0 + 2.5, 0.22, 3.1)):
        obox("MouthFrame", (cx, cy, z_front - 0.06), (sx, sy, 0.14), "Brass")
    obox("FireDoor", (3.45, y0 + 2.5, z_front - 0.55), (0.18, 2.6, 1.1), "Iron", rot=(0, -20, 0))
    cyl("FireDoorLatch", (3.7, y0 + 2.5, z_front - 0.95), "x", 0.1, 0.25, "Brass", sides=8)
    cyl("GaugeRim", (0, y0 + 5.1, z_front - 0.06), "z", 0.62, 0.14, "Brass", sides=20)
    cyl("GaugeFace", (0, y0 + 5.1, z_front - 0.12), "z", 0.5, 0.06, "GaugeFace", sides=20)
    obox("GaugeNeedle", (0.12, y0 + 5.22, z_front - 0.17), (0.05, 0.42, 0.03), "Soot", rot=(0, 0, -40))
    tube("ShovelHandle", [(-3.35, y0 + 1.2, z_front + 0.4), (-3.35, y0 + 4.4, z_front + 0.4)], 0.07, "WoodDark", sides=6)
    obox("ShovelBlade", (-3.35, y0 + 0.75, z_front + 0.4), (0.08, 0.9, 0.8), "Iron")


def roof_rail_path():
    """Rail line around the roof edge, as polylines split at the stair head and the side-ladder head."""
    pts, _ = K.plan_ring(dh_corners(0.15), DH_RADII, 0, segs=4, subdiv=6)
    pts = [(p[0], p[2]) for p in pts]
    gap = STAIR["w"] / 2 + 0.15

    def open_at(p):
        px, pz = p
        if pz > DH["z1"] - 0.5 and abs(px) < gap:
            return True
        if px > DH["x"] - 0.5 and abs(pz - DH_LADDER_Z) < 1.0:
            return True
        return False

    start = next(i for i, p in enumerate(pts) if open_at(p))
    pts = pts[start:] + pts[:start]
    lines, cur = [], []
    for p in pts + [pts[0]]:
        if open_at(p):
            if len(cur) > 1:
                lines.append(cur)
            cur = []
        else:
            cur.append(p)
    if len(cur) > 1:
        lines.append(cur)
    return lines


def build_roof_rails():
    y0 = DH["top"] + 0.05
    for line in roof_rail_path():
        for h, r in ((1.5, 0.08), (3.0, 0.1)):
            tube("RoofRail", [(px, y0 + h, pz) for px, pz in line], r, "RailMetal")
        acc = 99.0
        last = None
        for i, p in enumerate(line):
            if last is not None:
                acc += math.hypot(p[0] - last[0], p[1] - last[1])
            if acc >= 2.4 or i == len(line) - 1:
                tube("Stanchion", [(p[0], y0, p[1]), (p[0], y0 + 3.0, p[1])], 0.085, "RailMetal", sides=6)
                acc = 0.0
            last = p


def build_wheelhouse():
    x, z0, z1, y0, y1 = WH["x"], WH["z0"], WH["z1"], WH["y0"], WH["y1"]
    zc = (z0 + z1) / 2
    win0, win1 = y0 + 3.0, y0 + 6.0
    t = 0.45
    d0, d1 = WH_DOOR
    obox("WhFrontLow", (0, (y0 + win0) / 2, z0), (2 * x + t, win0 - y0, t), "WheelhouseWood")
    obox("WhFrontHigh", (0, (win1 + y1) / 2, z0), (2 * x + t, y1 - win1, t), "WheelhouseWood")
    obox("WhBackHigh", (0, (win1 + y1) / 2, z1), (2 * x + t, y1 - win1, t), "WheelhouseWood")
    obox("WhBackLow", (0, (y0 + win0) / 2, z1), (2 * d0, win0 - y0, t), "WheelhouseWood")
    for xp in (-1.4, 1.4):
        obox("WhBackPost", (xp, (win0 + win1) / 2, z1), (0.3, win1 - win0, t + 0.04), "WoodDark")
    obox("WhBackGlass", (0, (win0 + win1) / 2, z1), (2.5, win1 - win0, 0.12), "Glass")
    for side in (-1, 1):
        obox("WhBackReturn", (side * (d1 + x + t / 2) / 2, (y0 + win1) / 2, z1), (x + t / 2 - d1, win1 - y0, t), "WheelhouseWood")
        for xp in (d0, d1):
            obox("WhDoorJamb", (side * xp, (y0 + win1) / 2, z1), (0.28, win1 - y0, t + 0.12), "WoodDark")
        obox("WhDoorHead", (side * (d0 + d1) / 2, win1 + 0.08, z1), (d1 - d0 + 0.3, 0.25, t + 0.12), "WoodDark")
        obox("WhSideLow", (side * x, (y0 + win0) / 2, zc), (t, win0 - y0, z1 - z0), "WheelhouseWood")
        obox("WhSideHigh", (side * x, (win1 + y1) / 2, zc), (t, y1 - win1, z1 - z0), "WheelhouseWood")
        for zp in (z0, 0.6, 3.0, z1):
            obox("WhSidePost", (side * x, (win0 + win1) / 2, zp), (t + 0.04, win1 - win0, 0.3), "WoodDark")
        for (ga, gb) in ((z0, 0.6), (0.6, 3.0), (3.0, z1)):
            obox("WhSideGlass", (side * x, (win0 + win1) / 2, (ga + gb) / 2), (0.12, win1 - win0, gb - ga - 0.28), "Glass")
        for zp in (z0, z1):
            obox("WhCorner", (side * x, (y0 + y1) / 2, zp), (t + 0.12, y1 - y0, t + 0.12), "WoodDark")
        obox("NavBoard", (side * (x + 0.45), win1 + 0.3, 0.0), (0.12, 0.9, 1.4), "WoodDark")
        cyl("NavLamp", (side * (x + 0.62), win1 + 0.35, 0.0), "y", 0.22, 0.45, "RingRed" if side < 0 else "Glass", sides=10)
    for xp in (-x, -1.55, 1.55, x):
        obox("WhFrontPost", (xp, (win0 + win1) / 2, z0), (0.3, win1 - win0, t + 0.04), "WoodDark")
    for (xa, xb) in ((-x, -1.55), (-1.55, 1.55), (1.55, x)):
        obox("WhFrontGlass", ((xa + xb) / 2, (win0 + win1) / 2, z0), (xb - xa - 0.28, win1 - win0, 0.12), "Glass")
    obox("WhSillFront", (0, win0 - 0.05, z0 - 0.3), (2 * x + 0.6, 0.18, 0.5), "WoodDark")
    for side in (-1, 1):
        obox("WhSillSide", (side * (x + 0.3), win0 - 0.05, zc), (0.5, 0.18, z1 - z0 + 0.6), "WoodDark")
    corners = [(-x - 0.7, z0 - 0.8), (x + 0.7, z0 - 0.8), (x + 0.7, z1 + 0.6), (-x - 0.7, z1 + 0.6)]
    rings, tags = K.stack(lambda y: corners, 0.4, [(y1, 0), (y1 + 0.35, 0), (y1 + 0.5, 0.5)], segs=3, subdiv=2)
    K.plan_loft("WhRoof", rings, tags, lambda k, tag: ["WoodDark", "Iron"][min(k, 1)], cap_top=True, cap_bottom=True)
    cyl("SearchlightBody", (-2.6, y1 + 1.35, z0 + 0.2), "z", 0.6, 1.2, "SearchYellow", sides=14)
    cyl("SearchlightLens", (-2.6, y1 + 1.35, z0 - 0.42), "z", 0.5, 0.06, "Glass", sides=14)
    obox("SearchlightYoke", (-2.6, y1 + 0.85, z0 + 0.2), (1.4, 0.25, 0.35), "Iron")
    obox("RadioBox", (1.6, y1 + 0.95, 1.2), (1.8, 0.9, 1.3), "RailMetal")
    obox("RadioLid", (1.6, y1 + 1.45, 1.2), (2.0, 0.12, 1.5), "Iron")
    tube("Mast", [(0, y1 + 0.5, 3.6), (0, 31.5, 3.6)], 0.15, "RailMetal", sides=8)
    tube("Yard", [(-1.6, 28.6, 3.6), (1.6, 28.6, 3.6)], 0.08, "RailMetal", sides=6)
    K.sphere("MastLamp", (0, 31.7, 3.6), 0.26, "LampGlow", segs=(10, 6))
    for side in (-1, 1):
        tube("MastStay", [(0, 30.5, 3.6), (side * (x + 0.4), y1 + 0.45, z1 + 0.3)], 0.03, "RailMetal", sides=4)
    tube("Forestay", [(0, 30.5, 3.6), (0, SAMSON["top"] + 0.4, SAMSON["z"])], 0.03, "RailMetal", sides=4)
    cyl("Bell", (0, win1 + 0.9, z0 - 0.55), "y", 0.32, 0.45, "Brass", sides=12)
    obox("BellBracket", (0, win1 + 1.25, z0 - 0.35), (0.12, 0.12, 0.5), "Iron")
    obox("HelmPedestal", (0, y0 + 1.5, -0.3), (0.8, 3.0, 0.8), "WoodDark")
    obox("HelmPedestalCap", (0, y0 + 3.05, -0.3), (1.0, 0.2, 1.0), "Brass")
    # Sized for a first-person captain: the wheel's top sits below eye level, so the bow shows through the window.
    wheel = []
    wc = HELM_WHEEL_CENTER
    wheel.append(torus("HelmRim", wc, "z", 1.0, 0.09, ["WoodDark"], segs=28, sides=8))
    wheel.append(cyl("HelmHub", wc, "z", 0.26, 0.4, "Brass", sides=12))
    for k in range(8):
        a = 2 * math.pi * k / 8
        p0 = (wc[0] + math.cos(a) * 0.24, wc[1] + math.sin(a) * 0.24, wc[2])
        p1 = (wc[0] + math.cos(a) * 1.35, wc[1] + math.sin(a) * 1.35, wc[2])
        wheel.append(tube("HelmSpoke", [p0, p1], 0.085, "WoodDark", sides=6))
    cyl("HelmPlate", (0, y0 + 0.03, 1.7), "y", 1.1, 0.06, "Brass", sides=18)
    cyl("TelegraphColumn", (2.6, y0 + 1.4, -1.0), "y", 0.22, 2.8, "Brass", sides=10)
    cyl("TelegraphDialRim", (2.6, y0 + 3.25, -1.0), "z", 0.6, 0.3, "Brass", sides=18)
    cyl("TelegraphDial", (2.6, y0 + 3.25, -0.82), "z", 0.48, 0.06, "GaugeFace", sides=18)
    obox("TelegraphLever", (2.6, y0 + 3.45, -0.75), (0.08, 0.6, 0.08), "Soot", rot=(0, 0, 25))
    obox("BinnacleBase", (-2.6, y0 + 1.3, -1.0), (0.7, 2.6, 0.7), "WoodDark")
    K.sphere("BinnacleDome", (-2.6, y0 + 2.8, -1.0), 0.48, "Brass", segs=(14, 7))
    obox("ConsoleShelf", (0, y0 + 2.7, -1.45), (2 * x - 0.6, 0.22, 0.75), "WoodDark")
    obox("ConsoleFace", (0, y0 + 1.8, -1.66), (6.0, 1.7, 0.12), "WoodDark")
    return wheel


def funnel_z(y):
    return FUNNEL["z"] + (y - DH["top"]) * FUNNEL["rake"]


def build_funnel():
    r, top = FUNNEL["r"], FUNNEL["top"]
    ys = [DH["top"], DH["top"] + 0.4, DH["top"] + 0.45, 22.6, 23.2, 23.6, 25.6, 26.0, 26.6, 30.2, 30.6, top, top]
    rs = [r + 0.5, r + 0.5, r, r, r, r, r, r, r, r, r + 0.35, r + 0.35, r - 0.45]
    mats = ["Iron", "Iron", "FunnelBlack", "FunnelRed", "FunnelBlack", "FunnelRed", "FunnelBlack", "FunnelRed",
            "FunnelBlack", "FunnelBlack", "FunnelBlack", "Soot"]
    sides = 30
    rings = []
    for y, rr in zip(ys, rs):
        zc = funnel_z(y)
        rings.append([(rr * math.cos(2 * math.pi * i / sides), y, zc + rr * math.sin(2 * math.pi * i / sides)) for i in range(sides)])
    K.loft_rings("Funnel", rings, lambda k: mats[min(k, len(mats) - 1)], cap_top=True, top_center=(0.0, top - 4.0, funnel_z(top - 4.0)))
    for y in (16.5, 20.0, 28.5):
        torus("FunnelBand", (0, y, funnel_z(y)), "y", r + 0.02, 0.07, ["Iron"], segs=30, sides=4)
    zc = funnel_z(24.6)
    obox("Emblem", (0, 24.6, zc - r - 0.02), (1.5, 1.2, 0.08), "Cream")
    obox("EmblemMark", (0, 24.6, zc - r - 0.07), (0.9, 0.65, 0.04), "FunnelBlack")
    cyl("Whistle", (0, 28.4, funnel_z(28.4) - r - 0.35), "y", 0.2, 1.3, "Brass", sides=10)
    K.sphere("WhistleBell", (0, 29.15, funnel_z(28.4) - r - 0.35), 0.26, "Brass", segs=(10, 6))
    tube("FunnelSteamPipe", [(0.9, DH["top"] + 0.4, funnel_z(14) + r + 0.15), (0.9, top + 0.4, funnel_z(top) + r + 0.1)], 0.16, "Iron", sides=8)
    for sx in (-1, 1):
        tube("FunnelGuy", [(sx * r * 0.8, 29.0, funnel_z(29.0)), (sx * (DH["x"] - 0.2), DH["top"] + 3.0, DH["z1"] - 0.6)], 0.03, "RailMetal", sides=4)


def build_stair():
    w, zt, zb = STAIR["w"], STAIR["z_top"], STAIR["z_bot"]
    rise = DH["top"] - DECK
    n = int(round(rise))
    run = (zb - zt) / n
    for i in range(1, n):
        y = DECK + rise * i / n
        z_front = zb - (i - 1) * run
        obox("StairTread", (0, y - 0.12, z_front - run / 2), (w - 0.3, 0.24, run + 0.15), "WoodDark")
        obox("StairRiser", (0, y - 0.6, z_front - 0.05), (w - 0.3, 0.95, 0.1), "WoodDark")
    ang = math.degrees(math.atan2(rise, zb - zt))
    length = math.hypot(rise, zb - zt)
    for side in (-1, 1):
        obox("StairStringer", (side * (w / 2 - 0.1), (DECK + DH["top"]) / 2, (zt + zb) / 2), (0.25, 0.9, length + 0.4), "Iron", rot=(ang, 0, 0))
        tube("StairHandrail", [(side * (w / 2 + 0.05), DECK + 3.0, zb + 0.2), (side * (w / 2 + 0.05), DH["top"] + 3.0, zt)], 0.1, "RailMetal")
        for t in (0.0, 0.5, 1.0):
            z = zb - (zb - zt) * t
            y = DECK + rise * t
            tube("StairPost", [(side * (w / 2 + 0.05), y, z), (side * (w / 2 + 0.05), y + 3.0, z)], 0.08, "RailMetal")


def build_transom():
    """Stern bulwark across the transom (v2 left the stern open above the deck: only an invisible wall stood there)."""
    b, bt = half_beam(STERN_Z), bulwark_top(STERN_Z)
    zc = STERN_Z - BW_T / 2
    obox("TransomBulwark", (0, (DECK - 0.1 + bt - 0.15) / 2, zc), (2 * (b + 0.22), bt - 0.15 - DECK + 0.1, BW_T), "HullPaint")
    obox("TransomLining", (0, (DECK + bt - 0.15) / 2, TRANSOM_INNER_Z + 0.03), (2 * (b - BW_T), bt - 0.15 - DECK, 0.06), "BulwarkInner")
    obox("TransomCap", (0, bt - 0.07, zc + 0.05), (2 * (b + 0.32), 0.2, BW_T + 0.35), "CapRail")
    for x in (-6.0, -2.0, 2.0, 6.0):
        obox("BulwarkStay", (x, DECK + (bt - DECK) / 2, TRANSOM_INNER_Z - 0.12), (0.3, bt - DECK - 0.1, 0.22), "BulwarkInner")


def build_fittings():
    for z in LADDER_Z:
        b = half_beam(z)
        bt = bulwark_top(z)
        for side in (-1, 1):
            xo = side * (b + LADDER_STANDOFF)
            for dz in (-0.8, 0.8):
                pts = [(xo, -3.6, z + dz), (xo, bt + 0.9, z + dz), (side * (b + 0.1), bt + 1.25, z + dz), (side * (b - 0.9), bt + 0.5, z + dz)]
                tube("LadderRail", pts, 0.1, "RailMetal")
            y = -3.2
            while y < bt - 0.2:
                tube("LadderRung", [(xo, y, z - 0.8), (xo, y, z + 0.8)], 0.07, "RailMetal")
                y += 1.05
            for yb in (DECK - 1.6, 2.6, -0.5):
                hx = hull_x_at(z, yb)
                for dz in (-0.8, 0.8):
                    tube("LadderBracket", [(xo, yb, z + dz), (side * (hx + 0.02), yb, z + dz)], 0.07, "RailMetal")
    for z in (-15.0, -1.5, 6.5, 24.0):  # the forward fender sits clear of the bow name
        for side in (-1, 1):
            hx = hull_x_at(z, 3.4)
            c = (side * (hx + 0.55), 3.4, z)
            torus("Fender", c, "x", 0.95, 0.38, ["Rubber"], segs=18, sides=8)
            tube("FenderRope", [(side * (hx + 0.55), 4.7, z), (side * (half_beam(z) + 0.5), bulwark_top(z) + 0.05, z)], 0.07, "Rope", sides=6)
    # (Rope puddings at bow and stern: removed in v2 - TODO: re-add following the hull curve.)
    for (x, z) in ((4.6, -27.0), (-4.6, -27.0), (8.2, 29.0), (-8.2, 29.0)):
        bitt(x, z, deck_y(z))
    for (z, side) in ((-30.0, 1), (-30.0, -1), (26.0, 1), (26.0, -1)):
        b = half_beam(z)
        obox("Fairlead", (side * (b - 0.3), bulwark_top(z) + 0.2, z), (1.0, 0.5, 1.4), "Iron")
    for z in [-30 + 3.0 * k for k in range(21)]:
        b = half_beam(z)
        if b < 4:
            continue
        for side in (-1, 1):
            h = bulwark_top(z) - deck_y(z)
            obox("BulwarkStay", (side * (b - BW_T - 0.1), deck_y(z) + h / 2, z), (0.22, h - 0.1, 0.3), "BulwarkInner")
    build_transom()
    # Stern flag: the staff stands on the deck and is clamped to the inside of the transom bulwark (v2 had it hanging in
    # the air behind an open stern).
    bt = bulwark_top(STERN_Z)
    fz = TRANSOM_INNER_Z - 0.22
    obox("FlagstaffFoot", (0, DECK + 0.15, fz), (0.7, 0.3, 0.7), "Iron")
    cyl("Flagstaff", (0, (DECK + bt + 7.6) / 2, fz), "y", 0.12, bt + 7.6 - DECK, "WoodDark", sides=8)
    for yb in (DECK + 1.2, bt - 0.4):
        obox("FlagstaffClamp", (0, yb, (fz + TRANSOM_INNER_Z) / 2), (0.36, 0.2, TRANSOM_INNER_Z - fz + 0.1), "Iron")
    K.sphere("FlagstaffTruck", (0, bt + 7.7, fz), 0.17, "Brass", segs=(8, 5))
    flag = bmesh.new()
    fy = bt + 7.4
    pts = ((0, fy, fz + 0.1), (0, fy - 1.8, fz + 0.1), (0, fy - 0.9, fz + 2.9))
    v = [flag.verts.new(V(*p)) for p in pts]
    flag.faces.new(v)
    w = [flag.verts.new(V(*p)) for p in pts]
    flag.faces.new(list(reversed(w)))
    K.mesh_object("Flag", flag, "Flag", 10)
    # Forestay post on the foredeck (v2 hung the forestay on a thin jackstaff perched on the stem tip, which read as a
    # floating stick): a stout iron post standing on the deck, with a cap and a crosstree.
    zp, yp, top = SAMSON["z"], deck_y(SAMSON["z"]), SAMSON["top"]
    obox("SamsonBase", (0, yp + 0.15, zp), (1.5, 0.3, 1.5), "Iron")
    cyl("SamsonPost", (0, (yp + top) / 2, zp), "y", 0.42, top - yp, "Iron", sides=14)
    cyl("SamsonCap", (0, top + 0.1, zp), "y", 0.55, 0.2, "Iron", sides=14)
    tube("SamsonCrosstree", [(-1.1, top - 1.2, zp), (1.1, top - 1.2, zp)], 0.11, "Iron", sides=8)
    obox("SamsonEye", (0, top + 0.35, zp), (0.12, 0.3, 0.3), "Iron")
    for side in (-1, 1):
        z = -31.5
        y = deck_y(z) - 1.6
        hx = hull_x_at(z, y)
        cyl("Hawse", (side * (hx + 0.05), y, z), "x", 0.55, 0.3, "Iron", sides=12)
        cyl("HawseHole", (side * (hx + 0.2), y, z), "x", 0.35, 0.1, "Soot", sides=12)
        obox("AnchorShank", (side * (hx + 0.35), y - 1.6, z + 0.2), (0.3, 2.6, 0.35), "Iron")
        obox("AnchorArms", (side * (hx + 0.35), y - 2.9, z + 0.2), (0.3, 0.35, 2.2), "Iron")


# ---------------------------------------------------------------------------------------------------------------
# Collision and anchors (exported to Layout.luau)

C_DECK = (150, 112, 76)
C_HULL = (52, 52, 56)
C_WHITE = (214, 208, 192)
C_WOOD = (128, 88, 56)
C_IRON = (40, 40, 42)
C_INNER = (194, 182, 152)


def colliders():
    cs = []

    def add(name, pos, size, role, material="SmoothPlastic", color=C_HULL, cls="Part", **kw):
        d = dict(name=name, pos=pos, size=size, role=role, material=material, color=color)
        d["class"] = cls
        d.update(kw)
        cs.append(d)

    bounds = [BOW_Z + 0.4 + 1.5 * i for i in range(17)]
    bounds = [b for b in bounds if b < -14.0] + [-14.0, -12.0, 18.0] + [18.0 + 1.5 * i for i in range(1, 11)]
    bounds = sorted(set(round(b, 3) for b in bounds if b <= STERN_Z))
    if bounds[-1] < STERN_Z:
        bounds.append(STERN_Z)
    for z0, z1 in zip(bounds[:-1], bounds[1:]):
        hw = (half_beam(z0) + half_beam(z1)) / 2
        top = (deck_y(z0) + deck_y(z1)) / 2
        bottom = -3.5
        add("DeckSlice", (0, (top + bottom) / 2, (z0 + z1) / 2), (2 * hw, top - bottom, z1 - z0), "Deck", "WoodPlanks", C_DECK)
    zs = [BOW_Z + 0.4 + 1.5 * i for i in range(16)] + [-14.0, -12.0, 0.0, 12.0, 18.0] + [18.0 + 1.5 * i for i in range(1, 10)] + [STERN_Z - 0.3]
    zs = sorted(set(round(z, 3) for z in zs if z <= STERN_Z - 0.3))
    for side in (-1, 1):
        for z0, z1 in zip(zs[:-1], zs[1:]):
            x0, x1 = side * (half_beam(z0) - BW_T / 2), side * (half_beam(z1) - BW_T / 2)
            dx, dz = x1 - x0, z1 - z0
            length = math.hypot(dx, dz) + 0.25
            bottom = min(deck_y(z0), deck_y(z1))
            top = (bulwark_top(z0) + bulwark_top(z1)) / 2
            yaw = math.degrees(math.atan2(dx, dz))
            add("Bulwark", ((x0 + x1) / 2, (bottom + top) / 2, (z0 + z1) / 2), (BW_T, top - bottom, length), "Wall", "SmoothPlastic", C_INNER, yaw=yaw)
    bs = half_beam(STERN_Z - 0.3)
    add("BulwarkTransom", (0, (DECK + bulwark_top(STERN_Z)) / 2, TRANSOM_INNER_Z + BW_T / 2), (2 * bs, bulwark_top(STERN_Z) - DECK, BW_T), "Wall", "SmoothPlastic", C_INNER)
    x, z0, z1, top = DH["x"], DH["z0"], DH["z1"], DH["top"]
    h = top - DECK
    add("Deckhouse", (0, DECK + h / 2, z1 / 2), (2 * x, h, z1), "Deck", "SmoothPlastic", C_WHITE)
    add("DeckhouseFront", (0, DECK + h / 2, z0 / 2 + 0.35), (2 * x - 2.4, h, -z0 - 0.7), "Deck", "SmoothPlastic", C_WHITE)
    add("DeckhouseNose", (0, DECK + h / 2, z0 + 0.35), (2 * x - 5.8, h, 0.7), "Deck", "SmoothPlastic", C_WHITE)
    zf = z0 - 1.1
    add("FurnacePlinth", (0, DECK + 0.55, zf), (6.4, 1.1, 2.2), "Structure", "Metal", C_IRON)
    add("FurnaceJambL", (-2.4, DECK + 2.5, zf), (1.6, 2.8, 2.2), "Structure", "Metal", C_IRON)
    add("FurnaceJambR", (2.4, DECK + 2.5, zf), (1.6, 2.8, 2.2), "Structure", "Metal", C_IRON)
    add("FurnaceLintel", (0, DECK + 5.1, zf), (6.4, 2.4, 2.2), "Structure", "Metal", C_IRON)
    add("FurnaceBack", (0, DECK + 2.5, z0 - 0.3), (3.2, 2.8, 0.6), "Structure", "Metal", C_IRON)
    for line in roof_rail_path():
        for (ax, az), (bx, bz) in zip(line[:-1], line[1:]):
            L = math.hypot(bx - ax, bz - az)
            if L < 0.05:
                continue
            add("RoofRail", ((ax + bx) / 2, top + 1.5, (az + bz) / 2), (0.35, 3.0, L + 0.1), "Rail", "Metal", C_IRON,
                yaw=math.degrees(math.atan2(bx - ax, bz - az)))
    wx, wz0, wz1, wy0, wy1 = WH["x"], WH["z0"], WH["z1"], WH["y0"], WH["y1"]
    hh = wy1 - wy0
    add("WheelhouseFront", (0, (wy0 + wy1) / 2, wz0), (2 * wx + 0.45, hh, 0.45), "Wall", "WoodPlanks", C_WOOD)
    d0, d1 = WH_DOOR
    add("WheelhouseBack", (0, (wy0 + wy1) / 2, wz1), (2 * d0, hh, 0.45), "Wall", "WoodPlanks", C_WOOD)
    for side in (-1, 1):
        add("WheelhouseSide", (side * wx, (wy0 + wy1) / 2, (wz0 + wz1) / 2), (0.45, hh, wz1 - wz0), "Wall", "WoodPlanks", C_WOOD)
        add("WheelhouseBackReturn", (side * (d1 + wx + 0.22) / 2, (wy0 + wy1) / 2, wz1), (wx + 0.22 - d1, hh, 0.45), "Wall", "WoodPlanks", C_WOOD)
        add("WheelhouseLintel", (side * (d0 + d1) / 2, (wy0 + 6.1 + wy1) / 2, wz1), (d1 - d0, wy1 - wy0 - 6.1, 0.45), "Wall", "WoodPlanks", C_WOOD)
    add("WheelhouseRoof", (0, wy1 + 0.25, (wz0 + wz1) / 2 - 0.1), (2 * wx + 1.4, 0.5, wz1 - wz0 + 1.4), "Deck", "WoodPlanks", C_WOOD)
    add("HelmPedestal", (0, wy0 + 1.5, -0.3), (0.9, 3.0, 0.9), "Structure", "Wood", C_WOOD)
    add("Telegraph", (2.6, wy0 + 2.1, -1.0), (0.9, 4.2, 0.9), "Structure", "Metal", C_IRON)
    add("Binnacle", (-2.6, wy0 + 1.7, -1.0), (0.9, 3.4, 0.9), "Structure", "Wood", C_WOOD)
    add("Console", (0, wy0 + 2.2, -1.5), (2 * wx - 0.6, 1.2, 0.8), "Structure", "Wood", C_WOOD)
    add("Funnel", (0, (top + FUNNEL["top"]) / 2, funnel_z((top + FUNNEL["top"]) / 2)), (FUNNEL["top"] - top, 2 * FUNNEL["r"] + 0.3, 2 * FUNNEL["r"] + 0.3),
        "Structure", "SmoothPlastic", C_IRON, shape="Cylinder", roll=90)
    zt, zb = STAIR["z_top"], STAIR["z_bot"]
    add("Stair", (0, (DECK + top) / 2, (zt + zb) / 2), (STAIR["w"], top - DECK, zb - zt), "Stair", "Wood", C_WOOD, cls="WedgePart", yaw=180)
    # Ladders are climb VOLUMES, not collision: a thin non-colliding slab on the rung line. The client's LadderController
    # climbs them (ShipBuilder tags them "Ladder"; the climber faces -X for starboard ladders, +X for port).
    for i, z in enumerate(LADDER_Z):
        b = half_beam(z)
        y0, y1 = -3.6, bulwark_top(z) + 0.3
        for side, tag in ((-1, "Port"), (1, "Starboard")):
            add("Ladder%s%d" % (tag, i + 1), (side * (b + LADDER_STANDOFF), (y0 + y1) / 2, z), (0.3, y1 - y0, 1.8), "Ladder", "Metal", C_IRON)
    add("DeckhouseLadder", (x + 0.45, (DECK + top + 0.6) / 2, DH_LADDER_Z), (0.3, top + 0.6 - DECK, 1.6), "Ladder", "Metal", C_IRON)
    yp = deck_y(SAMSON["z"])
    add("SamsonPost", (0, (yp + SAMSON["top"]) / 2, SAMSON["z"]), (1.1, SAMSON["top"] - yp, 1.1), "Structure", "Metal", C_IRON)
    for (bx, bz) in ((4.6, -27.0), (-4.6, -27.0), (8.2, 29.0), (-8.2, 29.0)):
        add("Bitt", (bx, deck_y(bz) + 0.8, bz), (1.1, 1.6, 2.5), "Structure", "Metal", C_IRON)
    return cs


def anchors():
    a = {}
    wy0 = WH["y0"]
    a["HelmStand"] = dict(pos=(0, wy0 + 3.05, 2.2))
    a["HelmWheel"] = dict(pos=HELM_WHEEL_CENTER)
    a["HelmPrompt"] = dict(pos=HELM_WHEEL_CENTER)  # on the hub: first-person prompts only show when in view
    a["Dashboard"] = dict(pos=(0, wy0 + 1.8, -1.59), yaw=180)
    a["FurnaceMouth"] = dict(pos=(0, DECK + 2.5, DH["z0"] - 1.4))
    a["SmokeOutlet"] = dict(pos=(0, FUNNEL["top"] - 0.4, funnel_z(FUNNEL["top"])))
    a["Whistle"] = dict(pos=(0, 29.2, funnel_z(28.4) - FUNNEL["r"] - 0.35))
    a["EngineRoom"] = dict(pos=(0, DECK + 2.0, 5.0))
    a["Propeller"] = dict(pos=(0, -3.4, 26.8))
    a["SternFoam"] = dict(pos=(0, 0.25, STERN_Z - 1.5))
    a["BowSprayPort"] = dict(pos=(-1.4, 0.3, BOW_Z + 4.5))
    a["BowSprayStarboard"] = dict(pos=(1.4, 0.3, BOW_Z + 4.5))
    a["WakePort"] = dict(pos=(-6.2, 0.08, STERN_Z - 3.0))
    a["WakeStarboard"] = dict(pos=(6.2, 0.08, STERN_Z - 3.0))
    # Bow name: a line of hull-surface frames; the client lays one letter per frame stretch (port is mirrored).
    for k, f in enumerate(name_line()):
        a["NameLine%02d" % (k + 1)] = f
    a["NameStern"] = dict(pos=(0, deck_y(STERN_Z) - 1.0, STERN_Z + 0.08), yaw=180)
    spawns = [(-5, -20), (5, -20), (0, -24), (-6, 28), (6, 28), (0, 30.5)]
    for i, (sx, sz) in enumerate(spawns):
        a["Spawn%d" % (i + 1)] = dict(pos=(sx, deck_y(sz) + 3.0, sz), yaw=0)
    for i, z in enumerate(LADDER_Z):
        b = half_beam(z)
        for side, tag in ((-1, "Port"), (1, "Starboard")):
            a["Ladder%s%dTop" % (tag, i + 1)] = dict(pos=(side * (b - 2.6), deck_y(z) + 3.0, z))
            a["Ladder%s%dBase" % (tag, i + 1)] = dict(pos=(side * (b + 2.4), -0.5, z))
    return a


# ---------------------------------------------------------------------------------------------------------------

def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    render_dir = argv[argv.index("--render") + 1] if "--render" in argv else None

    K.reset_scene()
    materials()
    build_hull()
    prop = build_running_gear()
    build_deckhouse()
    build_furnace()
    build_roof_rails()
    wheel = build_wheelhouse()
    build_funnel()
    build_stair()
    build_fittings()

    prop_obj = K.join(prop, "Propeller_tmp")
    wheel_obj = K.join(wheel, "HelmWheel_tmp")
    for p in wheel_obj.data.polygons:
        p.material_index = 0
    keep = {prop_obj, wheel_obj}
    for o in keep:
        bpy.context.collection.objects.unlink(o)
    pieces = K.finalize(SHIP, [])
    for o in keep:
        bpy.context.collection.objects.link(o)
    prop_obj.name = prop_obj.data.name = SHIP + "__Propeller"
    wheel_obj.name = wheel_obj.data.name = SHIP + "__HelmWheel"
    pieces[prop_obj.name] = prop_obj
    pieces[wheel_obj.name] = wheel_obj
    K.PALETTE["Propeller"] = dict(K.PALETTE["Brass"])
    K.PALETTE["HelmWheel"] = dict(K.PALETTE["WoodDark"])
    TEXTURES["Propeller"] = TEXTURES["Brass"]
    TEXTURES["HelmWheel"] = TEXTURES["WoodDark"]
    bpy.data.materials["Brass"].copy().name = "Propeller"
    bpy.data.materials["WoodDark"].copy().name = "HelmWheel"
    prop_obj.data.materials[0] = bpy.data.materials["Propeller"]
    wheel_obj.data.materials.clear()
    wheel_obj.data.materials.append(bpy.data.materials["HelmWheel"])

    for obj in pieces.values():
        mat = obj.data.materials[0].name
        X.apply_box_uvs(obj, TEXTURES.get(mat, (None, 8))[1])
    attach_textures()

    out_dir = os.path.join(ROOT, "assets", "ships", "steamship")
    os.makedirs(out_dir, exist_ok=True)
    tris = X.write_mesh_luau(pieces, os.path.join(ROOT, "src", "shared", "Ships", "Steamship", "Mesh.luau"), SHIP)
    extra = dict(
        ShipName=SHIP, DeckHeight=DECK, Length=STERN_Z - BOW_Z, Beam=2 * HB, BowZ=BOW_Z, SternZ=STERN_Z,
        BridgeDeckHeight=DH["top"], BoundsSize=(2 * HB + 3, 38.0, STERN_Z - BOW_Z + 2), BoundsCenter=(0, 13.0, (STERN_Z + BOW_Z) / 2),
    )
    X.write_layout_luau(os.path.join(ROOT, "src", "shared", "Ships", "Steamship", "Layout.luau"), SHIP, colliders(), anchors(), [], extra)  # no reserved zones: lash anywhere
    man = X.write_manifest_json(pieces, os.path.join(out_dir, "manifest.json"), dict(ship=SHIP, triangles=tris, textures=TEXTURES))
    X.export_glb(pieces, os.path.join(out_dir, "steamship.glb"))
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out_dir, "steamship.blend"))
    print("[build_steamship] pieces=%d triangles=%d" % (len(pieces), tris))
    for p in man["pieces"]:
        print("  %-28s tris=%5d verts=%5d size=%s" % (p["mesh"], p["triangles"], p["vertices"], [round(s, 2) for s in p["size"]]))

    if render_dir:
        K.setup_render((1280, 800))
        for mat in bpy.data.materials:
            mat.use_backface_culling = True
        w = bpy.data.objects.get("Water")
        if w:
            w.location = V(0, 0.0, 0)
        K.render_views(render_dir, "steamship", target=(0, 11.0, -2.0), dist=92.0, views={
            "ref_angle": (-0.85, 0.22, -0.45),
            "front_3q": (0.75, 0.3, -0.8),
            "side": (1.0, 0.08, 0.0),
            "rear_3q": (-0.8, 0.45, 0.75),
        })


main()
