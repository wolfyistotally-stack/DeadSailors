"""Boat Rivals parametric hull, reused by Dead Sailors (Phase 2A derelict vessels).

Copied unchanged from Boat Rivals tools/blender/campaign/build_vessels.py (github.com/wolfyistotally-stack/BoatRivals,
branch feature/on-foot, commit bc717e2): the `Hull` class and `ship_hull()` (the displacement hull Boat Rivals uses for
its cargo vessel, merchant ship and escorts). Boat Rivals itself is not modified. Dead Sailors additions are below the
copied block (`open_top`, `split_by_material`).
"""
import math

import bmesh
import bpy
from mathutils import Vector

import shipkit as K
from shipkit import clamp, lerp, smooth


def frame(n, up=(0.0, 1.0, 0.0)):
    n = Vector(n).normalized()
    u = Vector(up).cross(n)
    if u.length < 1e-6:
        u = Vector((1, 0, 0))
    u.normalize()
    v = n.cross(u).normalized()
    return u, v, n


# ---- copied from Boat Rivals build_vessels.py ---------------------------------------------------------------------
class Hull:
    """Parametric hull: half(u) sheer half-beam, sheer(u) deck-edge height, keel(u); u = 0 at the transom, 1 at the stem
    (half must reach 0 and keel rise to the sheer at u = 1). Optional bulwark bw(u) (an open boat when it is tall)."""

    def __init__(self, z_stern, length, half, sheer, keel, *, chine=(0.9, 0.35), dead=(14, 42), flare=(1.3, 2.4),
                 bow0=0.4, bw=None, bw_th=0.3, crown=0.18, spray=0.0, kscale=1.2, round_bilge=False, top_t=None,
                 mats=None, stripe=None, deck_t=(0.75, 0.45, 0.0)):
        self.zs, self.L = z_stern, length
        self.half, self.sheer, self.keel = half, sheer, keel
        self.chine, self.dead, self.flare, self.bow0 = chine, dead, flare, bow0
        self.has_bw = bw is not None
        self.bw = bw or (lambda u: 0.0)
        self.bw_th, self.crown, self.spray, self.kscale = bw_th, crown, spray, kscale
        self.round = round_bilge
        self.top_t = top_t or [0, 0.12, 0.3, 0.5, 0.7, 0.86, 1.0]
        self.m = {"side": "Hull", "deck": "Deck", "bw": None, "cap": None, "inner": None}
        self.m.update(mats or {})
        self.stripe = stripe  # stripe(t0, u) -> material or None (follows the sheer)
        self.deck_t = deck_t

    def u(self, z):
        return clamp((self.zs - z) / self.L)

    def z(self, u):
        return self.zs - self.L * u

    def k(self, u):
        return min(1.0, self.half(u) / self.kscale)

    def inner(self, u):
        bw = self.bw(u) * self.k(u)
        th = self.bw_th * self.k(u) if self.has_bw else 0.12 * self.k(u)
        return max(self.half(u) - th, 0.0)

    def deck_y(self, x, z):
        u = self.u(z)
        inn = max(self.inner(u), 0.05)
        t = min(abs(x) / inn, 1.0)
        return self.sheer(u) + 0.04 + self.crown * self.k(u) * (1 - t * t)

    def deck_half(self, z):
        return self.inner(self.u(z))

    def gunwale_y(self, z):
        u = self.u(z)
        return self.sheer(u) + self.bw(u) * self.k(u)

    def section(self, u):
        bs, ys, yk = self.half(u), self.sheer(u), self.keel(u)
        k = self.k(u)
        bow = smooth((u - self.bow0) / (1 - self.bow0))
        bc = bs * lerp(self.chine[0], self.chine[1], bow)
        dead = math.radians(lerp(self.dead[0], self.dead[1], bow))
        yc = min(yk + bc * math.tan(dead), ys - 0.3 * k)
        pts = []
        if self.round:
            for t in (0.0, 0.3, 0.6, 0.85):
                pts.append((bc * t, lerp(yk, yc, t) - 0.04 * math.sin(math.pi * t) * k, "bottom"))
            # bilge: quarter round from the bottom into the topsides
            rb = min(0.9 * k, (ys - yc) * 0.4)
            for a in (0.35, 0.7, 1.0):
                ang = a * math.pi / 2
                pts.append((bc + rb * math.sin(ang) * 0.6, yc + rb * (1 - math.cos(ang)), "bottom"))
        else:
            for t in (0.0, 0.33, 0.67, 1.0):
                pts.append((bc * t, lerp(yk, yc, t) - 0.06 * math.sin(math.pi * t) * k, "bottom"))
            if self.spray:
                pts.append((bc + self.spray * k, yc + 0.02 * k, "rail"))
                pts.append((bc + self.spray * k, yc + 0.12 * k, "rail"))
        xr, yr = pts[-1][0], pts[-1][1] + 0.02 * k
        p = lerp(self.flare[0], self.flare[1], bow)
        for t in self.top_t[1:]:
            x = xr + (bs - xr) * t ** p + 0.06 * math.sin(math.pi * t) * k
            pts.append((x, lerp(yr, ys, t), ("top", t)))
        bw = self.bw(u) * k
        if self.has_bw:
            th = self.bw_th * k
            pts.append((bs + 0.02 * bw, ys + bw, "bw"))
            pts.append((bs - th, ys + bw, "cap"))
            pts.append((bs - th, ys + 0.04, "inner"))
            inner = bs - th
        else:
            pts.append((bs - 0.04 * k, ys + 0.06 * k, "edge"))
            inner = bs - 0.12 * k
        inner = max(inner, 0.0)
        for t in self.deck_t:
            pts.append((inner * t, ys + 0.04 + self.crown * k * (1 - t * t), "deck"))
        return pts

    def quad(self, a, b, u):
        ta = a if isinstance(a, str) else a[0]
        tb = b if isinstance(b, str) else b[0]
        pair = {ta, tb}
        if pair == {"top"} and self.stripe:
            m = self.stripe(min(a[1], b[1]), u)
            if m:
                return m
        if pair <= {"bottom", "rail", "top"}:
            return self.m["side"]
        if "cap" in pair and ("bw" in pair):
            return self.m["cap"] or self.m["bw"] or self.m["side"]
        if pair == {"bw", "top"} or pair == {"bw"}:
            return self.m["bw"] or self.m["side"]
        if "inner" in pair and "cap" in pair:
            return self.m["inner"] or self.m["bw"] or self.m["side"]
        if "edge" in pair and "top" in pair:
            return self.m["edge"] if "edge" in self.m and self.m["edge"] else self.m["side"]
        return self.m["deck"]

    def build(self, name, n=40, paint=None, smooth_angle=30, transom=None):
        us = [0.5 - 0.5 * math.cos(math.pi * i / n) for i in range(n + 1)]
        mats = []
        for m in list(self.m.values()) + [transom or self.m["side"]]:
            if m and m not in mats:
                mats.append(m)
        if self.stripe:
            for u in us:
                for t in self.top_t:
                    m = self.stripe(t, u)
                    if m and m not in mats:
                        mats.append(m)
        hull = K.loft_hull(name, us, self.z, self.section, self.quad, mats, transom or self.m["side"], smooth_angle)
        if paint:
            K.waterline_paint(hull, paint[0], paint[1])
            K.set_smooth(hull, smooth_angle)
        return hull

    def side_x(self, z, y):
        """Half-breadth of the outer topside at height y (station at z)."""
        sec = self.section(self.u(z))
        pts = [(x, yy) for x, yy, tg in sec if not isinstance(tg, str) or tg in ("bottom", "rail", "bw")]
        best = pts[-1][0]
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            if min(y0, y1) <= y <= max(y0, y1) and abs(y1 - y0) > 1e-6:
                best = lerp(x0, x1, (y - y0) / (y1 - y0))
        return best

    def side_frame(self, z, y, side=1, lift=0.03):
        """(point, (u, v, n)) on the starboard (side 1) or port topside at (z, y), for decals: n points out."""
        x = self.side_x(z, y)
        xa, xb = self.side_x(z - 0.5, y), self.side_x(z + 0.5, y)
        x_up = self.side_x(z, y + 0.3)
        t = Vector((side * (xb - xa), 0.0, 1.0)).normalized()
        s = Vector((side * (x_up - x), 0.3, 0.0)).normalized()
        n = s.cross(t).normalized()
        if n.x * side < 0:
            n = -n
        p = Vector((side * x, y, z)) + n * lift
        return tuple(p), frame(n, s)


