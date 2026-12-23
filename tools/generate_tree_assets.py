#!/usr/bin/env python3
"""Generate original, matched-detail tree meshes for KASARGI."""
from __future__ import annotations

import json
import math
from pathlib import Path

import generate_kasargi_assets as building_assets

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "assets/kasargi-trees"


def cylinder(builder, part, material, center, bottom_radius, top_radius, height, segments=8):
    cx, cy, cz = center
    for index in range(segments):
        a0 = math.tau * index / segments
        a1 = math.tau * (index + 1) / segments
        p0 = (cx + math.cos(a0) * bottom_radius, cy, cz + math.sin(a0) * bottom_radius)
        p1 = (cx + math.cos(a1) * bottom_radius, cy, cz + math.sin(a1) * bottom_radius)
        p2 = (cx + math.cos(a1) * top_radius, cy + height, cz + math.sin(a1) * top_radius)
        p3 = (cx + math.cos(a0) * top_radius, cy + height, cz + math.sin(a0) * top_radius)
        normal = ((math.cos(a0) + math.cos(a1)) * 0.5, 0.0, (math.sin(a0) + math.sin(a1)) * 0.5)
        length = math.sqrt(sum(value * value for value in normal)) or 1.0
        builder.quad(part, material, [p0, p1, p2, p3], tuple(value / length for value in normal))
    if bottom_radius > 0.001:
        for index in range(segments):
            a0 = math.tau * index / segments
            a1 = math.tau * (index + 1) / segments
            builder.triangle(part, material, [(cx, cy, cz), (cx + math.cos(a1) * bottom_radius, cy, cz + math.sin(a1) * bottom_radius), (cx + math.cos(a0) * bottom_radius, cy, cz + math.sin(a0) * bottom_radius)], (0, -1, 0))
    if top_radius > 0.001:
        for index in range(segments):
            a0 = math.tau * index / segments
            a1 = math.tau * (index + 1) / segments
            builder.triangle(part, material, [(cx, cy + height, cz), (cx + math.cos(a0) * top_radius, cy + height, cz + math.sin(a0) * top_radius), (cx + math.cos(a1) * top_radius, cy + height, cz + math.sin(a1) * top_radius)], (0, 1, 0))


def ellipsoid(builder, part, material, center, radii, segments=10, rings=5):
    cx, cy, cz = center
    rx, ry, rz = radii
    grid = []
    for ring in range(rings + 1):
        phi = -math.pi * 0.5 + math.pi * ring / rings
        row = []
        for segment in range(segments):
            theta = math.tau * segment / segments
            row.append((cx + rx * math.cos(phi) * math.cos(theta), cy + ry * math.sin(phi), cz + rz * math.cos(phi) * math.sin(theta)))
        grid.append(row)
    for ring in range(rings):
        for segment in range(segments):
            next_segment = (segment + 1) % segments
            a = grid[ring][segment]
            b = grid[ring][next_segment]
            c = grid[ring + 1][next_segment]
            d = grid[ring + 1][segment]
            if ring == 0:
                builder.triangle(part, material, [a, c, d])
            elif ring == rings - 1:
                builder.triangle(part, material, [a, b, c])
            else:
                builder.quad(part, material, [a, b, c, d])


def build_tree(kind, lod):
    builder = building_assets.MeshBuilder()
    segments = 10
    trunk_segments = 6 if lod else 10
    rings = 2 if lod else 4
    if kind == "pine":
        cylinder(builder, "Trunk", "TreeBark", (0, 0, 0), 0.24, 0.12, 4.2, trunk_segments)
        for y, radius, height in ((2.0, 2.5, 3.8), (4.0, 2.0, 3.5), (5.8, 1.35, 3.0)):
            cylinder(builder, "Crown", "PineNeedles", (0, y, 0), radius, 0.0, height, segments)
    else:
        bark = "BirchBark" if kind == "birch" else "TreeBark"
        cylinder(builder, "Trunk", bark, (0, 0, 0), 0.22, 0.11, 4.0 if kind == "birch" else 3.6, trunk_segments)
        if kind == "birch":
            crowns = (((-0.8, 5.0, 0.2), (1.35, 1.8, 1.25)), ((0.8, 5.5, -0.2), (1.45, 2.0, 1.35)), ((0.0, 6.7, 0.0), (1.25, 1.55, 1.25)))
            leaf_material = "BirchLeaves"
        else:
            crowns = (((-1.0, 4.7, 0.3), (1.75, 1.9, 1.55)), ((1.0, 5.1, -0.25), (1.85, 2.1, 1.65)), ((0.0, 6.4, 0.0), (1.8, 2.0, 1.7)))
            leaf_material = "Broadleaf"
        for center, radii in crowns:
            ellipsoid(builder, "Crown", leaf_material, center, radii, segments, rings)
    positions = [position for part in builder.parts.values() for bucket in part.values() for position in bucket["positions"]]
    minimum = [min(position[axis] for position in positions) for axis in range(3)]
    maximum = [max(position[axis] for position in positions) for axis in range(3)]
    return builder, [maximum[axis] - minimum[axis] for axis in range(3)]


def main():
    OUTPUT.mkdir(parents=True, exist_ok=True)
    building_assets.OUTPUT = OUTPUT
    building_assets.MATERIALS.update({
        "TreeBark": {"color": [0.25, 0.15, 0.08, 1.0], "roughness": 0.94},
        "BirchBark": {"color": [0.78, 0.80, 0.72, 1.0], "roughness": 0.88},
        "Broadleaf": {"color": [0.16, 0.40, 0.14, 1.0], "roughness": 0.9},
        "PineNeedles": {"color": [0.08, 0.27, 0.16, 1.0], "roughness": 0.92},
        "BirchLeaves": {"color": [0.30, 0.48, 0.18, 1.0], "roughness": 0.9},
    })
    manifest = {"assets": [], "license": "Original procedural tree assets created for KASARGI; CC0 1.0"}
    for kind in ("broadleaf", "pine", "birch"):
        for lod in (False, True):
            name = kind + ("_lod" if lod else "_detail")
            builder, native_size = build_tree(kind, lod)
            entry = building_assets.make_glb(builder, name, {"width": native_size[0], "height": native_size[1], "depth": native_size[2]})
            entry["file"] = "res://assets/kasargi-trees/" + name + ".glb"
            entry["lod_for"] = kind
            manifest["assets"].append(entry)
    (OUTPUT / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    (OUTPUT / "README.md").write_text("# Original KASARGI tree assets\n\nGenerated by `tools/generate_tree_assets.py`. Broadleaf, pine and birch detail/LOD pairs share silhouettes and materials; LOD meshes use fewer segments rather than unrelated primitive proxies. CC0 1.0.\n", encoding="utf-8")
    (OUTPUT / "LICENSE.txt").write_text("Original procedural tree assets created for KASARGI.\nCC0 1.0 Universal: https://creativecommons.org/publicdomain/zero/1.0/\n", encoding="utf-8")
    print(json.dumps({"trees": len(manifest["assets"]), "output": str(OUTPUT)}))


if __name__ == "__main__":
    main()
