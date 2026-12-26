#!/usr/bin/env python3
"""Split a whole-tank Meshy AI GLB into hull / turret / barrel GLBs for Overmatch.

The texture is NOT changed: every part keeps the original UVs and shares one material that
the game builds from the texture files this script writes (albedo for team blue, a hue-swapped
albedo for team red, ORM and normal map at 1024 px; 2048 copies go to --keep2048 if given).

How the split works (all numbers in the SOURCE GLB's own units and axes, read them off the
--preview picture):
  1. Turret: faces inside the turret column (x <= turret_x_max, |z| <= turret_z_half) are cut
     by the plane y = ring_y. Triangles that cross the plane are split exactly (positions,
     UVs and normals interpolated), so both parts end on a clean flat line. Everything above
     goes to the turret, the rest stays on the hull.
  2. Barrel: turret faces in the gun column (|z| <= gun_z_half, y >= gun_y_min) are cut by the
     plane x = gun_cut_x (the mantlet front); everything in front of it pitches with the gun.
  3. Seams: dark caps close every cut (a turret-ring plate on the hull deck, the turret floor,
     the gun-port plate on the turret face and the back of the barrel) so no holes show when
     the turret turns or the gun pitches. The caps sample a dark texel of the same texture.
  4. Axes: the output is Godot tank space: +Y up, -Z forward (the barrel end), ground at y = 0,
     the hull centred on x/z. hull.glb origin = hull centre on the ground, turret.glb origin =
     turret-ring centre (at ring height), barrel.glb origin = the trunnion (gun pivot).
     Output stays in model units: TankData.model_scale sizes it in game.

Prints the TankData values to paste into data/tanks/<id>.tres.

Usage:
  python3 tools/split_tank_glb.py SRC.glb OUT_DIR --forward=-x --ring-y=0.03 \
      --turret-x-max=0.58 --turret-z-half=0.30 --gun-cut-x=-0.27 --gun-z-half=0.13 \
      --gun-y-min=0.035 [--ring-x=X] [--team-red=swap|keep] [--trunnion-back=0.05]
      [--preview=split.png] [--keep2048=DIR]

Needs: pip install trimesh numpy scipy pillow (matplotlib for --preview).
"""
import argparse
import colorsys
import json
import os

import numpy as np
import trimesh
from PIL import Image
from scipy.spatial import ConvexHull


def rot_to_godot(forward: str) -> np.ndarray:
    """3x3 rotation taking the source forward axis to -Z (Y stays up)."""
    f = {"-x": np.array([-1, 0, 0]), "+x": np.array([1, 0, 0]), "x": np.array([1, 0, 0]),
         "-z": np.array([0, 0, -1]), "+z": np.array([0, 0, 1]), "z": np.array([0, 0, 1])}[forward]
    # Rotation about Y mapping f -> (0,0,-1).
    ang = np.arctan2(f[0], f[2]) - np.arctan2(0, -1)
    c, s = np.cos(-ang), np.sin(-ang)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


class Soup:
    """Vertex soup with per-vertex position / normal / uv, so cuts can add vertices."""

    def __init__(self, v, n, uv):
        self.v = [np.asarray(v, float)]
        self.n = [np.asarray(n, float)]
        self.uv = [np.asarray(uv, float)]
        self.count = len(v)

    def add(self, p, n, uv):
        self.v.append(p[None])
        self.n.append((n / max(np.linalg.norm(n), 1e-9))[None])
        self.uv.append(uv[None])
        self.count += 1
        return self.count - 1

    def arrays(self):
        return np.vstack(self.v), np.vstack(self.n), np.vstack(self.uv)


def cut_faces(soup, faces, plane_p, plane_n):
    """Split faces by a plane. Returns (front_faces, back_faces, cut_vertex_ids)."""
    V, N, UV = soup.arrays()
    d = (V - plane_p) @ plane_n
    front, back, cut_ids = [], [], []
    edge_cache = {}

    def mid(a, b):
        key = (min(a, b), max(a, b))
        if key in edge_cache:
            return edge_cache[key]
        t = d[a] / (d[a] - d[b])
        i = soup.add(V[a] + (V[b] - V[a]) * t, N[a] + (N[b] - N[a]) * t, UV[a] + (UV[b] - UV[a]) * t)
        edge_cache[key] = i
        cut_ids.append(i)
        return i

    for f in faces:
        s = [d[i] for i in f]
        if all(x >= -1e-9 for x in s):
            front.append(f)
            continue
        if all(x <= 1e-9 for x in s):
            back.append(f)
            continue
        # One vertex alone on one side: rotate so it is f[0].
        pos = [x > 0 for x in s]
        lone = 0
        for k in range(3):
            if pos[k] != pos[(k + 1) % 3] and pos[k] != pos[(k + 2) % 3]:
                lone = k
        a, b, c = f[lone], f[(lone + 1) % 3], f[(lone + 2) % 3]
        ab, ac = mid(a, b), mid(a, c)
        tri_lone = [a, ab, ac]
        quad = [[ab, b, c], [ab, c, ac]]
        if pos[lone]:
            front.append(tri_lone)
            back.extend(quad)
        else:
            back.append(tri_lone)
            front.extend(quad)
    return front, back, cut_ids


