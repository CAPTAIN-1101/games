#!/usr/bin/env python3
"""NETA KHEL -- procedural low-poly 3D character models (.glb).

Builds the nine fictional parody characters as valid glTF 2.0 binary
files from primitives (spheres, tapered cylinders, tori, boxes, a star
prism) using only the Python standard library.  No external assets, no
real likenesses: every character is an original low-poly figure made of
coloured shapes -- kurta/saree torso, posed cylinder arms, pajama legs,
shoes, simple eyes, and a signature accessory (pagri + garland, mic,
specs + book, hair bun, scarf + cycle wheel, broom, topi + cane, star
sunglasses, chai cup).

Conventions (same for every model):
  * height ~1.8 units, origin at the feet (y = 0 is the ground),
  * facing +Z, +Y up, character's left hand on +X,
  * PBR materials: baseColorFactor only, roughness ~0.7, metallic 0,
  * smooth shading on spheres / cylinders / tori, flat on boxes,
  * node hierarchy: root -> body-part groups -> named part nodes,
    each part node carries a translation and its own mesh,
  * deterministic: no randomness, fixed ordering, byte-identical
    output on every run.

Colours are specified as sRGB hex (as in the design notes) and converted
to linear space for baseColorFactor, as glTF requires, so viewers show
the intended hex colour.

Usage:
    python3 tool/generate_models.py           # write assets/models/*.glb
    python3 tool/generate_models.py --check   # validate existing .glb files
"""

import json
import math
import os
import struct
import sys

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.path.join(SCRIPT_DIR, "..", "assets", "models")

# ---------------------------------------------------------------------------
# Small vector / matrix helpers (tuples, row-major 3x3 matrices)
# ---------------------------------------------------------------------------

