#!/usr/bin/env python3
import json
import math
import struct
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "assets" / "kasargi-original"

VARIANTS = {
    "house_a": {"width": 10.0, "depth": 8.0, "height": 6.0, "floors": 2, "roof": "gable", "balconies": False, "wall": [0.72, 0.55, 0.38, 1.0]},
    "house_b": {"width": 12.0, "depth": 9.0, "height": 7.0, "floors": 2, "roof": "gable", "balconies": True, "wall": [0.62, 0.68, 0.72, 1.0]},
    "apartment": {"width": 14.0, "depth": 10.0, "height": 12.0, "floors": 4, "roof": "flat", "balconies": True, "wall": [0.76, 0.72, 0.62, 1.0]},
    "tower": {"width": 12.0, "depth": 12.0, "height": 24.0, "floors": 8, "roof": "flat", "balconies": True, "wall": [0.48, 0.60, 0.72, 1.0]},
    "panel_a": {"width": 22.0, "depth": 11.0, "height": 30.0, "floors": 10, "roof": "flat", "balconies": True, "wall": [0.66, 0.68, 0.66, 1.0]},
    "panel_b": {"width": 18.0, "depth": 10.0, "height": 27.0, "floors": 9, "roof": "flat", "balconies": True, "wall": [0.72, 0.62, 0.52, 1.0]},
    "panel_c": {"width": 26.0, "depth": 12.0, "height": 33.0, "floors": 11, "roof": "flat", "balconies": True, "wall": [0.58, 0.64, 0.68, 1.0]},
    "house_c": {"width": 11.0, "depth": 10.0, "height": 8.5, "floors": 3, "roof": "gable", "balconies": True, "wall": [0.78, 0.46, 0.32, 1.0]},
    "house_d": {"width": 16.0, "depth": 9.0, "height": 9.0, "floors": 3, "roof": "flat", "balconies": True, "wall": [0.58, 0.66, 0.72, 1.0]},
    "cottage": {"width": 13.0, "depth": 10.0, "height": 5.5, "floors": 1, "roof": "gable", "balconies": False, "wall": [0.82, 0.76, 0.62, 1.0]},
    "villa": {"width": 14.0, "depth": 11.0, "height": 5.0, "floors": 1, "roof": "gable", "balconies": False, "wall": [0.82, 0.72, 0.56, 1.0]},
    "shop": {"width": 12.0, "depth": 9.0, "height": 5.0, "floors": 1, "roof": "flat", "balconies": False, "wall": [0.68, 0.74, 0.66, 1.0]},
}

MATERIALS = {
    "Trim": {"color": [0.88, 0.86, 0.78, 1.0], "roughness": 0.72},
    "Roof": {"color": [0.20, 0.25, 0.29, 1.0], "roughness": 0.82},
    "Glass": {"color": [0.30, 0.62, 0.78, 0.28], "roughness": 0.16, "metallic": 0.05, "alpha": True},
    "Door": {"color": [0.24, 0.16, 0.11, 1.0], "roughness": 0.78},
    "Railing": {"color": [0.16, 0.20, 0.23, 1.0], "roughness": 0.55, "metallic": 0.35},
    "InteriorWall": {"color": [0.82, 0.72, 0.58, 1.0], "roughness": 0.9},
    "InteriorFloor": {"color": [0.38, 0.27, 0.18, 1.0], "roughness": 0.86},
    "InteriorWood": {"color": [0.42, 0.25, 0.13, 1.0], "roughness": 0.76},
    "InteriorFabric": {"color": [0.24, 0.46, 0.50, 1.0], "roughness": 0.92},
    "Accent": {"color": [0.74, 0.38, 0.16, 1.0], "roughness": 0.72},
}


def add(a, b):
    return tuple(x + y for x, y in zip(a, b))


def sub(a, b):
    return tuple(x - y for x, y in zip(a, b))


def mul(a, scalar):
    return tuple(x * scalar for x in a)


def dot(a, b):
    return sum(x * y for x, y in zip(a, b))


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def normalize(a):
    length = math.sqrt(dot(a, a))
    return mul(a, 1.0 / length) if length > 0.000001 else (0.0, 1.0, 0.0)