def cap(soup, ids, plane_p, plane_n, uv, axis_u, axis_v, inset=0.98, push=0.0):
    """Convex cap over the cut vertices, facing plane_n. Returns new faces."""
    V, _, _ = soup.arrays()
    P = V[ids]
    if len(P) < 3:
        return []
    pts = np.stack([P @ axis_u, P @ axis_v], 1)
    hull = ConvexHull(pts)
    ring = pts[hull.vertices]
    centre = ring.mean(0)
    ring = centre + (ring - centre) * inset
    off = plane_p @ plane_n + push
    base = plane_n * off
    def to3(q):
        return base + axis_u * q[0] + axis_v * q[1] - plane_n * ((axis_u * q[0] + axis_v * q[1]) @ plane_n)
    c = soup.add(to3(centre), plane_n, uv)
    rim = [soup.add(to3(q), plane_n, uv) for q in ring]
    faces = []
    for i in range(len(rim)):
        tri = [c, rim[i], rim[(i + 1) % len(rim)]]
        # Wind so the face normal points along plane_n (glTF is counter-clockwise front).
        V2, _, _ = soup.arrays()
        nrm = np.cross(V2[tri[1]] - V2[tri[0]], V2[tri[2]] - V2[tri[0]])
        if nrm @ plane_n < 0:
            tri = [tri[0], tri[2], tri[1]]
        faces.append(tri)
    return faces


def dark_uv(img: Image.Image) -> np.ndarray:
    """UV of the centre of the darkest flat 32 px block (for the seam caps)."""
    a = np.asarray(img.convert("L").resize((256, 256)), float)
    best, best_uv = 1e9, (0.5, 0.5)
    for y in range(2, 252, 4):
        for x in range(2, 252, 4):
            blk = a[y - 2:y + 2, x - 2:x + 2]
            score = blk.mean() + blk.std() * 3
            if 12 < blk.mean() and score < best:
                best, best_uv = score, ((x + 0.5) / 256, 1 - (y + 0.5) / 256)
    return np.array(best_uv)


def red_variant(img: Image.Image) -> Image.Image:
    """Team red: blue / cyan paint turned red-orange, everything else untouched."""
    a = np.asarray(img.convert("RGB"), float) / 255.0
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    mx, mn = a.max(-1), a.min(-1)
    sat = np.where(mx > 1e-6, (mx - mn) / np.maximum(mx, 1e-6), 0)
    # hue in degrees
    h = np.zeros_like(mx)
    dlt = np.maximum(mx - mn, 1e-6)
    h = np.where(mx == r, (60 * ((g - b) / dlt) + 360) % 360, h)
    h = np.where(mx == g, 60 * ((b - r) / dlt) + 120, h)
    h = np.where(mx == b, 60 * ((r - g) / dlt) + 240, h)
    blue = (h > 170) & (h < 260) & (sat > 0.25)
    # weight soft edges by saturation so the swap has no hard fringe
    w = np.clip((sat - 0.25) / 0.2, 0, 1) * blue
    v = mx
    # target: red (hue 358) for the paint, orange (hue 18) for the cyan lights
    nh = np.where(h < 200, 18.0, 358.0) / 360.0
    out = a.copy()
    import numpy as _np
    hs = _np.vectorize(lambda hh, ss, vv: colorsys.hsv_to_rgb(hh, ss, vv), otypes=[float, float, float])
    idx = w > 0
    rr, gg, bb = hs(nh[idx], np.minimum(sat[idx] * 1.05, 1), np.minimum(v[idx] * 1.08, 1))
    new = np.stack([rr, gg, bb], -1)
    out[idx] = out[idx] * (1 - w[idx, None]) + new * w[idx, None]
    return Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8))