def v_add(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def v_sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def v_scale(a, s):
    return (a[0] * s, a[1] * s, a[2] * s)


def v_dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def v_cross(a, b):
    return (a[1] * b[2] - a[2] * b[1],
            a[2] * b[0] - a[0] * b[2],
            a[0] * b[1] - a[1] * b[0])


def v_len(a):
    return math.sqrt(v_dot(a, a))


def v_norm(a):
    n = v_len(a)
    if n == 0.0:
        return (0.0, 1.0, 0.0)
    return (a[0] / n, a[1] / n, a[2] / n)


IDENTITY = ((1.0, 0.0, 0.0), (0.0, 1.0, 0.0), (0.0, 0.0, 1.0))


def m_apply(m, v):
    return (m[0][0] * v[0] + m[0][1] * v[1] + m[0][2] * v[2],
            m[1][0] * v[0] + m[1][1] * v[1] + m[1][2] * v[2],
            m[2][0] * v[0] + m[2][1] * v[1] + m[2][2] * v[2])


def m_mul(a, b):
    return tuple(
        tuple(a[i][0] * b[0][j] + a[i][1] * b[1][j] + a[i][2] * b[2][j]
              for j in range(3))
        for i in range(3))


def m_axis_angle(axis, angle):
    """Rotation matrix for `angle` radians about a unit `axis` (Rodrigues)."""
    x, y, z = axis
    c = math.cos(angle)
    s = math.sin(angle)
    t = 1.0 - c
    return ((t * x * x + c, t * x * y - s * z, t * x * z + s * y),
            (t * x * y + s * z, t * y * y + c, t * y * z - s * x),
            (t * x * z - s * y, t * y * z + s * x, t * z * z + c))


def m_euler(rx=0.0, ry=0.0, rz=0.0):
    """Rotation from Euler angles (radians), applied Z then Y then X."""
    m = IDENTITY
    if rz:
        m = m_mul(m_axis_angle((0.0, 0.0, 1.0), rz), m)
    if ry:
        m = m_mul(m_axis_angle((0.0, 1.0, 0.0), ry), m)
    if rx:
        m = m_mul(m_axis_angle((1.0, 0.0, 0.0), rx), m)
    return m


def m_align_y(direction):
    """Rotation taking +Y onto the given direction (for limb cylinders)."""
    d = v_norm(direction)
    axis = v_cross((0.0, 1.0, 0.0), d)
    s = v_len(axis)
    c = max(-1.0, min(1.0, d[1]))
    if s < 1e-9:
        if c > 0.0:
            return IDENTITY
        return m_axis_angle((1.0, 0.0, 0.0), math.pi)
    return m_axis_angle(v_scale(axis, 1.0 / s), math.acos(c))


def hex_to_linear(hex_color):
    """'#RRGGBB' sRGB -> linear RGBA list for glTF baseColorFactor."""
    h = hex_color.lstrip("#")
    out = []
    for i in (0, 2, 4):
        c = int(h[i:i + 2], 16) / 255.0
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    out.append(1.0)
    return out


# ---------------------------------------------------------------------------
# Primitive geometry.  Each returns (positions, normals, indices) centred on
# the origin, +Y up, outward CCW winding, smooth normals where it matters.
# ---------------------------------------------------------------------------

def geom_sphere(radius, width_seg=16, height_seg=12):
    pos, nor, idx = [], [], []
    pos.append((0.0, radius, 0.0))          # top pole (index 0)
    nor.append((0.0, 1.0, 0.0))
    rings = []
    for i in range(1, height_seg):
        phi = math.pi * i / height_seg      # polar angle from +Y
        y = radius * math.cos(phi)
        r = radius * math.sin(phi)
        ring = []
        for j in range(width_seg):
            theta = 2.0 * math.pi * j / width_seg
            p = (r * math.cos(theta), y, r * math.sin(theta))
            ring.append(len(pos))
            pos.append(p)
            nor.append(v_norm(p))
        rings.append(ring)
    bottom = len(pos)
    pos.append((0.0, -radius, 0.0))
    nor.append((0.0, -1.0, 0.0))

    first = rings[0]
    for j in range(width_seg):
        idx += [0, first[(j + 1) % width_seg], first[j]]
    for i in range(len(rings) - 1):
        upper, lower = rings[i], rings[i + 1]
        for j in range(width_seg):
            j1 = (j + 1) % width_seg
            idx += [upper[j], lower[j1], lower[j]]
            idx += [upper[j], upper[j1], lower[j1]]
    last = rings[-1]
    for j in range(width_seg):
        idx += [bottom, last[j], last[(j + 1) % width_seg]]
    return pos, nor, idx


def geom_frustum(r_top, r_bottom, height, seg=16, cap_top=True, cap_bottom=True):
    """Tapered cylinder along Y, centred on the origin."""
    pos, nor, idx = [], [], []
    hy = height / 2.0
    slope = (r_bottom - r_top) / height if height else 0.0
    rings = []
    for r, y in ((r_bottom, -hy), (r_top, hy)):
        ring = []
        for j in range(seg):
            theta = 2.0 * math.pi * j / seg
            ct, st = math.cos(theta), math.sin(theta)
            ring.append(len(pos))
            pos.append((r * ct, y, r * st))
            nor.append(v_norm((ct, slope, st)))
        rings.append(ring)
    bot, top = rings
    for j in range(seg):
        j1 = (j + 1) % seg
        idx += [bot[j], top[j1], bot[j1]]
        idx += [bot[j], top[j], top[j1]]
    if cap_top:
        centre = len(pos)
        pos.append((0.0, hy, 0.0))
        nor.append((0.0, 1.0, 0.0))
        ring = []
        for j in range(seg):
            theta = 2.0 * math.pi * j / seg
            ring.append(len(pos))
            pos.append((r_top * math.cos(theta), hy, r_top * math.sin(theta)))
            nor.append((0.0, 1.0, 0.0))
        for j in range(seg):
            idx += [centre, ring[(j + 1) % seg], ring[j]]
    if cap_bottom:
        centre = len(pos)
        pos.append((0.0, -hy, 0.0))
        nor.append((0.0, -1.0, 0.0))
        ring = []
        for j in range(seg):
            theta = 2.0 * math.pi * j / seg
            ring.append(len(pos))
            pos.append((r_bottom * math.cos(theta), -hy,
                        r_bottom * math.sin(theta)))
            nor.append((0.0, -1.0, 0.0))
        for j in range(seg):
            idx += [centre, ring[j], ring[(j + 1) % seg]]
    return pos, nor, idx


def geom_box(w, h, d):
    """Axis-aligned box, flat shading (24 vertices)."""
    x, y, z = w / 2.0, h / 2.0, d / 2.0
    faces = [
        ((0.0, 0.0, 1.0), [(-x, -y, z), (x, -y, z), (x, y, z), (-x, y, z)]),
        ((0.0, 0.0, -1.0), [(x, -y, -z), (-x, -y, -z), (-x, y, -z), (x, y, -z)]),
        ((1.0, 0.0, 0.0), [(x, -y, z), (x, -y, -z), (x, y, -z), (x, y, z)]),
        ((-1.0, 0.0, 0.0), [(-x, -y, -z), (-x, -y, z), (-x, y, z), (-x, y, -z)]),
        ((0.0, 1.0, 0.0), [(-x, y, z), (x, y, z), (x, y, -z), (-x, y, -z)]),
        ((0.0, -1.0, 0.0), [(-x, -y, -z), (x, -y, -z), (x, -y, z), (-x, -y, z)]),
    ]
    pos, nor, idx = [], [], []
    for normal, corners in faces:
        base = len(pos)
        pos.extend(corners)
        nor.extend([normal] * 4)
        idx += [base, base + 1, base + 2, base, base + 2, base + 3]
    return pos, nor, idx


def geom_torus(ring_r, tube_r, ring_seg=20, tube_seg=10):
    """Torus whose hole axis is Y (ring lies in the XZ plane)."""
    pos, nor, idx = [], [], []
    for i in range(ring_seg):
        u = 2.0 * math.pi * i / ring_seg
        radial = (math.cos(u), 0.0, math.sin(u))
        centre = v_scale(radial, ring_r)
        for j in range(tube_seg):
            v = 2.0 * math.pi * j / tube_seg
            n = v_add(v_scale(radial, math.cos(v)), (0.0, math.sin(v), 0.0))
            pos.append(v_add(centre, v_scale(n, tube_r)))
            nor.append(n)

    def at(i, j):
        return (i % ring_seg) * tube_seg + (j % tube_seg)

    for i in range(ring_seg):
        for j in range(tube_seg):
            idx += [at(i, j), at(i, j + 1), at(i + 1, j + 1)]
            idx += [at(i, j), at(i + 1, j + 1), at(i + 1, j)]
    return pos, nor, idx


def geom_star_prism(r_outer, r_inner, depth, points=5):
    """Flat star (in the XY plane, one point up) extruded along Z."""
    ring = []
    for k in range(points * 2):
        angle = math.pi / 2.0 + math.pi * k / points
        r = r_outer if k % 2 == 0 else r_inner
        ring.append((r * math.cos(angle), r * math.sin(angle)))
    hz = depth / 2.0
    pos, nor, idx = [], [], []
    # front cap (+Z), fan around a centre vertex
    front_centre = len(pos)
    pos.append((0.0, 0.0, hz))
    nor.append((0.0, 0.0, 1.0))
    front = []
    for x, y in ring:
        front.append(len(pos))
        pos.append((x, y, hz))
        nor.append((0.0, 0.0, 1.0))
    for k in range(len(ring)):
        idx += [front_centre, front[k], front[(k + 1) % len(ring)]]
    # back cap (-Z)
    back_centre = len(pos)
    pos.append((0.0, 0.0, -hz))
    nor.append((0.0, 0.0, -1.0))
    back = []
    for x, y in ring:
        back.append(len(pos))
        pos.append((x, y, -hz))
        nor.append((0.0, 0.0, -1.0))
    for k in range(len(ring)):
        idx += [back_centre, back[(k + 1) % len(ring)], back[k]]
    # sides, flat shaded with their own vertices
    for k in range(len(ring)):
        k1 = (k + 1) % len(ring)
        edge = (ring[k1][0] - ring[k][0], ring[k1][1] - ring[k][1])
        n = v_norm((edge[1], -edge[0], 0.0))
        base = len(pos)
        pos += [(ring[k][0], ring[k][1], hz), (ring[k][0], ring[k][1], -hz),
                (ring[k1][0], ring[k1][1], -hz), (ring[k1][0], ring[k1][1], hz)]
        nor += [n] * 4
        idx += [base, base + 1, base + 2, base, base + 2, base + 3]
    return pos, nor, idx


def transform_geom(geom, scale=(1.0, 1.0, 1.0), rot=IDENTITY, trans=(0.0, 0.0, 0.0)):
    """Apply scale -> rotation -> translation; normals via inverse scale."""
    pos, nor, idx = geom
    new_pos = []
    for p in pos:
        sp = (p[0] * scale[0], p[1] * scale[1], p[2] * scale[2])
        new_pos.append(v_add(m_apply(rot, sp), trans))
    new_nor = []
    for n in nor:
        sn = (n[0] / scale[0], n[1] / scale[1], n[2] / scale[2])
        new_nor.append(v_norm(m_apply(rot, sn)))
    return new_pos, new_nor, list(idx)


# ---------------------------------------------------------------------------
# Model builder: named parts grouped under a root, deduplicated materials
# ---------------------------------------------------------------------------

GROUP_ORDER = ["Torso", "Head", "ArmLeft", "ArmRight",
               "LegLeft", "LegRight", "Accessory"]


class Part(object):
    __slots__ = ("name", "group", "positions", "normals", "indices",
                 "material", "origin")

    def __init__(self, name, group, geom, material, origin):
        self.name = name
        self.group = group
        # geometry is stored relative to the part origin; the glTF node
        # translation carries the origin back into model space.
        self.positions = [v_sub(p, origin) for p in geom[0]]
        self.normals = geom[1]
        self.indices = geom[2]
        self.material = material
        self.origin = origin


class ModelBuilder(object):
    def __init__(self, model_id, display_name):
        self.model_id = model_id
        self.display_name = display_name
        self.parts = []
        self.materials = []          # list of (name, hex, roughness)
        self._material_index = {}

    def material(self, hex_color, roughness=0.7, name=None):
        key = (hex_color.upper(), round(roughness, 3))
        if key not in self._material_index:
            self._material_index[key] = len(self.materials)
            self.materials.append((name or hex_color.upper(),
                                   hex_color.upper(), roughness))
        return self._material_index[key]

    def add(self, name, group, geom, hex_color, roughness=0.7,
            material_name=None, origin=(0.0, 0.0, 0.0)):
        mat = self.material(hex_color, roughness, material_name)
        self.parts.append(Part(name, group, geom, mat, origin))

    # -- convenience wrappers: build a primitive, place it, add as a part --

    def sphere(self, name, group, centre, radius, hex_color, scale=(1, 1, 1),
               rot=IDENTITY, roughness=0.7, material_name=None,
               width_seg=16, height_seg=12):
        geom = transform_geom(geom_sphere(radius, width_seg, height_seg),
                              scale=scale, rot=rot, trans=centre)
        self.add(name, group, geom, hex_color, roughness, material_name, centre)

    def frustum(self, name, group, centre, r_top, r_bottom, height, hex_color,
                scale=(1, 1, 1), rot=IDENTITY, roughness=0.7,
                material_name=None, seg=16):
        geom = transform_geom(geom_frustum(r_top, r_bottom, height, seg),
                              scale=scale, rot=rot, trans=centre)
        self.add(name, group, geom, hex_color, roughness, material_name, centre)

    def box(self, name, group, centre, size, hex_color, rot=IDENTITY,
            roughness=0.7, material_name=None):
        geom = transform_geom(geom_box(*size), rot=rot, trans=centre)
        self.add(name, group, geom, hex_color, roughness, material_name, centre)

    def torus(self, name, group, centre, ring_r, tube_r, hex_color,
              scale=(1, 1, 1), rot=IDENTITY, roughness=0.7,
              material_name=None, ring_seg=20, tube_seg=10):
        geom = transform_geom(geom_torus(ring_r, tube_r, ring_seg, tube_seg),
                              scale=scale, rot=rot, trans=centre)
        self.add(name, group, geom, hex_color, roughness, material_name, centre)

    def star(self, name, group, centre, r_outer, r_inner, depth, hex_color,
             rot=IDENTITY, roughness=0.4, material_name=None):
        geom = transform_geom(geom_star_prism(r_outer, r_inner, depth),
                              rot=rot, trans=centre)
        self.add(name, group, geom, hex_color, roughness, material_name, centre)

    def limb(self, name, group, p_from, p_to, r_from, r_to, hex_color,
             roughness=0.7, material_name=None, seg=14):
        """Tapered cylinder between two points (arms, legs, handles...)."""
        direction = v_sub(p_to, p_from)
        length = v_len(direction)
        mid = v_scale(v_add(p_from, p_to), 0.5)
        geom = transform_geom(
            geom_frustum(r_to, r_from, length, seg),
            rot=m_align_y(direction), trans=mid)
        self.add(name, group, geom, hex_color, roughness, material_name, mid)


# ---------------------------------------------------------------------------
# The eight fictional characters.  Colours/skin tones come from the design
# notes; poses give each figure a slightly different wave/celebrate stance.
# Pose joints are (elbow, hand) per side; left = +X (character faces +Z).
# ---------------------------------------------------------------------------

HAIR = "#241A16"
EYE = "#1A1210"
CREAM = "#F6EEDD"
WHITE = "#F7F9FC"
GOLD = "#D9A441"
BROWN = "#6B4226"

CHARACTERS = [
    dict(
        id="jogi", name="Jogi Ji", primary="#E4572E", accent="#FFC53D",
        skin="#C68642", pajama=CREAM, shoe=BROWN, headwear="pagri",
        beard=WHITE, accessory="garland", build="normal",
        pose={"L": ((0.34, 1.02, 0.10), (0.035, 1.18, 0.27)),   # namaste
              "R": ((-0.34, 1.02, 0.10), (-0.035, 1.18, 0.27))},
        feet=(0.13, 0.13, 0.0, 0.0),
    ),
    dict(
        id="harul", name="Harul Bhaiya", primary="#2E7FC2", accent=WHITE,
        skin="#D9A066", pajama=WHITE, shoe="#3A3A44", headwear="cap",
        beard=None, accessory="mic", build="vest",
        pose={"L": ((0.38, 1.42, 0.02), (0.34, 1.72, 0.06)),    # fist up
              "R": ((-0.36, 1.08, 0.08), (-0.16, 1.42, 0.24))},  # mic to mouth
        feet=(0.14, 0.14, 0.05, 0.0),
    ),
    dict(
        id="mota", name="Mota Bhai", primary="#6C4AB0", accent="#B79CED",
        skin="#B87333", pajama="#3A3A44", shoe="#2A2A32", headwear="hair",
        beard=None, accessory="book", build="stocky", specs="#1A1210",
        pose={"L": ((0.42, 0.98, 0.12), (0.17, 0.90, 0.34)),     # holding book
              "R": ((-0.42, 0.98, 0.12), (-0.17, 0.90, 0.34))},
        feet=(0.16, 0.16, 0.0, 0.0),
    ),
    dict(
        id="didi", name="Didi", primary="#1B7A6B", accent=GOLD,
        skin="#D9A066", pajama=CREAM, shoe="#8A5A2B", headwear="bun",
        beard=None, accessory="jewellery", build="saree",
        pose={"L": ((0.36, 1.40, 0.02), (0.40, 1.70, 0.08)),     # wave
              "R": ((-0.38, 1.02, -0.02), (-0.24, 0.92, 0.10))},  # hand on hip
        feet=(0.09, 0.09, 0.02, 0.0),
    ),
    dict(
        id="cyclewala", name="Cyclewala", primary="#D7263D", accent="#1E9E57",
        skin="#8D5524", pajama=CREAM, shoe=BROWN, headwear="hair",
        beard=None, accessory="wheel", build="normal", scarf="#1E9E57",
        pose={"L": ((0.38, 1.44, 0.0), (0.30, 1.74, 0.05)),      # celebrate
              "R": ((-0.36, 1.00, 0.06), (-0.42, 0.58, 0.08))},  # hand on wheel
        feet=(0.14, 0.14, 0.0, 0.07),
    ),
    dict(
        id="jhaadu", name="Jhaadu Lal", primary="#2FA84F", accent="#FFC53D",
        skin="#C68642", pajama=CREAM, shoe=BROWN, headwear="hair",
        beard=None, accessory="broom", build="normal",
        pose={"L": ((0.36, 1.04, 0.10), (0.10, 1.14, 0.24)),     # grip high
              "R": ((-0.34, 0.98, 0.12), (0.24, 0.84, 0.27))},   # grip low
        feet=(0.15, 0.15, 0.03, 0.0),
    ),
    dict(
        id="anna", name="Anna", primary="#8A7B5C", accent=WHITE,
        skin="#B87333", pajama=CREAM, shoe=BROWN, headwear="topi",
        beard=WHITE, accessory="cane", build="elder", specs="#4A3B28",
        pose={"L": ((0.34, 1.36, 0.02), (0.36, 1.62, 0.08)),     # gentle wave
              "R": ((-0.34, 1.00, 0.04), (-0.33, 0.80, 0.12))},  # cane hand
        feet=(0.12, 0.12, 0.0, 0.0),
    ),
    dict(
        id="thalaiva", name="Thalaiva", primary="#22223B", accent=GOLD,
        skin="#8D5524", pajama="#22223B", shoe="#14141C", headwear="hair",
        beard=None, accessory="star_shades", build="suit",
        pose={"L": ((0.36, 1.02, 0.02), (0.30, 0.82, 0.10)),     # cool, down
              "R": ((-0.34, 1.24, 0.14), (-0.30, 1.30, 0.44))},  # point at crowd
        feet=(0.15, 0.15, 0.08, 0.0),
    ),
    dict(
        id="pradhan", name="Pradhan Ji", primary="#7B1E2B", accent=GOLD,
        skin="#C68642", pajama=WHITE, shoe="#3A2A20", headwear="swept",
        beard=WHITE, accessory="chai", build="vest", specs="#2A2A32",
        kurta="#F3E9D2", sleeve="#F3E9D2",   # cream kurta, maroon jacket
        pose={"L": ((0.36, 1.42, 0.02), (0.38, 1.72, 0.08)),    # wave
              "R": ((-0.36, 1.00, 0.08), (-0.22, 1.02, 0.30))},  # chai cup
        feet=(0.13, 0.13, 0.0, 0.0),
    ),
]


def _shade(hex_color, factor):
    """Multiply an sRGB hex colour by `factor` (for darker/lighter cloth)."""
    h = hex_color.lstrip("#")
    rgb = [max(0, min(255, int(round(int(h[i:i + 2], 16) * factor))))
           for i in (0, 2, 4)]
    return "#%02X%02X%02X" % tuple(rgb)


def build_character(cfg):
    b = ModelBuilder(cfg["id"], cfg["name"])
    primary, accent, skin = cfg["primary"], cfg["accent"], cfg["skin"]
    build = cfg["build"]

    # ---- body proportions -------------------------------------------------
    if build == "stocky":
        torso_rb, torso_rt = 0.31, 0.25
        torso_y0, torso_y1 = 0.72, 1.34
        torso_scale = (1.18, 1.0, 0.88)
        shoulder_x, shoulder_y = 0.28, 1.28
        head_r, head_c = 0.21, (0.0, 1.54, 0.0)
    elif build == "saree":
        torso_rb, torso_rt = 0.335, 0.185
        torso_y0, torso_y1 = 0.22, 1.34
        torso_scale = (1.05, 1.0, 0.82)
        shoulder_x, shoulder_y = 0.21, 1.30
        head_r, head_c = 0.19, (0.0, 1.57, 0.0)
    elif build == "elder":
        torso_rb, torso_rt = 0.25, 0.20
        torso_y0, torso_y1 = 0.74, 1.34
        torso_scale = (1.10, 1.0, 0.80)
        shoulder_x, shoulder_y = 0.23, 1.28
        head_r, head_c = 0.20, (0.0, 1.53, 0.03)   # slight forward stoop
    elif build == "suit":
        torso_rb, torso_rt = 0.24, 0.215
        torso_y0, torso_y1 = 0.76, 1.37
        torso_scale = (1.15, 1.0, 0.80)
        shoulder_x, shoulder_y = 0.25, 1.32
        head_r, head_c = 0.20, (0.0, 1.57, 0.0)
    else:  # normal / vest kurta
        torso_rb, torso_rt = 0.255, 0.205
        torso_y0, torso_y1 = 0.74, 1.36
        torso_scale = (1.12, 1.0, 0.80)
        shoulder_x, shoulder_y = 0.24, 1.30
        head_r, head_c = 0.20, (0.0, 1.56, 0.0)

    torso_h = torso_y1 - torso_y0
    torso_cy = (torso_y0 + torso_y1) / 2.0

    def torso_front_z(y):
        """Approximate +Z surface of the tapered torso at height y."""
        t = (y - torso_y0) / torso_h
        r = torso_rb + (torso_rt - torso_rb) * max(0.0, min(1.0, t))
        return r * torso_scale[2]

    # ---- torso (kurta / saree) ---------------------------------------------
    if build == "vest":
        # kurta underneath (white / cream), vest or Nehru jacket over it
        b.frustum("Kurta", "Torso", (0.0, torso_cy, 0.0), torso_rt, torso_rb,
                  torso_h, cfg.get("kurta", WHITE), scale=torso_scale,
                  material_name="kurta")
        vest_y0, vest_y1 = 1.00, 1.365
        b.frustum("Vest", "Torso", (0.0, (vest_y0 + vest_y1) / 2.0, 0.0),
                  torso_rt + 0.022, 0.258, vest_y1 - vest_y0, primary,
                  scale=torso_scale, material_name="vest")
    else:
        b.frustum("Saree" if build == "saree" else "Kurta", "Torso",
                  (0.0, torso_cy, 0.0), torso_rt, torso_rb, torso_h, primary,
                  scale=torso_scale, material_name="kurta")
    if build == "stocky":
        b.sphere("Belly", "Torso", (0.0, 0.98, 0.07), 0.24, primary,
                 scale=(1.18, 1.02, 0.88), material_name="kurta")
    if build == "saree":
        # diagonal sash across the front + gold hem band
        b.box("SareeSash", "Torso", (-0.02, 1.10, torso_front_z(1.10) + 0.008),
              (0.175, 0.60, 0.03), accent, rot=m_euler(rx=-0.10, rz=0.82),
              material_name="sash")
        b.torus("SareeHem", "Torso", (0.0, torso_y0 + 0.05, 0.0),
                torso_rb - 0.01, 0.022, accent,
                scale=(torso_scale[0], 1.0, torso_scale[2]),
                material_name="sash")
    else:
        # hem band + front placket + buttons
        b.torus("KurtaHem", "Torso", (0.0, torso_y0 + 0.03, 0.0),
                torso_rb - 0.008, 0.020, accent,
                scale=(torso_scale[0], 1.0, torso_scale[2]),
                material_name="accent")
        for i, by in enumerate((1.26, 1.14, 1.02)):
            if build == "vest" and by < 1.05:
                continue
            b.sphere("Button%d" % (i + 1), "Torso",
                     (0.0, by, torso_front_z(by) + 0.012), 0.020, accent,
                     material_name="accent", width_seg=10, height_seg=8)
    if build == "suit":
        # gold pocket square + lapel hints
        b.box("PocketSquare", "Torso",
              (0.13, 1.24, torso_front_z(1.24) + 0.01), (0.07, 0.05, 0.02),
              accent, rot=m_euler(rz=0.2), material_name="accent")
    # collar
    collar_color = accent if build != "vest" else primary
    b.torus("Collar", "Torso", (0.0, torso_y1 - 0.01, 0.0), 0.105, 0.028,
            collar_color, scale=(1.1, 1.0, 0.9), material_name="collar")

    # ---- legs + shoes -------------------------------------------------------
    foot_lx, foot_rx, foot_lz, foot_rz = cfg["feet"]
    for side, sign, fx, fz in (("Left", 1.0, foot_lx, foot_lz),
                               ("Right", -1.0, foot_rx, foot_rz)):
        group = "Leg" + side
        hip = (sign * 0.11, 0.84, 0.0)
        ankle = (sign * fx, 0.13, fz)
        b.limb("Pajama" + side, group, hip, ankle, 0.088, 0.064,
               cfg["pajama"], material_name="pajama")
        shoe_c = (sign * fx, 0.048, fz + 0.045)
        b.box("Shoe" + side, group, shoe_c, (0.13, 0.085, 0.26), cfg["shoe"],
              roughness=0.45 if build == "suit" else 0.7,
              material_name="shoe")
        b.sphere("ShoeToe" + side, group,
                 (sign * fx, 0.045, fz + 0.165), 0.062, cfg["shoe"],
                 scale=(1.05, 0.68, 1.0),
                 roughness=0.45 if build == "suit" else 0.7,
                 material_name="shoe", width_seg=12, height_seg=8)
        b.box("Sole" + side, group, (sign * fx, 0.012, fz + 0.05),
              (0.135, 0.024, 0.29), _shade(cfg["shoe"], 0.55),
              material_name="sole")

    # ---- arms (posed per character) -----------------------------------------
    sleeve = cfg.get("sleeve", primary)
    forearm_color = skin if build != "suit" else primary  # suit: full sleeves
    if build == "saree":
        forearm_color = skin
    hands = {}
    for side, sign in (("Left", 1.0), ("Right", -1.0)):
        group = "Arm" + side
        elbow, hand = cfg["pose"]["L" if side == "Left" else "R"]
        shoulder = (sign * shoulder_x, shoulder_y, 0.0)
        b.sphere("Shoulder" + side, group, shoulder, 0.085, sleeve,
                 material_name="sleeve", width_seg=12, height_seg=10)
        b.limb("UpperArm" + side, group, shoulder, elbow, 0.078, 0.062,
               sleeve, material_name="sleeve")
        b.sphere("Elbow" + side, group, elbow, 0.060, forearm_color,
                 material_name="forearm", width_seg=12, height_seg=10)
        b.limb("Forearm" + side, group, elbow, hand, 0.056, 0.047,
               forearm_color, material_name="forearm")
        b.sphere("Hand" + side, group, hand, 0.062, skin,
                 scale=(0.92, 1.05, 0.92), material_name="skin",
                 width_seg=12, height_seg=10)
        hands[side] = hand

    # ---- neck + head ----------------------------------------------------------
    b.limb("Neck", "Head", (0.0, torso_y1 - 0.04, head_c[2] * 0.4),
           (head_c[0], head_c[1] - head_r + 0.05, head_c[2]),
           0.070, 0.065, skin, material_name="skin")
    b.sphere("Head", "Head", head_c, head_r, skin, scale=(0.96, 1.04, 0.98),
             material_name="skin", width_seg=20, height_seg=14)
    # ears + nose
    for side, sign in (("Left", 1.0), ("Right", -1.0)):
        b.sphere("Ear" + side, "Head",
                 (sign * head_r * 0.95, head_c[1] - 0.01, head_c[2]),
                 0.042, skin, scale=(0.55, 0.85, 0.75), material_name="skin",
                 width_seg=10, height_seg=8)
    b.sphere("Nose", "Head",
             (0.0, head_c[1] - 0.025, head_c[2] + head_r * 0.96), 0.034, skin,
             scale=(0.85, 1.0, 0.9), material_name="skin",
             width_seg=10, height_seg=8)
    eye_y = head_c[1] + 0.025
    eye_z = head_c[2] + head_r * 0.90
    if cfg["accessory"] != "star_shades":   # shades cover the eyes
        for side, sign in (("Left", 1.0), ("Right", -1.0)):
            b.sphere("Eye" + side, "Head", (sign * 0.072, eye_y, eye_z),
                     0.023, EYE, roughness=0.35, material_name="eye",
                     width_seg=10, height_seg=8)
            b.box("Brow" + side, "Head",
                  (sign * 0.074, eye_y + 0.052, eye_z + 0.008),
                  (0.062, 0.014, 0.016), cfg.get("beard") or HAIR,
                  rot=m_euler(rz=-sign * 0.12), material_name="brow")
    if cfg.get("beard"):
        b.sphere("Beard", "Head",
                 (0.0, head_c[1] - 0.115, head_c[2] + 0.070), 0.155,
                 cfg["beard"], scale=(0.98, 0.95, 0.78),
                 material_name="beard")
        b.sphere("Moustache", "Head",
                 (0.0, head_c[1] - 0.072, head_c[2] + head_r * 0.92), 0.045,
                 cfg["beard"], scale=(1.7, 0.55, 0.7), material_name="beard",
                 width_seg=12, height_seg=8)

    # ---- headwear -------------------------------------------------------------
    hw = cfg["headwear"]
    if hw == "pagri":
        b.torus("PagriWrapLow", "Head",
                (0.0, head_c[1] + 0.105, head_c[2] - 0.01), 0.158, 0.056,
                primary, rot=m_euler(rx=0.10), material_name="pagri")
        b.torus("PagriWrapHigh", "Head",
                (0.0, head_c[1] + 0.165, head_c[2] - 0.015), 0.142, 0.050,
                accent, rot=m_euler(rx=-0.06, rz=0.14), material_name="accent")
        b.sphere("PagriTop", "Head",
                 (0.0, head_c[1] + 0.185, head_c[2] - 0.02), 0.148, primary,
                 scale=(1.0, 0.72, 1.0), material_name="pagri")
        b.sphere("PagriJewel", "Head",
                 (0.0, head_c[1] + 0.115, head_c[2] + 0.205), 0.034, GOLD,
                 roughness=0.35, material_name="gold",
                 width_seg=12, height_seg=10)
        b.box("PagriTail", "Head", (0.205, head_c[1] - 0.06, head_c[2] - 0.03),
              (0.075, 0.30, 0.028), accent, rot=m_euler(rz=0.10),
              material_name="accent")
    elif hw == "cap":
        b.sphere("Cap", "Head", (0.0, head_c[1] + 0.075, head_c[2] - 0.015),
                 head_r, WHITE, scale=(1.0, 0.62, 1.0), material_name="cap")
        b.frustum("CapBrim", "Head",
                  (0.0, head_c[1] + 0.062, head_c[2] + 0.185), 0.125, 0.125,
                  0.020, primary, scale=(1.0, 1.0, 1.25),
                  rot=m_euler(rx=-0.14), material_name="cap_brim")
        b.sphere("CapButton", "Head", (0.0, head_c[1] + 0.195, head_c[2] - 0.015),
                 0.028, primary, material_name="cap_brim",
                 width_seg=10, height_seg=8)
    elif hw == "topi":
        b.sphere("Topi", "Head", (0.0, head_c[1] + 0.105, head_c[2] - 0.01),
                 head_r, WHITE, scale=(0.98, 0.55, 0.84), material_name="topi")
        b.sphere("TopiCrown", "Head", (0.0, head_c[1] + 0.145, head_c[2] - 0.01),
                 head_r * 0.82, WHITE, scale=(0.92, 0.48, 0.78),
                 material_name="topi")
    elif hw == "bun":
        b.sphere("Hair", "Head", (0.0, head_c[1] + 0.035, head_c[2] - 0.045),
                 head_r, HAIR, scale=(1.0, 0.98, 1.0), material_name="hair")
        b.sphere("HairBun", "Head", (0.0, head_c[1] + 0.135, head_c[2] - 0.165),
                 0.095, HAIR, material_name="hair")
        for i, (fx, fy, fz, fc) in enumerate((
                (-0.075, 0.16, -0.20, "#E4578A"), (0.0, 0.20, -0.19, "#FFC53D"),
                (0.075, 0.16, -0.20, "#E4578A"))):
            b.sphere("BunFlower%d" % (i + 1), "Head",
                     (fx, head_c[1] + fy, head_c[2] + fz), 0.030, fc,
                     material_name="flower", width_seg=10, height_seg=8)
        b.sphere("Bindi", "Head",
                 (0.0, head_c[1] + 0.058, head_c[2] + head_r * 0.94), 0.016,
                 "#C1272D", roughness=0.4, material_name="bindi",
                 width_seg=10, height_seg=8)
    elif hw == "swept":
        # white swept-back hair: cap plus a side-swept fringe slab
        b.sphere("Hair", "Head", (0.0, head_c[1] + 0.052, head_c[2] - 0.042),
                 head_r, WHITE, scale=(1.0, 0.92, 1.0), material_name="hair")
        b.sphere("HairSweep", "Head",
                 (0.045, head_c[1] + 0.135, head_c[2] + 0.055), head_r * 0.74,
                 WHITE, scale=(1.18, 0.48, 0.92), rot=m_euler(rz=-0.16),
                 material_name="hair")
        for side, sign in (("Left", 1.0), ("Right", -1.0)):
            b.sphere("HairSide" + side, "Head",
                     (sign * head_r * 0.88, head_c[1] + 0.045, head_c[2] - 0.03),
                     0.075, WHITE, scale=(0.55, 1.0, 0.95),
                     material_name="hair", width_seg=12, height_seg=10)
    else:  # plain hair cap
        b.sphere("Hair", "Head", (0.0, head_c[1] + 0.048, head_c[2] - 0.036),
                 head_r * 1.045, HAIR, scale=(1.0, 0.94, 1.02),
                 material_name="hair")

    # ---- specs (mota, anna) ---------------------------------------------------
    if cfg.get("specs"):
        frame = cfg["specs"]
        for side, sign in (("Left", 1.0), ("Right", -1.0)):
            b.torus("SpecRim" + side, "Head",
                    (sign * 0.075, eye_y, eye_z + 0.018), 0.054, 0.0095, frame,
                    rot=m_euler(rx=math.pi / 2.0), roughness=0.4,
                    material_name="specs", ring_seg=18, tube_seg=8)
            b.limb("SpecTemple" + side, "Head",
                   (sign * 0.129, eye_y + 0.008, eye_z + 0.01),
                   (sign * head_r * 0.96, eye_y + 0.012, head_c[2] - 0.01),
                   0.008, 0.008, frame, roughness=0.4,
                   material_name="specs", seg=8)
        b.box("SpecBridge", "Head", (0.0, eye_y + 0.012, eye_z + 0.022),
              (0.055, 0.013, 0.013), frame, roughness=0.4,
              material_name="specs")

    # ---- scarf (cyclewala) ------------------------------------------------------
    if cfg.get("scarf"):
        scarf = cfg["scarf"]
        b.torus("ScarfWrap", "Torso", (0.0, torso_y1 - 0.015, 0.01), 0.125,
                0.042, scarf, scale=(1.08, 1.0, 0.95), material_name="scarf")
        b.torus("ScarfWrapLow", "Torso", (0.0, torso_y1 - 0.075, 0.015), 0.135,
                0.034, _shade(scarf, 0.8), scale=(1.08, 1.0, 0.95),
                material_name="scarf_dark")
        b.box("ScarfTail", "Torso", (0.105, 1.10, torso_front_z(1.10) + 0.03),
              (0.095, 0.36, 0.030), scarf, rot=m_euler(rx=-0.06, rz=0.10),
              material_name="scarf")
        for i in range(3):
            b.box("ScarfFringe%d" % (i + 1), "Torso",
                  (0.082 + i * 0.028, 0.905, torso_front_z(0.92) + 0.045),
                  (0.016, 0.055, 0.014), accent, material_name="accent")

    # ---- signature accessories --------------------------------------------------
    acc = cfg["accessory"]
    if acc == "garland":
        # marigold garland: alternating yellow/orange beads in a U
        beads = 13
        for i in range(beads):
            t = -1.0 + 2.0 * i / (beads - 1)
            sag = 1.0 - t * t
            b.sphere("GarlandBead%02d" % (i + 1), "Accessory",
                     (0.175 * t, 1.315 - 0.335 * sag, 0.115 + 0.115 * sag),
                     0.033, accent if i % 2 == 0 else "#F28C28",
                     material_name="garland", width_seg=10, height_seg=8)
        b.sphere("GarlandPendant", "Accessory", (0.0, 0.945, 0.235), 0.042,
                 "#C1272D", material_name="garland_red",
                 width_seg=12, height_seg=10)
    elif acc == "mic":
        hand = hands["Right"]
        tip = v_add(hand, (-0.02, 0.17, 0.10))
        b.limb("MicHandle", "Accessory", v_add(hand, (0.01, -0.07, -0.03)),
               tip, 0.024, 0.027, "#2A2A32", roughness=0.5,
               material_name="mic", seg=12)
        b.sphere("MicHead", "Accessory", v_add(tip, (-0.008, 0.055, 0.032)),
                 0.058, "#4A4A55", roughness=0.55, material_name="mic_head",
                 width_seg=14, height_seg=10)
        b.torus("MicBand", "Accessory", v_add(tip, (-0.004, 0.018, 0.012)),
                0.042, 0.011, primary, rot=m_euler(rx=0.55),
                material_name="vest", ring_seg=16, tube_seg=8)
    elif acc == "book":
        centre = (0.0, 1.05, 0.335)
        tilt = m_euler(rx=-0.32)
        b.box("BookCover", "Accessory", centre, (0.31, 0.40, 0.045),
              _shade(primary, 0.72), rot=tilt, material_name="book_cover")
        b.box("BookPages", "Accessory",
              v_add(centre, (0.0, -0.014, -0.012)), (0.290, 0.385, 0.034),
              "#FFF8E7", rot=tilt, material_name="book_pages")
        b.box("BookStripe", "Accessory",
              v_add(centre, (0.0, 0.10, 0.027)), (0.20, 0.055, 0.012),
              accent, rot=tilt, material_name="accent")
        b.box("BookStripeLow", "Accessory",
              v_add(centre, (0.0, -0.02, 0.027)), (0.15, 0.035, 0.012),
              accent, rot=tilt, material_name="accent")
    elif acc == "jewellery":
        b.torus("Necklace", "Accessory", (0.0, 1.28, 0.09), 0.12, 0.016,
                GOLD, rot=m_euler(rx=0.92), roughness=0.35,
                material_name="gold")
        b.sphere("NecklacePendant", "Accessory", (0.0, 1.175, 0.188), 0.030,
                 GOLD, roughness=0.35, material_name="gold",
                 width_seg=12, height_seg=10)
        for side, sign in (("Left", 1.0), ("Right", -1.0)):
            b.sphere("Earring" + side, "Accessory",
                     (sign * head_r * 0.97, head_c[1] - 0.085, head_c[2]),
                     0.024, GOLD, roughness=0.35, material_name="gold",
                     width_seg=10, height_seg=8)
            # bangles on both wrists
            elbow, hand = cfg["pose"]["L" if side == "Left" else "R"]
            wrist = v_add(hand, v_scale(v_sub(elbow, hand), 0.16))
            axis = v_norm(v_sub(hand, elbow))
            rot = m_mul(m_align_y(axis), m_euler(rx=0.0))
            b.torus("Bangle" + side, "Accessory", wrist, 0.058, 0.013, GOLD,
                    rot=rot, roughness=0.35, material_name="gold",
                    ring_seg=16, tube_seg=8)
    elif acc == "wheel":
        centre = (-0.42, 0.30, 0.08)
        face_cam = m_euler(rx=math.pi / 2.0)   # torus axis -> Z
        b.torus("CycleTyre", "Accessory", centre, 0.26, 0.028, "#2A2A32",
                rot=face_cam, roughness=0.6, material_name="tyre",
                ring_seg=28, tube_seg=10)
        b.torus("CycleRim", "Accessory", centre, 0.228, 0.011, "#9AA3AD",
                rot=face_cam, roughness=0.45, material_name="rim",
                ring_seg=28, tube_seg=8)
        for i in range(3):
            a = math.pi * i / 3.0 + 0.35
            d = (math.cos(a) * 0.228, math.sin(a) * 0.228, 0.0)
            b.limb("CycleSpoke%d" % (i + 1), "Accessory",
                   v_sub(centre, d), v_add(centre, d), 0.007, 0.007,
                   "#C7CED6", roughness=0.45, material_name="spoke", seg=8)
        b.sphere("CycleHub", "Accessory", centre, 0.038, "#4A4A55",
                 roughness=0.45, material_name="hub",
                 width_seg=12, height_seg=10)
    elif acc == "broom":
        top = (0.0, 1.33, 0.22)
        bottom = (0.335, 0.52, 0.285)
        b.limb("BroomHandle", "Accessory", bottom, top, 0.023, 0.023, BROWN,
               material_name="broom_handle", seg=12)
        b.sphere("BroomKnob", "Accessory", top, 0.032, _shade(BROWN, 0.75),
                 material_name="broom_handle", width_seg=10, height_seg=8)
        # flattened straw head, tilted along the handle
        straw_c = (0.415, 0.30, 0.30)
        tilt = m_euler(rz=0.36, rx=0.06)
        b.frustum("BroomStraw", "Accessory", straw_c, 0.055, 0.165, 0.46,
                  "#D9B45B", scale=(1.0, 1.0, 0.48), rot=tilt,
                  material_name="broom_straw", seg=14)
        b.frustum("BroomBand", "Accessory", (0.355, 0.475, 0.29), 0.068, 0.078,
                  0.07, "#2FA84F", scale=(1.0, 1.0, 0.55), rot=tilt,
                  material_name="kurta", seg=14)
        # gamchha towel over the left shoulder
        b.box("ShoulderTowel", "Accessory",
              (0.215, 1.14, torso_front_z(1.14) + 0.015), (0.085, 0.40, 0.026),
              accent, rot=m_euler(rx=-0.08, rz=-0.06), material_name="accent")
    elif acc == "cane":
        hand = hands["Right"]
        b.limb("Cane", "Accessory", (hand[0] - 0.01, hand[1] + 0.03, hand[2]),
               (-0.40, 0.03, 0.18), 0.020, 0.017, BROWN,
               material_name="cane", seg=12)
        b.sphere("CaneKnob", "Accessory",
                 (hand[0] - 0.012, hand[1] + 0.055, hand[2]), 0.034, GOLD,
                 roughness=0.35, material_name="gold",
                 width_seg=12, height_seg=10)
        b.limb("CaneTip", "Accessory", (-0.398, 0.07, 0.176),
               (-0.40, 0.015, 0.18), 0.019, 0.019, "#2A2A32",
               material_name="cane_tip", seg=10)
    elif acc == "star_shades":
        for side, sign in (("Left", 1.0), ("Right", -1.0)):
            b.star("StarFrame" + side, "Accessory",
                   (sign * 0.084, eye_y + 0.008, eye_z + 0.012),
                   0.088, 0.044, 0.016, GOLD, material_name="gold")
            b.star("StarLens" + side, "Accessory",
                   (sign * 0.084, eye_y + 0.008, eye_z + 0.022),
                   0.074, 0.037, 0.018, "#14141C", roughness=0.3,
                   material_name="shades")
            b.limb("ShadeTemple" + side, "Accessory",
                   (sign * 0.165, eye_y + 0.02, eye_z),
                   (sign * head_r * 0.96, eye_y + 0.025, head_c[2] - 0.01),
                   0.009, 0.009, GOLD, roughness=0.35,
                   material_name="gold", seg=8)
        b.box("ShadeBridge", "Accessory", (0.0, eye_y + 0.025, eye_z + 0.018),
              (0.07, 0.016, 0.016), GOLD, roughness=0.35, material_name="gold")
        # gold chain + pointing finger
        b.torus("GoldChain", "Accessory", (0.0, 1.27, 0.10), 0.135, 0.017,
                GOLD, rot=m_euler(rx=0.92), roughness=0.35,
                material_name="gold")
        hand = hands["Right"]
        b.limb("PointingFinger", "Accessory",
               v_add(hand, (0.0, 0.01, 0.04)), v_add(hand, (0.0, 0.015, 0.16)),
               0.020, 0.016, skin, material_name="skin", seg=10)
    elif acc == "chai":
        # cup + saucer balanced on the right hand, chai surface on top
        hand = hands["Right"]
        base = v_add(hand, (0.0, 0.045, 0.02))
        b.frustum("ChaiSaucer", "Accessory", base, 0.090, 0.055, 0.016,
                  WHITE, roughness=0.4, material_name="cup", seg=18)
        cup_c = v_add(base, (0.0, 0.050, 0.0))
        b.frustum("ChaiCup", "Accessory", cup_c, 0.066, 0.047, 0.085,
                  WHITE, roughness=0.4, material_name="cup", seg=18)
        b.frustum("ChaiSurface", "Accessory", v_add(cup_c, (0.0, 0.039, 0.0)),
                  0.058, 0.058, 0.008, "#B5651D", roughness=0.35,
                  material_name="chai", seg=18)
        b.torus("ChaiCupHandle", "Accessory",
                v_add(cup_c, (-0.072, 0.0, 0.0)), 0.030, 0.009, WHITE,
                rot=m_euler(rz=math.pi / 2.0), roughness=0.4,
                material_name="cup", ring_seg=16, tube_seg=8)
        b.torus("ChaiCupBand", "Accessory", v_add(cup_c, (0.0, 0.018, 0.0)),
                0.061, 0.008, primary, roughness=0.4,
                material_name="jacket", ring_seg=18, tube_seg=8)

    return b


# ---------------------------------------------------------------------------
# glTF 2.0 binary (.glb) writer
# ---------------------------------------------------------------------------

GLB_MAGIC = 0x46546C67        # 'glTF'
GLB_VERSION = 2
CHUNK_JSON = 0x4E4F534A       # 'JSON'
CHUNK_BIN = 0x004E4942        # 'BIN\0'


def _pad4(data, pad_byte):
    return data + pad_byte * ((4 - len(data) % 4) % 4)


def build_glb(builder):
    """Serialise a ModelBuilder to .glb bytes. Returns (bytes, stats)."""
    bin_data = bytearray()
    buffer_views = []
    accessors = []
    meshes = []

    def add_view(raw, target):
        while len(bin_data) % 4:
            bin_data.append(0)
        offset = len(bin_data)
        bin_data.extend(raw)
        buffer_views.append({
            "buffer": 0,
            "byteOffset": offset,
            "byteLength": len(raw),
            "target": target,
        })
        return len(buffer_views) - 1

    total_tris = 0
    total_verts = 0
    for part in builder.parts:
        flat_pos = [c for p in part.positions for c in p]
        flat_nor = [c for n in part.normals for c in n]
        assert max(part.indices) < 65536, "part too large for uint16 indices"
        pos_view = add_view(struct.pack("<%df" % len(flat_pos), *flat_pos),
                            34962)
        nor_view = add_view(struct.pack("<%df" % len(flat_nor), *flat_nor),
                            34962)
        idx_view = add_view(struct.pack("<%dH" % len(part.indices),
                                        *part.indices), 34963)
        mins = [min(p[i] for p in part.positions) for i in range(3)]
        maxs = [max(p[i] for p in part.positions) for i in range(3)]
        pos_acc = len(accessors)
        accessors.append({
            "bufferView": pos_view, "componentType": 5126,  # float
            "count": len(part.positions), "type": "VEC3",
            "min": mins, "max": maxs,
        })
        nor_acc = len(accessors)
        accessors.append({
            "bufferView": nor_view, "componentType": 5126,
            "count": len(part.normals), "type": "VEC3",
        })
        idx_acc = len(accessors)
        accessors.append({
            "bufferView": idx_view, "componentType": 5123,  # uint16
            "count": len(part.indices), "type": "SCALAR",
        })
        meshes.append({
            "name": part.name,
            "primitives": [{
                "attributes": {"POSITION": pos_acc, "NORMAL": nor_acc},
                "indices": idx_acc,
                "material": part.material,
                "mode": 4,  # triangles
            }],
        })
        total_tris += len(part.indices) // 3
        total_verts += len(part.positions)

    # node hierarchy: root -> body-part groups -> part nodes
    groups = [g for g in GROUP_ORDER
              if any(p.group == g for p in builder.parts)]
    nodes = [{"name": builder.display_name, "children": []}]
    group_node = {}
    for group in groups:
        group_node[group] = len(nodes)
        nodes.append({"name": group, "children": []})
        nodes[0]["children"].append(group_node[group])
    for mesh_index, part in enumerate(builder.parts):
        node_index = len(nodes)
        nodes.append({
            "name": part.name,
            "mesh": mesh_index,
            "translation": [round(c, 6) for c in part.origin],
        })
        nodes[group_node[part.group]]["children"].append(node_index)

    materials = []
    for name, hex_color, roughness in builder.materials:
        materials.append({
            "name": name,
            "pbrMetallicRoughness": {
                "baseColorFactor": hex_to_linear(hex_color),
                "metallicFactor": 0.0,
                "roughnessFactor": roughness,
            },
        })

    gltf = {
        "asset": {"version": "2.0",
                  "generator": "NETA KHEL tool/generate_models.py"},
        "scene": 0,
        "scenes": [{"name": builder.display_name, "nodes": [0]}],
        "nodes": nodes,
        "meshes": meshes,
        "materials": materials,
        "accessors": accessors,
        "bufferViews": buffer_views,
        "buffers": [{"byteLength": len(bin_data)}],
    }
    json_chunk = _pad4(json.dumps(gltf, separators=(",", ":")).encode("utf-8"),
                       b" ")
    bin_chunk = _pad4(bytes(bin_data), b"\x00")
    total_length = 12 + 8 + len(json_chunk) + 8 + len(bin_chunk)
    out = bytearray()
    out += struct.pack("<III", GLB_MAGIC, GLB_VERSION, total_length)
    out += struct.pack("<II", len(json_chunk), CHUNK_JSON)
    out += json_chunk
    out += struct.pack("<II", len(bin_chunk), CHUNK_BIN)
    out += bin_chunk
    stats = {"triangles": total_tris, "vertices": total_verts,
             "meshes": len(meshes), "materials": len(materials),
             "nodes": len(nodes)}
    return bytes(out), stats


# ---------------------------------------------------------------------------
# Validator (--check): structural checks on the written .glb files
# ---------------------------------------------------------------------------

_COMPONENT_SIZE = {5120: 1, 5121: 1, 5122: 2, 5123: 2, 5125: 4, 5126: 4}
_TYPE_COMPONENTS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4,
                    "MAT2": 4, "MAT3": 9, "MAT4": 16}