class MeshBuilder:
    def __init__(self):
        self.parts = {}

    def bucket(self, part, material):
        return self.parts.setdefault(part, {}).setdefault(material, {"positions": [], "normals": [], "indices": []})

    def quad(self, part, material, vertices, normal=None):
        if normal is None:
            normal = normalize(cross(sub(vertices[1], vertices[0]), sub(vertices[2], vertices[0])))
        bucket = self.bucket(part, material)
        base = len(bucket["positions"])
        bucket["positions"].extend(vertices)
        bucket["normals"].extend([normal] * 4)
        bucket["indices"].extend([base, base + 1, base + 2, base, base + 2, base + 3])

    def triangle(self, part, material, vertices, normal=None):
        if normal is None:
            normal = normalize(cross(sub(vertices[1], vertices[0]), sub(vertices[2], vertices[0])))
        bucket = self.bucket(part, material)
        base = len(bucket["positions"])
        bucket["positions"].extend(vertices)
        bucket["normals"].extend([normal] * 3)
        bucket["indices"].extend([base, base + 1, base + 2])

    def box(self, part, material, center, size):
        x, y, z = center
        dx, dy, dz = (value * 0.5 for value in size)
        x0, x1 = x - dx, x + dx
        y0, y1 = y - dy, y + dy
        z0, z1 = z - dz, z + dz
        self.quad(part, material, [(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)], (0, 0, 1))
        self.quad(part, material, [(x1, y0, z0), (x0, y0, z0), (x0, y1, z0), (x1, y1, z0)], (0, 0, -1))
        self.quad(part, material, [(x1, y0, z1), (x1, y0, z0), (x1, y1, z0), (x1, y1, z1)], (1, 0, 0))
        self.quad(part, material, [(x0, y0, z0), (x0, y0, z1), (x0, y1, z1), (x0, y1, z0)], (-1, 0, 0))
        self.quad(part, material, [(x0, y1, z1), (x1, y1, z1), (x1, y1, z0), (x0, y1, z0)], (0, 1, 0))
        self.quad(part, material, [(x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1)], (0, -1, 0))

    def gable_roof(self, width, depth, base_y, top_y):
        x0, x1 = -width * 0.5, width * 0.5
        z0, z1 = -depth * 0.5, depth * 0.5
        self.quad("Roof", "Roof", [(x0, base_y, z1), (x1, base_y, z1), (x1, top_y, 0), (x0, top_y, 0)])
        self.quad("Roof", "Roof", [(x1, base_y, z0), (x0, base_y, z0), (x0, top_y, 0), (x1, top_y, 0)])
        self.triangle("Roof", "Roof", [(x0, base_y, z0), (x0, base_y, z1), (x0, top_y, 0)])
        self.triangle("Roof", "Roof", [(x1, base_y, z1), (x1, base_y, z0), (x1, top_y, 0)])


def opening_cells(min_u, max_u, min_y, max_y, openings):
    us = {min_u, max_u}
    ys = {min_y, max_y}
    for center, width, bottom, top in openings:
        us.update((max(min_u, center - width * 0.5), min(max_u, center + width * 0.5)))
        ys.update((max(min_y, bottom), min(max_y, top)))
    us = sorted(us)
    ys = sorted(ys)
    for u0, u1 in zip(us, us[1:]):
        for y0, y1 in zip(ys, ys[1:]):
            if u1 - u0 < 0.001 or y1 - y0 < 0.001:
                continue
            u = (u0 + u1) * 0.5
            y = (y0 + y1) * 0.5
            inside = any(abs(u - center) < width * 0.5 - 0.001 and bottom < y < top for center, width, bottom, top in openings)
            if not inside:
                yield u0, u1, y0, y1