def ship_hull(zs, length, half_max, sheer_aft, sheer_bow, draft, *, bow_start=0.55, stern_fill=0.86, stem=0.18,
              sheer_pow=2.0, stem_pow=1.6, entry=1.8, **kw):
    """Displacement hull: parallel midbody, fine entry from bow_start, raked stem over the last `stem` of the length,
    a cruiser stern lifting the keel at the transom."""
    def half(u):
        if u < 0.12:
            return half_max * lerp(stern_fill, 1.0, smooth(u / 0.12))
        if u < bow_start:
            return half_max
        s = (u - bow_start) / (1 - bow_start)
        return half_max * max(1 - s ** entry, 0.0) ** 0.85

    def sheer(u):
        return sheer_aft + (sheer_bow - sheer_aft) * u ** sheer_pow

    def keel(u):
        if u < 0.1:
            return lerp(-draft * 0.35, -draft, smooth(u / 0.1))
        s = clamp((u - (1 - stem)) / stem)
        return -draft + (sheer(1.0) - 0.1 + draft) * s ** stem_pow

    opts = dict(chine=(0.8, 0.3), dead=(5, 38), flare=(1.2, 2.4), bow0=0.5, round_bilge=True, crown=0.3, kscale=2.0, bw_th=0.35)
    opts.update(kw)
    return Hull(zs, length, half, sheer, keel, **opts)

# ---- end of the copied block ----------------------------------------------------------------------------------------


def open_top(obj, deck_material):
    """Deletes the deck faces (the quads the loft closes across the beam), leaving an open-top shell: Dead Sailors
    builds decks, hatches and holds from parts on top of the hull lines."""
    me = obj.data
    names = [m.name for m in me.materials]
    if deck_material not in names:
        return obj
    idx = names.index(deck_material)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index == idx], context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(me)
    bm.free()
    return obj
