#!/usr/bin/env python3
"""Add the 9 km² Kasargi region around the deterministic city core."""
from __future__ import annotations

import json
import math
import random
from pathlib import Path

import generate_city_layout as core

ROOT = Path(__file__).resolve().parents[1]
CORE_PATH = ROOT / "assets/data/kasargi_core_layout.json"
SOURCE_PATH = ROOT / "assets/data/kasargi_map.json"
OUTPUT_PATH = ROOT / "assets/data/kasargi_layout.json"
MAP_SIZE = 3000.0
BOUND = 1450.0
RING_X = 1000.0
RING_Z = 780.0


def ellipse_point(angle: float, scale: float = 1.0):
    return (math.cos(angle) * RING_X * scale, math.sin(angle) * RING_Z * scale)


def ellipse_polygon(cx: float, cz: float, rx: float, rz: float, count: int = 64):
    return [(cx + math.cos(index * math.tau / count) * rx, cz + math.sin(index * math.tau / count) * rz) for index in range(count)]


def plain(value):
    if isinstance(value, float):
        return round(value, 4)
    if isinstance(value, (list, tuple)):
        return [plain(item) for item in value]
    if isinstance(value, dict):
        return {key: plain(item) for key, item in value.items()}
    return value


def road_index(roads, road):
    return roads.index(road)


def add_road(roads, name, points, width, road_type="secondary", ref=""):
    road = {
        "index": len(roads),
        "name": name,
        "ref": ref,
        "type": road_type,
        "width": width,
        "points": [list(point) for point in points],
    }
    roads.append(road)
    return road


def place_lots(road, roads, water, placed, prefix, variants, limit, spacing=20.0, reserved=None):
    accepted = 0
    lot = 0
    for at_distance, _, _ in core.samples_along(road["points"], spacing, start=16.0, end=16.0):
        for side in (-1, 1):
            if accepted >= limit:
                return accepted
            source = {"id": f"{prefix}_{lot}", "district": "region"}
            variant = variants[lot % len(variants)]
            scale = 0.82 + (lot % 5) * 0.055
            if variant.startswith("panel"):
                scale = 0.78 + (lot % 3) * 0.06
            record = core.make_record(road_index(roads, road), road, at_distance, side, variant, scale, source, f"{prefix}_{accepted}")
            lot += 1
            if not core.rect_valid(record, roads, water, placed, reserved=reserved):
                continue
            placed.append(record)
            accepted += 1
    return accepted