def add_facade(builder, axis, fixed, min_u, max_u, height, openings, thickness, exterior_sign, wall_material):
    for u0, u1, y0, y1 in opening_cells(min_u, max_u, 0.0, height, openings):
        u = (u0 + u1) * 0.5
        y = (y0 + y1) * 0.5
        if axis == "x":
            builder.box("Structure", wall_material, (u, y, fixed), (u1 - u0, y1 - y0, thickness))
        else:
            builder.box("Structure", wall_material, (fixed, y, u), (thickness, y1 - y0, u1 - u0))
    for center, width, bottom, top in openings:
        is_door = bottom <= 0.01
        recess = fixed - exterior_sign * (thickness * 0.5 + 0.07)
        if axis == "x":
            if is_door:
                builder.box("Details", "Door", (center, (bottom + top) * 0.5, recess), (width - 0.12, top - bottom - 0.08, 0.09))
            else:
                builder.box("Glass", "Glass", (center, (bottom + top) * 0.5, recess), (width - 0.12, top - bottom - 0.12, 0.055))
            frame_z = fixed - exterior_sign * (thickness * 0.5 + 0.025)
            builder.box("Details", "Trim", (center, bottom + 0.04, frame_z), (width + 0.16, 0.08, 0.10))
            builder.box("Details", "Trim", (center, top - 0.04, frame_z), (width + 0.16, 0.08, 0.10))
            builder.box("Details", "Trim", (center - width * 0.5, (bottom + top) * 0.5, frame_z), (0.08, top - bottom, 0.10))
            builder.box("Details", "Trim", (center + width * 0.5, (bottom + top) * 0.5, frame_z), (0.08, top - bottom, 0.10))
        else:
            if not is_door:
                builder.box("Glass", "Glass", (recess, (bottom + top) * 0.5, center), (0.055, top - bottom - 0.12, width - 0.12))
            frame_x = fixed - exterior_sign * (thickness * 0.5 + 0.025)
            builder.box("Details", "Trim", (frame_x, bottom + 0.04, center), (0.10, 0.08, width + 0.16))
            builder.box("Details", "Trim", (frame_x, top - 0.04, center), (0.10, 0.08, width + 0.16))
            builder.box("Details", "Trim", (frame_x, (bottom + top) * 0.5, center - width * 0.5), (0.10, top - bottom, 0.08))
            builder.box("Details", "Trim", (frame_x, (bottom + top) * 0.5, center + width * 0.5), (0.10, top - bottom, 0.08))


def facade_openings(width, floors, floor_height, style, front=True):
    openings = []
    for floor in range(floors):
        base = floor * floor_height
        if front and floor == 0:
            door_height = min(2.25, floor_height - 0.15)
            openings.append((0.0, 1.55, base, base + door_height))
            if style == "shop":
                for center in (-width * 0.29, width * 0.29):
                    openings.append((center, width * 0.25, base + 0.35, base + min(2.65, floor_height - 0.25)))
            else:
                for center in (-width * 0.31, width * 0.31):
                    openings.append((center, min(1.55, width * 0.18), base + 0.85, base + min(2.35, floor_height - 0.20)))
        else:
            count = max(3, min(7, int(width / 3.0)))
            for index in range(count):
                center = -width * 0.34 + (width * 0.68) * index / (count - 1)
                openings.append((center, 1.35, base + 0.85, base + min(2.35, floor_height - 0.20)))
    return openings


def side_openings(depth, floors, floor_height):
    openings = []
    for floor in range(floors):
        base = floor * floor_height
        for center in (-depth * 0.22, depth * 0.22):
            openings.append((center, 1.25, base + 0.85, base + min(2.30, floor_height - 0.20)))
    return openings


