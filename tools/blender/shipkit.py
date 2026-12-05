"""Dead Sailors Blender ship kit.

Adapted from Boat Rivals tools/blender/shipkit.py (same author). Coordinate convention is unchanged:
Roblox hull space (X starboard, Y up, bow toward -Z), V() maps to Blender (Z up, bow toward +Y).
Changes for Dead Sailors: export_pieces() also writes box-projected UVs, and render water sits at Y 0.
"""
import json
import math
import os

import bmesh
import bpy
from mathutils import Vector


def V(x, y, z):
    """Roblox hull space -> Blender space."""
    return Vector((x, -z, y))


def R(v):
    """Blender space -> Roblox hull space."""
    return (v.x, v.z, -v.y)


def clamp(x, a=0.0, b=1.0):
    return max(a, min(b, x))


def smooth(t):
    t = clamp(t)
    return t * t * (3 - 2 * t)


def lerp(a, b, t):
    return a + (b - a) * t


# Materials ------------------------------------------------------------------------------------------------------

# name -> (rgb 0-255, roughness, metallic, roblox material, roblox reflectance, team-tinted)
PALETTE = {}


def define_material(name, rgb, roughness=0.45, metallic=0.0, roblox="SmoothPlastic", reflectance=0.0, team=False, transparency=0.0):
    # transparency (Nov 24, 2026): the MeshPart's Transparency (in the piece json only when set; gen_manifest.py writes it)
    PALETTE[name] = dict(rgb=rgb, roughness=roughness, metallic=metallic, roblox=roblox, reflectance=reflectance, team=team,
                         transparency=transparency)
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    lin = [pow(c / 255.0, 2.2) for c in rgb]
    bsdf.inputs["Base Color"].default_value = (lin[0], lin[1], lin[2], 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    mat.diffuse_color = (lin[0], lin[1], lin[2], 1.0)
    return mat


# Object helpers -------------------------------------------------------------------------------------------------

def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    PALETTE.clear()


def mesh_object(name, bm, material, smooth_angle=35.0):
    me = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(obj)
    me.materials.append(bpy.data.materials[material])
    set_smooth(obj, smooth_angle)
    return obj


def set_smooth(obj, angle):
    me = obj.data
    for p in me.polygons:
        p.use_smooth = True
    # Mark sharp edges above the angle so corner normals split there (equivalent of "smooth by angle").
    me.validate()
    bm = bmesh.new()
    bm.from_mesh(me)
    lim = math.radians(angle)
    for e in bm.edges:
        if len(e.link_faces) == 2:
            e.smooth = e.calc_face_angle(0.0) < lim
        else:
            e.smooth = True
    bm.to_mesh(me)
    bm.free()


def apply_modifiers(obj):
    bpy.context.view_layer.objects.active = obj
    for m in list(obj.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)


def subdivide(obj, levels=2, smooth_angle=35.0):
    m = obj.modifiers.new("Subd", "SUBSURF")
    m.levels = levels
    m.render_levels = levels
    apply_modifiers(obj)
    set_smooth(obj, smooth_angle)
    return obj


def bevel(obj, width, segments=2, angle=40.0):
    m = obj.modifiers.new("Bevel", "BEVEL")
    m.width = width
    m.segments = segments
    m.limit_method = "ANGLE"
    m.angle_limit = math.radians(angle)
    m.harden_normals = False
    apply_modifiers(obj)
    return obj


def grid_surface(bm, rows, closed_u=False, closed_v=False, flip=False, mats=None):
    """rows: list (along u) of lists (along v) of Blender-space Vectors. Builds quads between neighbours.
    mats(i, j) -> material slot index for the quad starting at row i, column j (optional)."""
    verts = [[bm.verts.new(p) for p in row] for row in rows]
    nu, nv = len(rows), len(rows[0])
    faces = []
    for i in range(nu - (0 if closed_u else 1)):
        a, b = verts[i], verts[(i + 1) % nu]
        for j in range(nv - (0 if closed_v else 1)):
            j2 = (j + 1) % nv
            quad = [a[j], b[j], b[j2], a[j2]]
            if flip:
                quad.reverse()
            # Collapse degenerate quads (pointed bow, crowns) into triangles.
            uniq = []
            for v in quad:
                if all((v.co - u.co).length > 1e-6 for u in uniq):
                    uniq.append(v)
            if len(uniq) < 3:
                continue
            try:
                f = bm.faces.new(uniq)
            except ValueError:
                continue
            if mats:
                f.material_index = mats(i, j)
            faces.append(f)
    return verts, faces


def weld(bm, dist=1e-5):
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=dist)