def export(path, V, N, UV, faces):
    faces = np.asarray(faces, int)
    used = np.unique(faces)
    remap = -np.ones(len(V), int)
    remap[used] = np.arange(len(used))
    mat = trimesh.visual.material.PBRMaterial(name="tank", baseColorFactor=[255, 255, 255, 255])
    m = trimesh.Trimesh(vertices=V[used], faces=remap[faces], vertex_normals=N[used],
                        visual=trimesh.visual.TextureVisuals(uv=UV[used], material=mat), process=False)
    m.export(path, include_normals=True)
    return m


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("src")
    ap.add_argument("out")
    ap.add_argument("--forward", default="-x")
    ap.add_argument("--ring-y", type=float, required=True)
    ap.add_argument("--turret-x-max", type=float, default=9e9, help="turret column ends here (source x, toward the rear when forward is -x)")
    ap.add_argument("--turret-z-half", type=float, required=True)
    ap.add_argument("--gun-cut-x", type=float, default=None)
    ap.add_argument("--gun-z-half", type=float, default=0.13)
    ap.add_argument("--gun-y-min", type=float, default=None)
    ap.add_argument("--ring-x", type=float, default=None, help="turret turn centre on the forward axis (source units); default the middle of the ring cut outline")
    ap.add_argument("--trunnion-back", type=float, default=0.05, help="pivot this far behind the gun cut")
    ap.add_argument("--team-red", choices=["swap", "keep"], default="swap",
                    help="swap: write albedo_red.jpg (blue paint hue-swapped to red, for team-painted tanks like "
                         "Strongarm); keep: the tank's own paint on both teams (team shows in the light strips), "
                         "no albedo_red.jpg, leave model_albedo_red empty")
    ap.add_argument("--tex", type=int, default=1024)
    ap.add_argument("--preview", default="")
    ap.add_argument("--keep2048", default="")
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)

    scene = trimesh.load(a.src, process=False)
    geo = scene.to_geometry() if hasattr(scene, "to_geometry") else scene.dump(concatenate=True)
    if isinstance(scene, trimesh.Scene) and len(scene.geometry) == 1:
        name = list(scene.geometry)[0]
        node = scene.graph.nodes_geometry[0]
        T, _ = scene.graph[node]
        geo = scene.geometry[name].copy()
        geo.apply_transform(T)
    mat = geo.visual.material
    V0 = np.asarray(geo.vertices, float)
    N0 = np.asarray(geo.vertex_normals, float)
    UV0 = np.asarray(geo.visual.uv, float)
    F0 = np.asarray(geo.faces, int)
    soup = Soup(V0, N0, UV0)
    cuv = dark_uv(mat.baseColorTexture)

    # Source-axis helpers: forward axis along x (or z).
    fwd_axis = 0 if "x" in a.forward else 2
    side_axis = 2 if fwd_axis == 0 else 0
    C = V0[F0].mean(1)
    in_col = (C[:, fwd_axis] <= a.turret_x_max) & (np.abs(C[:, side_axis]) <= a.turret_z_half)
    # Gun faces wholly in front of the mantlet cut (barrel, muzzle brake, a gun housing) skip the
    # ring cut: a barrel or housing that dips below the ring plane must not leave slivers on the hull.
    pre_gun = np.zeros(len(F0), bool)
    if a.gun_cut_x is not None:
        gy0 = a.gun_y_min if a.gun_y_min is not None else a.ring_y
        sgn = -1.0 if a.forward.startswith("-") else 1.0
        ahead = (V0[F0][:, :, fwd_axis] - a.gun_cut_x) * sgn
        pre_gun = (ahead.min(1) >= 0) & (np.abs(C[:, side_axis]) <= a.gun_z_half) & (C[:, 1] >= gy0)
    col_faces = [list(f) for f in F0[in_col & ~pre_gun]]
    other = [list(f) for f in F0[~in_col & ~pre_gun]]
    turret_f, hull_low, ring_ids = cut_faces(soup, col_faces, np.array([0, a.ring_y, 0.0]), np.array([0, 1.0, 0]))
    turret_f += [list(f) for f in F0[pre_gun]]
    hull_f = other + hull_low

    barrel_f = []
    if a.gun_cut_x is not None:
        V, _, _ = soup.arrays()
        TC = np.array([V[f].mean(0) for f in turret_f])
        gy = a.gun_y_min if a.gun_y_min is not None else a.ring_y
        in_gun = (np.abs(TC[:, side_axis]) <= a.gun_z_half) & (TC[:, 1] >= gy)
        gun_faces = [f for f, k in zip(turret_f, in_gun) if k]
        rest = [f for f, k in zip(turret_f, in_gun) if not k]
        pn = np.zeros(3)
        pn[fwd_axis] = -1.0 if a.forward.startswith("-") else 1.0  # points toward the muzzle
        pp = np.zeros(3)
        pp[fwd_axis] = a.gun_cut_x
        barrel_f, back, gun_ids = cut_faces(soup, gun_faces, pp, pn)
        turret_f = rest + back

    V, N, UV = soup.arrays()
    ex = np.zeros(3); ex[side_axis] = 1.0
    ef = np.zeros(3); ef[fwd_axis] = 1.0
    eyv = np.array([0, 1.0, 0])
    ring_p = np.array([0, a.ring_y, 0])
    # Turret ring centre = centre of the cut outline.
    ring_pts = V[ring_ids]
    ring_c = np.array([(ring_pts[:, 0].min() + ring_pts[:, 0].max()) / 2, a.ring_y,
                       (ring_pts[:, 2].min() + ring_pts[:, 2].max()) / 2])
    ring_c[side_axis] = 0.0
    if a.ring_x is not None:
        # The turret's turn centre on the forward axis (default: middle of the cut outline). Long
        # turrets with a rear bustle turn about a point ahead of their middle; set it so the model
        # ring lands on TankData.turret_offset_z and the hull stays centred on the hitbox.
        ring_c[fwd_axis] = a.ring_x
    hull_f += cap(soup, ring_ids, ring_p, eyv, cuv, ef, ex, inset=1.0, push=-0.004)   # hull deck plate (slightly under)
    turret_f += cap(soup, ring_ids, ring_p, -eyv, cuv, ef, ex, inset=0.97, push=-0.001)  # turret floor
    trunnion = None
    muzzle_len = None
    if a.gun_cut_x is not None and len(gun_ids) >= 3:
        Vg = soup.arrays()[0][gun_ids]
        gp = np.zeros(3); gp[fwd_axis] = a.gun_cut_x
        barrel_f += cap(soup, gun_ids, gp, -pn, cuv, ex, eyv, inset=1.0, push=0.0)          # back of the gun
        turret_f += cap(soup, gun_ids, gp, pn, cuv, ex, eyv, inset=0.96, push=-0.003)       # gun port plate
        # Trunnion: on the barrel axis, a little behind the cut.
        Vb = soup.arrays()[0][np.unique(np.asarray(barrel_f))]
        tip = Vb[:, fwd_axis].min() if a.forward.startswith("-") else Vb[:, fwd_axis].max()
        near_tip = Vb[np.abs(Vb[:, fwd_axis] - tip) < 0.03]
        axis_y = near_tip[:, 1].mean()
        trunnion = np.zeros(3)
        trunnion[fwd_axis] = a.gun_cut_x - pn[fwd_axis] * a.trunnion_back
        trunnion[1] = axis_y
        muzzle_len = abs(tip - trunnion[fwd_axis])

    V, N, UV = soup.arrays()
    R = rot_to_godot(a.forward)
    Vg = V @ R.T
    Ng = N @ R.T
    hull_ids = np.unique(np.asarray(hull_f))
    ground = Vg[:, 1].min()
    hb_min, hb_max = Vg[hull_ids].min(0), Vg[hull_ids].max(0)
    centre = np.array([(hb_min[0] + hb_max[0]) / 2, ground, (hb_min[2] + hb_max[2]) / 2])
    ring_g = ring_c @ R.T - centre
    Vh = Vg - centre
    export(os.path.join(a.out, "hull.glb"), Vh, Ng, UV, hull_f)
    export(os.path.join(a.out, "turret.glb"), Vh - ring_g, Ng, UV, turret_f)
    info = {
        "model_scale_hint_len": float(hb_max[2] - hb_min[2]),
        "model_hull_size": [float(x) for x in (hb_max - hb_min)],
        "model_turret_ring": [round(float(x), 4) for x in ring_g],
        "ring_source": [round(float(x), 4) for x in ring_c],
        "tris": {"hull": len(hull_f), "turret": len(turret_f), "barrel": len(barrel_f)},
    }
    if barrel_f:
        tr_g = trunnion @ R.T - centre
        export(os.path.join(a.out, "barrel.glb"), Vh - tr_g, Ng, UV, barrel_f)
        info["model_trunnion"] = [round(float(x), 4) for x in (tr_g - ring_g)]
        info["model_muzzle"] = round(float(muzzle_len), 4)

    # Textures: 1024 px for the game, team-red variant, optional 2048 originals.
    sz = (a.tex, a.tex)
    alb = mat.baseColorTexture.convert("RGB")
    alb.resize(sz, Image.LANCZOS).save(os.path.join(a.out, "albedo_blue.jpg"), quality=88)
    if a.team_red == "swap":
        red_variant(alb.resize(sz, Image.LANCZOS)).save(os.path.join(a.out, "albedo_red.jpg"), quality=88)
    if mat.metallicRoughnessTexture is not None:
        mat.metallicRoughnessTexture.convert("RGB").resize(sz, Image.LANCZOS).save(os.path.join(a.out, "orm.jpg"), quality=90)
    if mat.normalTexture is not None:
        mat.normalTexture.convert("RGB").resize(sz, Image.LANCZOS).save(os.path.join(a.out, "normal.png"), optimize=True)
    if a.keep2048:
        os.makedirs(a.keep2048, exist_ok=True)
        alb.save(os.path.join(a.keep2048, "albedo_blue_2048.jpg"), quality=92)
        if a.team_red == "swap":
            red_variant(alb).save(os.path.join(a.keep2048, "albedo_red_2048.jpg"), quality=92)
        if mat.metallicRoughnessTexture is not None:
            mat.metallicRoughnessTexture.save(os.path.join(a.keep2048, "orm_2048.png"))
        if mat.normalTexture is not None:
            mat.normalTexture.save(os.path.join(a.keep2048, "normal_2048.png"))
    with open(os.path.join(a.out, "split_info.json"), "w") as fh:
        json.dump(info, fh, indent=1)
    print(json.dumps(info, indent=1))

    if a.preview:
        preview(a.preview, Vh, UV, alb, {"hull": hull_f, "turret": turret_f, "barrel": barrel_f}, ring_g,
                info.get("model_trunnion"))