def build_variant(name, spec):
    builder = MeshBuilder()
    width, depth, height = spec["width"], spec["depth"], spec["height"]
    floors = spec["floors"]
    roof_height = 1.45 if spec["roof"] == "gable" else 0.42
    wall_height = height - roof_height
    floor_height = wall_height / floors
    balcony_depth = 1.15 if spec["balconies"] else 0.0
    front_z = depth * 0.5 - balcony_depth
    back_z = -depth * 0.5
    thickness = 0.24
    wall_material = "Wall_" + name
    MATERIALS[wall_material] = {"color": spec["wall"], "roughness": 0.84}
    front_openings = facade_openings(width, floors, floor_height, name, True)
    side = side_openings(depth, floors, floor_height)
    add_facade(builder, "x", front_z - thickness * 0.5, -width * 0.5, width * 0.5, wall_height, front_openings, thickness, 1, wall_material)
    add_facade(builder, "x", back_z + thickness * 0.5, -width * 0.5, width * 0.5, wall_height, [], thickness, -1, wall_material)
    add_facade(builder, "z", width * 0.5 - thickness * 0.5, back_z + thickness, front_z - thickness, wall_height, side, thickness, 1, wall_material)
    add_facade(builder, "z", -width * 0.5 + thickness * 0.5, back_z + thickness, front_z - thickness, wall_height, side, thickness, -1, wall_material)
    for floor in range(floors):
        base = floor * floor_height
        builder.box("Interior", "InteriorFloor", (0, base + 0.07, (front_z + back_z) * 0.5), (width - 0.55, 0.14, front_z - back_z - 0.55))
        builder.box("Interior", "InteriorWall", (0, base + floor_height * 0.5, back_z + 0.38), (width - 0.55, floor_height - 0.15, 0.16))
        builder.box("Interior", "InteriorWood", (0, base + 0.52, front_z - 1.35), (min(3.2, width * 0.36), 0.95, 0.72))
        builder.box("Interior", "InteriorFabric", (-width * 0.27, base + 0.75, back_z + 1.05), (1.65, 1.35, 0.65))
        builder.box("Interior", "Accent", (width * 0.25, base + 1.75, back_z + 0.49), (1.35, 0.95, 0.08))
        if name == "shop":
            for x in (-width * 0.28, 0.0, width * 0.28):
                builder.box("Interior", "InteriorWood", (x, base + 1.05, back_z + 1.25), (1.65, 1.85, 0.48))
                for shelf in range(3):
                    builder.box("Interior", "Accent", (x, base + 0.45 + shelf * 0.55, back_z + 1.52), (1.55, 0.08, 0.35))
    if spec["balconies"]:
        for floor in range(1, floors):
            y = floor * floor_height + 0.12
            balcony_width = width * 0.58
            builder.box("Details", "Railing", (0, y, (front_z + depth * 0.5) * 0.5), (balcony_width, 0.18, depth * 0.5 - front_z))
            builder.box("Details", "Railing", (0, y + 0.58, depth * 0.5 - 0.07), (balcony_width, 0.08, 0.08))
            for x in (-balcony_width * 0.5, -balcony_width * 0.25, 0.0, balcony_width * 0.25, balcony_width * 0.5):
                builder.box("Details", "Railing", (x, y + 0.32, depth * 0.5 - 0.07), (0.07, 0.62, 0.07))
    if name.startswith("panel"):
        for floor in range(1, floors):
            y = floor * floor_height
            builder.box("Details", "Trim", (0, y, front_z - 0.04), (width, 0.08, 0.08))
        for index in range(1, 6):
            x = -width * 0.5 + width * index / 6.0
            builder.box("Details", "Trim", (x, wall_height * 0.5, front_z - 0.04), (0.06, wall_height, 0.08))
        builder.box("Details", "Trim", (0, height - 0.22, 0), (width, 0.44, depth))
    if spec["roof"] == "gable":
        builder.gable_roof(width, depth, wall_height, height)
    else:
        builder.box("Roof", "Roof", (0, wall_height + roof_height * 0.5, 0), (width, roof_height, depth))
        builder.box("Details", "Trim", (0, height - 0.18, depth * 0.5 - 0.10), (width, 0.36, 0.20))
    return builder


def align_four(value):
    return (value + 3) // 4 * 4