_COMPONENT_FMT = {5123: "H", 5125: "I", 5126: "f"}


def _read_accessor(gltf, bin_data, index):
    acc = gltf["accessors"][index]
    view = gltf["bufferViews"][acc["bufferView"]]
    fmt = _COMPONENT_FMT[acc["componentType"]]
    ncomp = _TYPE_COMPONENTS[acc["type"]]
    start = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
    count = acc["count"] * ncomp
    values = struct.unpack_from("<%d%s" % (count, fmt), bin_data, start)
    return [values[i:i + ncomp] for i in range(0, count, ncomp)]


def check_glb(path):
    """Validate one .glb file. Returns (errors, stats)."""
    errors = []
    with open(path, "rb") as fh:
        data = fh.read()
    stats = {"size": len(data), "triangles": 0, "vertices": 0,
             "meshes": 0, "materials": 0, "nodes": 0, "height": 0.0}

    if len(data) < 20:
        return ["file too small (%d bytes)" % len(data)], stats
    magic, version, length = struct.unpack_from("<III", data, 0)
    if magic != GLB_MAGIC:
        errors.append("bad magic 0x%08X (expected 'glTF')" % magic)
    if version != GLB_VERSION:
        errors.append("bad version %d (expected 2)" % version)
    if length != len(data):
        errors.append("header length %d != file size %d" % (length, len(data)))

    # walk chunks
    chunks = []
    offset = 12
    while offset + 8 <= len(data):
        chunk_len, chunk_type = struct.unpack_from("<II", data, offset)
        if chunk_len % 4:
            errors.append("chunk at %d not 4-byte aligned" % offset)
        if offset + 8 + chunk_len > len(data):
            errors.append("chunk at %d overruns file" % offset)
            break
        chunks.append((chunk_type, data[offset + 8:offset + 8 + chunk_len]))
        offset += 8 + chunk_len
    if offset != len(data):
        errors.append("trailing bytes after last chunk")
    if len(chunks) < 2 or chunks[0][0] != CHUNK_JSON or chunks[1][0] != CHUNK_BIN:
        errors.append("expected JSON chunk then BIN chunk")
        return errors, stats

    try:
        gltf = json.loads(chunks[0][1].decode("utf-8"))
    except Exception as exc:  # noqa: BLE001 - report any parse failure
        return errors + ["JSON chunk does not parse: %s" % exc], stats
    bin_data = chunks[1][1]

    if str(gltf.get("asset", {}).get("version", "")) != "2.0":
        errors.append("asset.version is not 2.0")
    buffers = gltf.get("buffers", [])
    if len(buffers) != 1:
        errors.append("expected exactly 1 buffer, got %d" % len(buffers))
    elif not (0 <= len(bin_data) - buffers[0]["byteLength"] < 4):
        errors.append("BIN chunk length %d vs buffer byteLength %d"
                      % (len(bin_data), buffers[0]["byteLength"]))

    views = gltf.get("bufferViews", [])
    for i, view in enumerate(views):
        if view.get("buffer", 0) != 0:
            errors.append("bufferView %d references buffer %s"
                          % (i, view.get("buffer")))
        end = view.get("byteOffset", 0) + view["byteLength"]
        if end > len(bin_data):
            errors.append("bufferView %d ends at %d, BIN is %d bytes"
                          % (i, end, len(bin_data)))

    accessors = gltf.get("accessors", [])
    for i, acc in enumerate(accessors):
        if acc["bufferView"] >= len(views):
            errors.append("accessor %d bufferView out of range" % i)
            continue
        view = views[acc["bufferView"]]
        need = (acc.get("byteOffset", 0) + acc["count"]
                * _COMPONENT_SIZE[acc["componentType"]]
                * _TYPE_COMPONENTS[acc["type"]])
        if acc["count"] <= 0:
            errors.append("accessor %d has count %d" % (i, acc["count"]))
        if need > view["byteLength"]:
            errors.append("accessor %d needs %d bytes, view has %d"
                          % (i, need, view["byteLength"]))

    meshes = gltf.get("meshes", [])
    materials = gltf.get("materials", [])
    stats["meshes"] = len(meshes)
    stats["materials"] = len(materials)
    mesh_bbox = {}   # mesh index -> (min, max) in local space
    for mi, mesh in enumerate(meshes):
        for prim in mesh.get("primitives", []):
            if prim.get("mode", 4) != 4:
                errors.append("mesh %d mode is not TRIANGLES" % mi)
            if prim.get("material", 0) >= len(materials):
                errors.append("mesh %d material out of range" % mi)
            pos_i = prim["attributes"].get("POSITION")
            nor_i = prim["attributes"].get("NORMAL")
            idx_i = prim.get("indices")
            if pos_i is None or nor_i is None or idx_i is None:
                errors.append("mesh %d missing POSITION/NORMAL/indices" % mi)
                continue
            pos_acc = accessors[pos_i]
            positions = _read_accessor(gltf, bin_data, pos_i)
            normals = _read_accessor(gltf, bin_data, nor_i)
            indices = [v[0] for v in _read_accessor(gltf, bin_data, idx_i)]
            if len(positions) != pos_acc["count"] or not positions:
                errors.append("mesh %d position count mismatch" % mi)
            if len(normals) != len(positions):
                errors.append("mesh %d normal count != position count" % mi)
            if len(indices) % 3:
                errors.append("mesh %d index count not multiple of 3" % mi)
            if indices and max(indices) >= len(positions):
                errors.append("mesh %d index %d >= %d positions"
                              % (mi, max(indices), len(positions)))
            for axis in range(3):
                lo = min(p[axis] for p in positions)
                hi = max(p[axis] for p in positions)
                if abs(lo - pos_acc["min"][axis]) > 1e-5:
                    errors.append("mesh %d min[%d] wrong" % (mi, axis))
                if abs(hi - pos_acc["max"][axis]) > 1e-5:
                    errors.append("mesh %d max[%d] wrong" % (mi, axis))
            for n in normals:
                if abs(math.sqrt(sum(c * c for c in n)) - 1.0) > 0.01:
                    errors.append("mesh %d has a non-unit normal" % mi)
                    break
            # signed volume > 0 confirms outward winding on closed parts
            volume = 0.0
            for t in range(0, len(indices), 3):
                a = positions[indices[t]]
                b = positions[indices[t + 1]]
                c = positions[indices[t + 2]]
                volume += v_dot(a, v_cross(b, c)) / 6.0
            if volume <= 0.0:
                errors.append("mesh %d (%s) signed volume %.6f <= 0"
                              % (mi, mesh.get("name", "?"), volume))
            mesh_bbox[mi] = (pos_acc["min"], pos_acc["max"])
            stats["triangles"] += len(indices) // 3
            stats["vertices"] += len(positions)

    nodes = gltf.get("nodes", [])
    stats["nodes"] = len(nodes)
    scenes = gltf.get("scenes", [])
    if gltf.get("scene", 0) >= len(scenes):
        errors.append("scene index out of range")
        return errors, stats
    roots = scenes[gltf.get("scene", 0)].get("nodes", [])
    for r in roots:
        if r >= len(nodes):
            errors.append("scene root node %d out of range" % r)
    seen = set()
    stack = list(roots)
    bbox_min = [float("inf")] * 3
    bbox_max = [float("-inf")] * 3
    while stack:
        ni = stack.pop()
        if ni in seen:
            errors.append("node %d reached twice (cycle or shared child)" % ni)
            continue
        if ni >= len(nodes):
            errors.append("child node %d out of range" % ni)
            continue
        seen.add(ni)
        node = nodes[ni]
        stack.extend(node.get("children", []))
        if "mesh" in node:
            if node["mesh"] >= len(meshes):
                errors.append("node %d mesh out of range" % ni)
            elif node["mesh"] in mesh_bbox:
                lo, hi = mesh_bbox[node["mesh"]]
                trans = node.get("translation", [0.0, 0.0, 0.0])
                for axis in range(3):
                    bbox_min[axis] = min(bbox_min[axis], lo[axis] + trans[axis])
                    bbox_max[axis] = max(bbox_max[axis], hi[axis] + trans[axis])
    if len(seen) != len(nodes):
        errors.append("%d of %d nodes unreachable from scene"
                      % (len(nodes) - len(seen), len(nodes)))
    if bbox_max[1] > bbox_min[1]:
        stats["height"] = bbox_max[1] - bbox_min[1]
        stats["bbox_min"] = bbox_min
        stats["bbox_max"] = bbox_max
        if not (-0.01 <= bbox_min[1] <= 0.02):
            errors.append("model does not sit on y=0 (min y = %.3f)"
                          % bbox_min[1])
        if not (1.6 <= stats["height"] <= 2.0):
            errors.append("height %.3f outside expected ~1.8 range"
                          % stats["height"])
    return errors, stats