def ring_cap(bm, ring, center, flip=False):
    """Triangle fan closing a ring of BMVerts around a centre point (Blender space)."""
    c = bm.verts.new(center)
    n = len(ring)
    for k in range(n):
        tri = [c, ring[k], ring[(k + 1) % n]]
        if flip:
            tri.reverse()
        try:
            bm.faces.new(tri)
        except ValueError:
            pass


def tube(name, points, radius, material, sides=10, cap=True):
    """A round tube along Roblox-space points (rails, stanchions, antennas)."""
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = radius
    curve.bevel_resolution = max(1, sides // 4 - 1)
    curve.use_fill_caps = cap
    spline = curve.splines.new("POLY")
    spline.points.add(len(points) - 1)
    for i, p in enumerate(points):
        v = V(*p)
        spline.points[i].co = (v.x, v.y, v.z, 1.0)
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.convert(target="MESH")
    obj = bpy.context.view_layer.objects.active
    obj.select_set(False)
    obj.data.materials.clear()
    obj.data.materials.append(bpy.data.materials[material])
    set_smooth(obj, 50)
    return obj


def cylinder(name, center, axis, radius, length, material, sides=24, bevel_w=0.0):
    """Capped cylinder centred at a Roblox-space point along axis 'x', 'y' or 'z'."""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=sides, radius1=radius, radius2=radius, depth=length)
    obj = mesh_object(name, bm, material, 40)
    rot = {"x": (0, math.pi / 2, 0), "y": (0, 0, 0), "z": (math.pi / 2, 0, 0)}[axis]
    obj.rotation_euler = rot
    obj.location = V(*center)
    bake_transform(obj)
    if bevel_w > 0:
        bevel(obj, bevel_w, 2, 30)
        set_smooth(obj, 40)
    return obj


def box(name, center, size, material, bevel_w=0.04, segments=2):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    obj = mesh_object(name, bm, material, 30)
    # size in Roblox axes -> Blender (x, z, y)
    obj.scale = (size[0], size[2], size[1])
    obj.location = V(*center)
    bake_transform(obj)
    if bevel_w > 0:
        bevel(obj, bevel_w, segments, 30)
        set_smooth(obj, 40)
    return obj