def make_glb(builder, variant_name, spec):
    binary = bytearray()
    views = []
    accessors = []
    meshes = []
    material_names = sorted({material for parts in builder.parts.values() for material in parts})
    material_indices = {name: index for index, name in enumerate(material_names)}
    materials = []
    for name in material_names:
        source = MATERIALS[name]
        material = {
            "name": name,
            "pbrMetallicRoughness": {
                "baseColorFactor": source["color"],
                "metallicFactor": source.get("metallic", 0.0),
                "roughnessFactor": source.get("roughness", 0.8),
            },
            "doubleSided": True,
        }
        if source.get("alpha"):
            material["alphaMode"] = "BLEND"
        materials.append(material)

    def add_view(data, target):
        while len(binary) % 4:
            binary.append(0)
        offset = len(binary)
        binary.extend(data)
        views.append({"buffer": 0, "byteOffset": offset, "byteLength": len(data), "target": target})
        return len(views) - 1

    def add_accessor(view, component_type, count, kind, minimum=None, maximum=None):
        accessor = {"bufferView": view, "componentType": component_type, "count": count, "type": kind}
        if minimum is not None:
            accessor["min"] = minimum
            accessor["max"] = maximum
        accessors.append(accessor)
        return len(accessors) - 1

    part_names = sorted(builder.parts)
    for part in part_names:
        primitives = []
        for material in sorted(builder.parts[part]):
            bucket = builder.parts[part][material]
            positions = bucket["positions"]
            normals = bucket["normals"]
            indices = bucket["indices"]
            flat_positions = [component for vertex in positions for component in vertex]
            flat_normals = [component for vertex in normals for component in vertex]
            position_data = struct.pack("<%sf" % len(flat_positions), *flat_positions)
            normal_data = struct.pack("<%sf" % len(flat_normals), *flat_normals)
            index_data = struct.pack("<%dI" % len(indices), *indices)
            position_view = add_view(position_data, 34962)
            normal_view = add_view(normal_data, 34962)
            index_view = add_view(index_data, 34963)
            minimum = [min(vertex[axis] for vertex in positions) for axis in range(3)]
            maximum = [max(vertex[axis] for vertex in positions) for axis in range(3)]
            position_accessor = add_accessor(position_view, 5126, len(positions), "VEC3", minimum, maximum)
            normal_accessor = add_accessor(normal_view, 5126, len(normals), "VEC3")
            index_accessor = add_accessor(index_view, 5125, len(indices), "SCALAR")
            primitives.append({"attributes": {"POSITION": position_accessor, "NORMAL": normal_accessor}, "indices": index_accessor, "material": material_indices[material]})
        meshes.append({"name": part, "primitives": primitives})
    nodes = [{"name": "KasargiBuilding_" + variant_name, "children": []}]
    for index, part in enumerate(part_names):
        nodes.append({"name": part, "mesh": index})
        nodes[0]["children"].append(index + 1)
    document = {
        "asset": {"version": "2.0", "generator": "KASARGI original procedural building generator"},
        "scene": 0,
        "scenes": [{"nodes": [0]}],
        "nodes": nodes,
        "meshes": meshes,
        "materials": materials,
        "accessors": accessors,
        "bufferViews": views,
        "buffers": [{"byteLength": len(binary)}],
        "extras": {"native_size": [spec["width"], spec["height"], spec["depth"]], "front": "+Z", "parallax": "recessed windows with geometric interior"},
    }
    json_data = json.dumps(document, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    json_data += b" " * (align_four(len(json_data)) - len(json_data))
    binary += b"\x00" * (align_four(len(binary)) - len(binary))
    total_length = 12 + 8 + len(json_data) + 8 + len(binary)
    result = bytearray(struct.pack("<III", 0x46546C67, 2, total_length))
    result.extend(struct.pack("<II", len(json_data), 0x4E4F534A))
    result.extend(json_data)
    result.extend(struct.pack("<II", len(binary), 0x004E4942))
    result.extend(binary)
    path = OUTPUT / (variant_name + ".glb")
    path.write_bytes(result)
    return {"name": variant_name, "file": "res://assets/" + OUTPUT.name + "/" + variant_name + ".glb", "native_size": [spec["width"], spec["height"], spec["depth"]], "bytes": len(result)}


def main():
    OUTPUT.mkdir(parents=True, exist_ok=True)
    manifest = {"assets": [], "license": "Original procedural assets created for KASARGI; CC0 1.0", "parallax": "Windows are recessed openings with transparent glass and geometric interior rooms behind them."}
    for name, spec in VARIANTS.items():
        builder = build_variant(name, spec)
        manifest["assets"].append(make_glb(builder, name, spec))
    (OUTPUT / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8")
    (OUTPUT / "README.md").write_text("# Original KASARGI building assets\n\nThese GLB files are generated by `tools/generate_kasargi_assets.py`; no third-party building models are used for the building shells. The set includes houses, cottages, apartments, shops, villas and Soviet-style panel blocks.\n\nEach asset has a geometric interior behind recessed transparent windows. Moving the camera produces real parallax between the glass, furniture, walls and back wall. Runtime materials add PBR roughness, metallic response and procedural normal detail. Distant buildings use lightweight LOD proxies; detailed geometry is retained nearby. The assets are original procedural work released under CC0 1.0.\n\nRegenerate with `python3 tools/generate_kasargi_assets.py`, then regenerate the world with `python3 tools/generate_world.py`.\n", encoding="utf-8")
    (OUTPUT / "LICENSE.txt").write_text("Original procedural building assets created for KASARGI.\nCC0 1.0 Universal: https://creativecommons.org/publicdomain/zero/1.0/\n", encoding="utf-8")
    print(json.dumps(manifest, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