def main():
    data = json.loads(CORE_PATH.read_text())
    source = json.loads(SOURCE_PATH.read_text())
    roads = data["roads"]
    buildings = data["buildings"]
    water = [[tuple(point) for point in polygon] for polygon in source["water"]]
    obstacles = data.get("pedestrian_obstacles", [])
    core.MAP_MIN = -BOUND
    core.MAP_MAX = BOUND

    ring_points = [ellipse_point(index * math.tau / 96.0) for index in range(96)]
    ring_points.append(ring_points[0])
    ring = add_road(roads, "Кольцевая трасса Касарги", ring_points, 20.0, "primary", "KASARGI-RING")

    lake = ellipse_polygon(650.0, 40.0, 310.0, 220.0)
    pond_west = ellipse_polygon(-650.0, 400.0, 105.0, 72.0, 48)
    pond_east = ellipse_polygon(720.0, -450.0, 125.0, 82.0, 48)
    water.extend([lake, pond_west, pond_east])

    radial_roads = []
    intersections = list(data.get("intersections", []))
    for angle_degrees in (45, 90, 135, 225, 270, 315):
        angle = math.radians(angle_degrees)
        start = (math.cos(angle) * 380.0, math.sin(angle) * 380.0)
        end = ellipse_point(angle)
        points = [start]
        for step in (0.33, 0.66):
            point = (start[0] + (end[0] - start[0]) * step, start[1] + (end[1] - start[1]) * step)
            points.append(point)
        points.append(end)
        radial = add_road(roads, f"Радиальная трасса {angle_degrees}°", points, 14.0, "primary")
        radial_roads.append(radial)
        intersections.append({"position": list(end), "radius": 12.0})

    village_specs = [
        ("Мирный", "mirniy", 170),
        ("Долгодеревенское", "dolgoderevenskoe", 200),
        ("Бухарино", "buharino", 250),
        ("Кисегачинский", "kisegachinskiy", 300),
        ("Медиак", "mediak", 20),
        ("Ужевка", "uzhevka", 80),
        ("Ключёвка", "klyuchovka", 140),
    ]
    villages = []
    village_roads = []
    for display_name, slug, angle_degrees in village_specs:
        angle = math.radians(angle_degrees)
        ring_point = ellipse_point(angle)
        outward = core.normalized(ring_point)
        center = core.add(ring_point, core.mul(outward, 150.0))
        start = core.add(ring_point, core.mul(outward, 22.0))
        end = core.add(center, core.mul(outward, 105.0))
        local_road = add_road(roads, f"Улица {display_name}", [start, center, end], 10.0, "residential")
        village_roads.append((display_name, slug, center, local_road))
        intersections.append({"position": list(start), "radius": 8.0})
        villages.append({"name": display_name, "id": slug, "center": list(center), "ring_angle": angle_degrees})

    urban_variants = ["house_a", "house_b", "house_c", "house_d", "cottage", "apartment", "panel_a", "shop", "villa"]
    for radial in radial_roads:
        place_lots(radial, roads, water, buildings, "urban_" + str(radial["index"]), urban_variants, 11, spacing=21.0)

    new_landmarks = {}
    new_zones = []
    for display_name, slug, center, local_road in village_roads:
        variants = ["house_a", "house_b", "house_c", "cottage", "villa", "shop", "house_d"]
        place_lots(local_road, roads, water, buildings, "village_" + slug, variants, 10, spacing=18.0)
        landmark = core.find_safe_point(center, roads, water, buildings, clearance=2.0)
        landmark_key = "village_" + slug
        new_landmarks[landmark_key] = landmark
        zone = core.make_zone(landmark_key, landmark, roads, water, buildings, obstacles, 10.0)
        if zone is not None:
            new_zones.append(zone)

    trees = []
    rng = random.Random(7301)
    for index in range(1800):
        if len(trees) >= 360:
            break
        point = (rng.uniform(-1400.0, 1400.0), rng.uniform(-1400.0, 1400.0))
        if abs(point[0]) < 270.0 and abs(point[1]) < 270.0 and rng.random() < 0.85:
            continue
        if not core.point_safe(point, roads, water, buildings, obstacles=[], road_margin=2.5, building_margin=2.0):
            continue
        trees.append({
            "position": list(point),
            "scale": rng.uniform(2.8, 5.2),
            "variant": "tree-pine-large" if index % 3 == 0 else ("tree-park-large" if index % 3 == 1 else "tree-large"),
        })
    for index in range(72):
        angle = index * math.tau / 72.0
        point = (650.0 + math.cos(angle) * 350.0, 40.0 + math.sin(angle) * 255.0)
        if core.point_safe(point, roads, water, buildings, obstacles=[], road_margin=2.0, building_margin=2.0):
            trees.append({"position": list(point), "scale": 3.4 + (index % 4) * 0.35, "variant": "tree-park-large"})

    data["roads"] = roads
    data["buildings"] = buildings
    data["water"] = water
    data["trees"] = trees
    data["villages"] = villages
    data["landmarks"].update({key: list(point) for key, point in new_landmarks.items()})
    data["pedestrian_zones"].extend(new_zones)
    data["intersections"] = intersections
    data["map_size"] = MAP_SIZE
    data["min_coordinate"] = -MAP_SIZE * 0.5
    data["max_coordinate"] = MAP_SIZE * 0.5
    data["region"] = {
        "area_km2": MAP_SIZE * MAP_SIZE / 1000000.0,
        "ring_highway": ring["name"],
        "lake": "Озеро Касарги",
        "village_names": [village["name"] for village in villages],
        "geographic_note": "Game-scaled regional interpretation; not a navigation map. Village names are real nearby settlements.",
    }
    data["validation"].update({
        "building_count": len(buildings),
        "pedestrian_zone_count": len(data["pedestrian_zones"]),
        "tree_count": len(trees),
        "area_km2": MAP_SIZE * MAP_SIZE / 1000000.0,
        "regional_generator": "tools/generate_regional_layout.py",
    })

    for record in buildings:
        assert core.rect_road_clear(record, roads), record["id"]
        assert core.rect_water_clear(record, water), record["id"]
        for other in buildings:
            if record is not other:
                assert not core.rects_overlap(record, other), (record["id"], other["id"])
    for zone in data["pedestrian_zones"]:
        route = [tuple(point) for point in zone["route"]]
        assert all(core.segment_safe(route[index], route[(index + 1) % len(route)], roads, water, buildings, obstacles) for index in range(len(route))), zone["id"]
    assert MAP_SIZE * MAP_SIZE / 1000000.0 >= 5.0

    OUTPUT_PATH.write_text(json.dumps(plain(data), ensure_ascii=False, indent=2) + "\n")
    print(json.dumps({"area_km2": 9.0, "roads": len(roads), "buildings": len(buildings), "villages": len(villages), "trees": len(trees), "zones": len(data["pedestrian_zones"]), "output": str(OUTPUT_PATH)}, ensure_ascii=False))


if __name__ == "__main__":
    main()