def bake_transform(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    obj.select_set(False)


def loft_rings(name, rings, material_for_band, cap_bottom=False, cap_top=True, top_center=None, bottom_center=None, quad_material=None):
    """Loft stacked closed rings (lists of Roblox-space points, same count). Band k (between ring k and k+1)
    gets material_for_band(k) (a material name). Returns one object per material used."""
    qm = quad_material or (lambda k, j: material_for_band(k))
    mats = []
    for k in range(len(rings) - 1):
        for j in range(len(rings[0])):
            m = qm(k, j)
            if m not in mats:
                mats.append(m)
    bm = bmesh.new()
    rows = [[V(*p) for p in ring] for ring in rings]
    verts, _ = grid_surface(bm, rows, closed_v=True, mats=lambda i, j: mats.index(qm(i, j)))
    if cap_top:
        c = top_center or tuple(sum(p[i] for p in rings[-1]) / len(rings[-1]) for i in range(3))
        n0 = len(bm.faces)
        ring_cap(bm, verts[-1], V(*c), flip=True)
        for f in list(bm.faces)[n0:]:
            f.material_index = mats.index(material_for_band(len(rings) - 2))
    if cap_bottom:
        c = bottom_center or tuple(sum(p[i] for p in rings[0]) / len(rings[0]) for i in range(3))
        n0 = len(bm.faces)
        ring_cap(bm, verts[0], V(*c))
        for f in list(bm.faces)[n0:]:
            f.material_index = mats.index(material_for_band(0))
    weld(bm)
    me = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(obj)
    for m in mats:
        me.materials.append(bpy.data.materials[m])
    fix_normals(obj)
    set_smooth(obj, 35)
    return obj


def fix_normals(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    obj.select_set(False)


# Finalize & export -----------------------------------------------------------------------------------------------

def finalize(prefix, turret_objects, keep_collection=True):
    """Separate every object by material, then join all geometry of one material into a piece object named
    `<prefix>__<Material>`. Turret objects are joined into `<prefix>__Turret` (one material: its first)."""
    scene_objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    turret_set = set(turret_objects)
    body = [o for o in scene_objs if o not in turret_set]
    # Split multi-material objects.
    for o in list(body):
        if len(o.data.materials) > 1:
            bpy.ops.object.select_all(action="DESELECT")
            o.select_set(True)
            bpy.context.view_layer.objects.active = o
            bpy.ops.object.mode_set(mode="EDIT")
            bpy.ops.mesh.select_all(action="SELECT")
            bpy.ops.mesh.separate(type="MATERIAL")
            bpy.ops.object.mode_set(mode="OBJECT")
    body = [o for o in bpy.context.scene.objects if o.type == "MESH" and o not in turret_set]
    groups = {}
    for o in body:
        if len(o.data.polygons) == 0:
            bpy.data.objects.remove(o)
            continue
        groups.setdefault(o.data.materials[0].name, []).append(o)
    pieces = {}
    for mat, objs in groups.items():
        pieces[f"{prefix}__{mat}"] = join(objs, f"{prefix}__{mat}")
    if turret_objects:
        t = join(list(turret_objects), f"{prefix}__Turret")
        pieces[f"{prefix}__Turret"] = t
    return pieces


def join(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.name = name
    obj.data.name = name
    obj.select_set(False)
    # Drop loose vertices/edges left by paint cuts and the material split (importers ignore them; bounds must not).
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bmesh.ops.delete(bm, geom=[e for e in bm.edges if not e.link_faces], context="EDGES")
    bm.to_mesh(obj.data)
    bm.free()
    return obj


def piece_stats(obj):
    me = obj.data
    me.calc_loop_triangles()
    return len(me.loop_triangles)


def export_pieces(pieces, path, turret_pivot):
    """Writes Roblox-space geometry. Each piece is centred on its bounding-box centre (MeshPart pivot);
    `center` is that centre in hull space (turret: relative to the turret pivot)."""
    out = {"version": 1, "pieces": []}
    for name, obj in sorted(pieces.items()):
        me = obj.data
        me.calc_loop_triangles()
        is_turret = name.endswith("__Turret")
        pts = [R(v.co) for v in me.vertices]
        # Bounds from triangle vertices only: loose vertices (left by paint cuts or the material split) are dropped
        # by every importer, which centres the mesh on its triangles' bounds.
        used = {me.loops[li].vertex_index for lt in me.loop_triangles for li in lt.loops}
        lo = [min(pts[k][i] for k in used) for i in range(3)]
        hi = [max(pts[k][i] for k in used) for i in range(3)]
        c = [(lo[i] + hi[i]) / 2 for i in range(3)]
        normals = me.corner_normals
        verts, norms, index, tris = [], [], {}, []
        for lt in me.loop_triangles:
            tri = []
            for li in lt.loops:
                vi = me.loops[li].vertex_index
                n = normals[li].vector
                rn = (round(n.x, 3), round(n.z, 3), round(-n.y, 3))
                key = (vi, rn)
                if key not in index:
                    index[key] = len(verts)
                    p = pts[vi]
                    verts.append([round(p[0] - c[0], 4), round(p[1] - c[1], 4), round(p[2] - c[2], 4)])
                    norms.append(list(rn))
                tri.append(index[key])
            # Blender is CCW front-facing in a right-handed frame; R() is a proper rotation so order is kept.
            tris.append(tri)
        mat = obj.data.materials[0].name
        info = PALETTE[mat]
        center = c
        if is_turret:
            center = [c[0] - turret_pivot[0], c[1] - turret_pivot[1], c[2] - turret_pivot[2]]
        out["pieces"].append({
            "name": name.split("__", 1)[1],
            "mesh": name,
            "material": mat,
            "center": [round(x, 4) for x in center],
            "size": [round(hi[i] - lo[i], 4) for i in range(3)],
            "color": list(info["rgb"]),
            "robloxMaterial": info["roblox"],
            "reflectance": info["reflectance"],
            "team": info["team"],
            **({"transparency": info["transparency"]} if info.get("transparency") else {}),
            "triangles": len(tris),
            "positions": [x for v in verts for x in v],
            "normals": [x for n in norms for x in n],
            "indices": [i for t in tris for i in t],
        })
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        json.dump(out, f, separators=(",", ":"))
    return out


# Rendering --------------------------------------------------------------------------------------------------------

def setup_render(res=(1280, 800), water=True):
    scene = bpy.context.scene
    # Preview the team-tinted pieces in the Blue team colour (the exported colour stays white for runtime tinting).
    for name, info in PALETTE.items():
        if info["team"] and name in bpy.data.materials:
            b = bpy.data.materials[name].node_tree.nodes["Principled BSDF"]
            b.inputs["Base Color"].default_value = (0.02, 0.2, 0.9, 1)
    # Cull back faces like Roblox does, so an inside-out piece shows up in review renders (Agent 51).
    for mat in bpy.data.materials:
        mat.use_backface_culling = True
    try:
        scene.render.engine = "BLENDER_EEVEE"
    except TypeError:
        scene.render.engine = "BLENDER_EEVEE_NEXT"  # Blender 4.2+
    scene.render.resolution_x, scene.render.resolution_y = res
    scene.render.film_transparent = False
    try:
        scene.view_settings.view_transform = "AgX"
        scene.view_settings.look = "AgX - Medium High Contrast"
    except TypeError:
        pass
    world = bpy.data.worlds.new("World")
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    bg = nt.nodes["Background"]
    sky = nt.nodes.new("ShaderNodeTexSky")
    try:
        sky.sky_type = "MULTIPLE_SCATTERING"
    except TypeError:
        try:
            sky.sky_type = "NISHITA"
        except TypeError:
            pass
    try:
        sky.sun_elevation = math.radians(38)
        sky.sun_rotation = math.radians(140)
    except AttributeError:
        pass
    nt.links.new(sky.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = 0.35
    sun = bpy.data.lights.new("Sun", "SUN")
    sun.energy = 3.2
    sun.angle = math.radians(3)
    so = bpy.data.objects.new("Sun", sun)
    so.rotation_euler = (math.radians(50), math.radians(10), math.radians(140))
    bpy.context.collection.objects.link(so)
    fill = bpy.data.lights.new("Fill", "SUN")
    fill.energy = 0.8
    fo = bpy.data.objects.new("Fill", fill)
    fo.rotation_euler = (math.radians(60), 0, math.radians(-60))
    bpy.context.collection.objects.link(fo)
    if water:
        mat = bpy.data.materials.new("Water")
        mat.use_nodes = True
        b = mat.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (0.015, 0.05, 0.085, 1)
        b.inputs["Roughness"].default_value = 0.35
        bm = bmesh.new()
        bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=200)
        me = bpy.data.meshes.new("Water")
        bm.to_mesh(me)
        bm.free()
        wo = bpy.data.objects.new("Water", me)
        wo.location = V(0, -1.3, 0)
        me.materials.append(mat)
        bpy.context.collection.objects.link(wo)


def render_views(out_dir, prefix, target=(0, 0.8, -3.5), dist=40.0, views=None):
    os.makedirs(out_dir, exist_ok=True)
    scene = bpy.context.scene
    cam_data = bpy.data.cameras.new("Cam")
    cam_data.lens = 50
    cam = bpy.data.objects.new("Cam", cam_data)
    bpy.context.collection.objects.link(cam)
    scene.camera = cam
    views = views or {
        "front_3q": (0.75, 0.32, -0.8),   # reference angle: front-starboard quarter, above
        "side": (1.0, 0.04, 0.0),
        "front": (0.0, 0.12, -1.0),
        "top": (0.0, 1.0, 0.001),
        "rear_3q": (0.8, 0.35, 0.75),
        "low_3q": (-0.9, 0.1, -0.55),
    }
    files = []
    t = V(*target)
    for name, d in views.items():
        dv = Vector(d).normalized()
        pos = V(target[0] + dv.x * dist, target[1] + dv.y * dist, target[2] + dv.z * dist)
        cam.location = pos
        direction = t - pos
        cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        path = os.path.join(out_dir, f"{prefix}_{name}.png")
        scene.render.filepath = path
        bpy.ops.render.render(write_still=True)
        files.append(path)
    return files


# Hard-surface plan lofts (Agent 51) --------------------------------------------------------------------------------
# A "plan" is a convex polygon in the (x, z) plane given as corner points (Roblox hull space). Each corner is rounded
# with its own radius (a fillet/bevel) and each edge can be subdivided, so materials (glass panes, mullions, hatches)
# can be assigned per quad. Rings built from the same corner list always have the same vertex count and loft cleanly.

def _area(corners):
    n = len(corners)
    return sum(corners[i][0] * corners[(i + 1) % n][1] - corners[(i + 1) % n][0] * corners[i][1] for i in range(n))


def offset_plan(corners, d):
    """Offsets a convex polygon outward by d (inward when negative), keeping edge directions (mitred)."""
    n = len(corners)
    sgn = 1.0 if _area(corners) > 0 else -1.0
    lines = []
    for i in range(n):
        (x0, z0), (x1, z1) = corners[i], corners[(i + 1) % n]
        ex, ez = x1 - x0, z1 - z0
        ln = math.hypot(ex, ez) or 1.0
        nx, nz = sgn * ez / ln, -sgn * ex / ln  # outward normal
        lines.append(((x0 + nx * d, z0 + nz * d), (ex, ez)))
    out = []
    for i in range(n):
        (p, e), (q, f) = lines[i - 1], lines[i]
        den = e[0] * f[1] - e[1] * f[0]
        if abs(den) < 1e-9:
            out.append(q)
            continue
        t = ((q[0] - p[0]) * f[1] - (q[1] - p[1]) * f[0]) / den
        out.append((p[0] + e[0] * t, p[1] + e[1] * t))
    return out


def plan_ring(corners, radii, y, segs=4, subdiv=None, ys=None):
    """Rounded polygon ring at height y. radii: one per corner (or a number). subdiv: quads per edge (list or int).
    ys: optional function (x, z) -> y. Returns (points, tags); tags[j] describes the quad from point j to j+1:
    ("corner", i) or ("edge", i, s0, s1) with s the position along edge i (corner i -> corner i+1), 0..1."""
    n = len(corners)
    radii = list(radii) if isinstance(radii, (list, tuple)) else [radii] * n
    subdiv = list(subdiv) if isinstance(subdiv, (list, tuple)) else [subdiv or 1] * n
    arcs = []
    for i in range(n):
        p0, p1, p2 = corners[i - 1], corners[i], corners[(i + 1) % n]
        a = (p0[0] - p1[0], p0[1] - p1[1])
        b = (p2[0] - p1[0], p2[1] - p1[1])
        la, lb = math.hypot(*a), math.hypot(*b)
        a, b = (a[0] / la, a[1] / la), (b[0] / lb, b[1] / lb)
        half = math.acos(clamp(a[0] * b[0] + a[1] * b[1], -1, 1)) / 2
        if radii[i] < 1e-6 or half < 1e-4 or half > math.pi / 2 - 1e-4:
            arcs.append([p1])
            continue
        t = min(radii[i] / math.tan(half), 0.45 * min(la, lb))
        r = t * math.tan(half)
        s, e = (p1[0] + a[0] * t, p1[1] + a[1] * t), (p1[0] + b[0] * t, p1[1] + b[1] * t)
        bis = (a[0] + b[0], a[1] + b[1])
        bl = math.hypot(*bis) or 1
        dc = r / math.sin(half)
        c = (p1[0] + bis[0] / bl * dc, p1[1] + bis[1] / bl * dc)
        a0 = math.atan2(s[1] - c[1], s[0] - c[0])
        a1 = math.atan2(e[1] - c[1], e[0] - c[0])
        da = a1 - a0
        while da > math.pi:
            da -= 2 * math.pi
        while da < -math.pi:
            da += 2 * math.pi
        arcs.append([(c[0] + r * math.cos(a0 + da * k / segs), c[1] + r * math.sin(a0 + da * k / segs)) for k in range(segs + 1)])
    pts, tags = [], []
    for i in range(n):
        arc, nxt = arcs[i], arcs[(i + 1) % n]
        for k, p in enumerate(arc):
            pts.append(p)
            tags.append(("corner", i))
        a, b = arc[-1], nxt[0]
        m = max(1, subdiv[i])
        tags[-1] = ("edge", i, 0.0, 1.0 / m)
        for k in range(1, m):
            pts.append((lerp(a[0], b[0], k / m), lerp(a[1], b[1], k / m)))
            tags.append(("edge", i, k / m, (k + 1) / m))
    return [(x, ys(x, z) if ys else y, z) for x, z in pts], tags


def stack(corners_at, radii, levels, segs=4, subdiv=None):
    """levels: list of (y, inset[, corners]). corners_at(y) -> corner list at that height (used when no corners
    are given); inset > 0 shrinks the plan. Returns (rings, tags)."""
    rings, tags = [], None
    for lv in levels:
        y, d = lv[0], lv[1]
        cs = lv[2] if len(lv) > 2 and lv[2] is not None else corners_at(y)
        if d:
            cs = offset_plan(cs, -d)
        ring, tg = plan_ring(cs, radii, y, segs, subdiv)
        rings.append(ring)
        tags = tags or tg
    return rings, tags


def plan_loft(name, rings, tags, mat_fn, cap_top=True, cap_bottom=False, smooth_angle=32, top_center=None):
    """Lofts rings from stack()/plan_ring(). mat_fn(k, tag) -> material for band k's quad with that tag."""
    obj = loft_rings(name, rings, lambda k: mat_fn(k, tags[0]), cap_top=cap_top, cap_bottom=cap_bottom,
                     top_center=top_center, quad_material=lambda k, j: mat_fn(k, tags[j]))
    set_smooth(obj, smooth_angle)
    return obj


def disc(name, center, radius, height, material, sides=32, chamfer=0.03):
    """A short chamfered cylinder standing on Y (hatches, mounts, bases)."""
    cx, cy, cz = center
    rings = []
    for r, y in ((radius, cy), (radius, cy + height - chamfer), (radius - chamfer, cy + height)):
        rings.append([(cx + r * math.cos(2 * math.pi * i / sides), y, cz + r * math.sin(2 * math.pi * i / sides)) for i in range(sides)])
    obj = loft_rings(name, rings, lambda k: material, cap_top=True, cap_bottom=True)
    set_smooth(obj, 40)
    return obj


def sphere(name, center, radius, material, scale=(1, 1, 1), segs=(24, 12)):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs[0], v_segments=segs[1], radius=radius)
    obj = mesh_object(name, bm, material, 60)
    obj.scale = (scale[0], scale[2], scale[1])
    obj.location = V(*center)
    bake_transform(obj)
    return obj


def cap_ngon(bm, ring_verts, material_index=0):
    """Closes a (possibly non-convex) planar ring with a triangulated n-gon (transoms with bulwarks)."""
    uniq = []
    for v in ring_verts:
        if not uniq or (v.co - uniq[-1].co).length > 1e-6:
            uniq.append(v)
    if len(uniq) > 2 and (uniq[0].co - uniq[-1].co).length < 1e-6:
        uniq.pop()
    try:
        f = bm.faces.new(uniq)
    except ValueError:
        return []
    f.material_index = material_index
    return bmesh.ops.triangulate(bm, faces=[f], quad_method="BEAUTY", ngon_method="BEAUTY")["faces"]


def scale_about(objs, center, factor):
    """Uniformly scales mesh objects about a Roblox-space point (vertex data, no object transform)."""
    c = V(*center)
    for o in objs:
        for v in o.data.vertices:
            v.co = c + (v.co - c) * factor


class shifted:
    """Context manager: every mesh object created inside is translated by (dx, dy, dz) in Roblox hull space."""

    def __init__(self, dx, dy, dz):
        self.d = V(dx, dy, dz)

    def __enter__(self):
        self.before = set(bpy.context.scene.objects)
        return self

    def __exit__(self, *exc):
        for o in bpy.context.scene.objects:
            if o not in self.before and o.type == "MESH":
                for v in o.data.vertices:
                    v.co += self.d
        return False


def waterline_paint(obj, only, bands):
    """Repaints faces of the `only` materials by height (Roblox Y) with exact cuts: bands is an ascending list of
    (y_top, material); faces above the last y_top get the last material. Used for antifouling / boot-top / topsides
    so the paint lines stay level however the hull rises at the bow."""
    me = obj.data
    names = [m.name for m in me.materials]
    for _, m in bands:
        if m not in names:
            me.materials.append(bpy.data.materials[m])
            names.append(m)
    bm = bmesh.new()
    bm.from_mesh(me)
    idx = {names.index(n) for n in only if n in names}
    for y, _ in bands[:-1]:
        faces = [f for f in bm.faces if f.material_index in idx]
        geom = list({v for f in faces for v in f.verts}) + list({e for f in faces for e in f.edges}) + faces
        bmesh.ops.bisect_plane(bm, geom=geom, plane_co=V(0, y, 0), plane_no=(0, 0, 1), dist=1e-5)
    for f in bm.faces:
        if f.material_index in idx:
            h = f.calc_center_median().z
            mat = bands[-1][1]
            for y, m in bands:
                if h < y:
                    mat = m
                    break
            f.material_index = names.index(mat)
    bm.to_mesh(me)
    bm.free()
    return obj


def pattern_paint(obj, only, planes, assign):
    """Splinter/camouflage paint with exact edges: cuts faces of the `only` materials along each plane
    ((point, normal) in Roblox hull space), then repaints each such face with assign((x, y, z)) -> material name
    (or None to keep it)."""
    me = obj.data
    names = [m.name for m in me.materials]
    bm = bmesh.new()
    bm.from_mesh(me)
    idx = {names.index(n) for n in only if n in names}
    for p, n in planes:
        faces = [f for f in bm.faces if f.material_index in idx]
        geom = list({v for f in faces for v in f.verts}) + list({e for f in faces for e in f.edges}) + faces
        bmesh.ops.bisect_plane(bm, geom=geom, plane_co=V(*p), plane_no=V(*n), dist=1e-5)
    for f in bm.faces:
        if f.material_index in idx:
            m = assign(R(f.calc_center_median()))
            if m:
                if m not in names:
                    me.materials.append(bpy.data.materials[m])
                    names.append(m)
                f.material_index = names.index(m)
    bm.to_mesh(me)
    bm.free()
    return obj


def loft_hull(name, us, z_of, section, quad_mat, mats, transom_mat, smooth_angle=28):
    """Generic hull loft. section(u) -> starboard half-section [(x, y, tag)] from the keel centreline to the deck
    centreline; rings are mirrored to port. quad_mat(tag_a, tag_b, u) -> material name. The stern ring (u = 0) is
    closed with a triangulated n-gon, so non-convex sections (bulwarks) cap correctly."""
    rings, tags = [], None
    for u in us:
        sec = section(u)
        z = z_of(u)
        star = [(x, y, z) for x, y, _ in sec]
        port = [(-x, y, z) for x, y, _ in reversed(sec[1:-1])]
        rings.append(star + port)
        if tags is None:
            tags = [tg for _, _, tg in sec] + [tg for _, _, tg in reversed(sec[1:-1])]
    nt = len(tags)
    bm = bmesh.new()
    rows = [[V(*p) for p in ring] for ring in rings]
    verts, _ = grid_surface(bm, rows, closed_v=True, flip=True,
                            mats=lambda i, j: mats.index(quad_mat(tags[j], tags[(j + 1) % nt], us[i])))
    cap = cap_ngon(bm, verts[0], mats.index(transom_mat))
    # Agent 53: wind the transom like the hull skin it closes (each shared edge traversed oppositely). The n-gon's
    # winding follows the ring order, which is inward here, so every stern rendered culled (open) in Roblox.
    cap_set = set(cap)
    for f in cap:
        shared = [(l, o) for l in f.loops for o in l.edge.link_loops if o.face not in cap_set]
        if shared:
            l, o = shared[0]
            if o.vert == l.vert:
                bmesh.ops.reverse_faces(bm, faces=cap)
            break
    weld(bm, 1e-4)
    me = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(obj)
    for m in mats:
        me.materials.append(bpy.data.materials[m])
    orient_outward(obj)  # not normals_make_consistent: it can guess wrong on the collapsed stem (Agent 51)
    set_smooth(obj, smooth_angle)
    return obj


def orient_outward(obj):
    """Flips a closed mesh whose signed volume is negative (faces wound inward). Deterministic, unlike
    normals_make_consistent, which can pick the wrong side on non-manifold geometry such as a collapsed stem."""
    me = obj.data
    me.calc_loop_triangles()
    vol = 0.0
    for lt in me.loop_triangles:
        a, b, c = (me.vertices[i].co for i in lt.vertices)
        vol += a.dot(b.cross(c))
    if vol < 0:
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
        bm.to_mesh(me)
        bm.free()
    return vol >= 0