def preview(path, V, UV, alb, parts, ring_g, trun):
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    from matplotlib.collections import PolyCollection
    img = np.asarray(alb.resize((512, 512))) / 255.0
    fig, axs = plt.subplots(1, 2, figsize=(20, 8))
    lift = {"hull": 0.0, "turret": 0.35, "barrel": 0.55}
    for ax, view in zip(axs, ["side", "iso"]):
        polys, cols, depth = [], [], []
        for name, f in parts.items():
            if not f:
                continue
            f = np.asarray(f)
            T = V[f].copy()
            T[:, :, 1] += lift[name]
            uvc = UV[f].mean(1)
            px = (np.clip(uvc[:, 0] % 1, 0, 1) * 511).astype(int)
            py = ((1 - np.clip(uvc[:, 1] % 1, 0, 1)) * 511).astype(int)
            col = img[py, px]
            nrm = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0])
            nrm /= np.maximum(np.linalg.norm(nrm, axis=1, keepdims=True), 1e-9)
            if view == "side":
                P = T[:, :, [2, 1]] * [-1, 1]
                dep = T[:, :, 0].mean(1)
                light = 0.55 + 0.45 * np.abs(nrm @ np.array([0.5, 0.6, 0.3]))
            else:
                yaw, pitch = np.radians(35), np.radians(25)
                Ry = np.array([[np.cos(yaw), 0, np.sin(yaw)], [0, 1, 0], [-np.sin(yaw), 0, np.cos(yaw)]])
                Rx = np.array([[1, 0, 0], [0, np.cos(pitch), -np.sin(pitch)], [0, np.sin(pitch), np.cos(pitch)]])
                Q = T @ (Rx @ Ry).T
                P = Q[:, :, [0, 1]]
                dep = -Q[:, :, 2].mean(1)
                light = 0.55 + 0.45 * np.abs(nrm @ np.array([0.5, 0.6, 0.3]))
            polys.append(P); cols.append(col * light[:, None]); depth.append(dep)
        P = np.concatenate(polys); Cc = np.concatenate(cols); D = np.concatenate(depth)
        o = np.argsort(D)
        ax.add_collection(PolyCollection(P[o], facecolors=np.clip(Cc[o], 0, 1), edgecolors="none"))
        ax.set_xlim(-1.2, 1.2); ax.set_ylim(-0.2, 1.6); ax.set_aspect("equal"); ax.set_facecolor((0.75, 0.78, 0.82))
        ax.set_title(f"{view}: hull / turret (+0.35) / barrel (+0.55) lifted apart")
    plt.tight_layout()
    plt.savefig(path, dpi=80)


if __name__ == "__main__":
    main()