def run_check(paths):
    print("%-14s %9s %7s %7s %6s %5s %6s  %s"
          % ("file", "bytes", "tris", "verts", "meshes", "mats", "height",
             "result"))
    all_ok = True
    for path in paths:
        errors, stats = check_glb(path)
        ok = not errors
        all_ok = all_ok and ok
        print("%-14s %9d %7d %7d %6d %5d %6.3f  %s"
              % (os.path.basename(path), stats["size"], stats["triangles"],
                 stats["vertices"], stats["meshes"], stats["materials"],
                 stats["height"], "PASS" if ok else "FAIL"))
        for err in errors:
            print("    ERROR: %s" % err)
    print("Validation: %s (%d file(s))"
          % ("ALL PASS" if all_ok else "FAILURES FOUND", len(paths)))
    return all_ok


def main(argv):
    check_only = "--check" in argv
    paths = [os.path.join(OUT_DIR, cfg["id"] + ".glb") for cfg in CHARACTERS]
    if not check_only:
        os.makedirs(OUT_DIR, exist_ok=True)
        for cfg in CHARACTERS:
            builder = build_character(cfg)
            data, stats = build_glb(builder)
            path = os.path.join(OUT_DIR, cfg["id"] + ".glb")
            with open(path, "wb") as fh:
                fh.write(data)
            print("wrote %-14s %6d bytes  %5d tris  %3d parts  (%s)"
                  % (cfg["id"] + ".glb", len(data), stats["triangles"],
                     stats["meshes"], cfg["name"]))
        print()
    missing = [p for p in paths if not os.path.exists(p)]
    if missing:
        print("Missing model files: %s" % ", ".join(missing))
        return 1
    return 0 if run_check(paths) else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
