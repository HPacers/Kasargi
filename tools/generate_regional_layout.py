#!/usr/bin/env python3
"""Build the playable region from the original core and the vectorized reference map."""
from __future__ import annotations

import json
import math
import random
from pathlib import Path

import generate_city_layout as core

ROOT = Path(__file__).resolve().parents[1]
CORE_PATH = ROOT / "assets/data/kasargi_core_layout.json"
REFERENCE_PATH = ROOT / "assets/data/kasargi_reference.json"
SOURCE_PATH = ROOT / "assets/data/kasargi_map.json"
OUTPUT_PATH = ROOT / "assets/data/kasargi_layout.json"
MAP_SIZE = 4500.0
BOUND = 2175.0
TERRAIN_RESOLUTION = 257


def plain(value):
    if isinstance(value, float):
        return round(value, 4)
    if isinstance(value, (list, tuple)):
        return [plain(item) for item in value]
    if isinstance(value, dict):
        return {key: plain(item) for key, item in value.items()}
    return value


def road_length(road):
    return core.polyline_length([tuple(point) for point in road["points"]])


def polygon_is_simple(polygon):
    edges = core.edges(polygon)
    for first_index, (a, b) in enumerate(edges):
        for second_index in range(first_index + 1, len(edges)):
            if second_index == first_index + 1 or (first_index == 0 and second_index == len(edges) - 1):
                continue
            c, d = edges[second_index]
            if core.segments_intersect(a, b, c, d):
                return False
    return True


def slugify(name):
    return {
        "Абдырова": "abdyrova",
        "Илимбетова": "ilimbetova",
        "Кисегачинский": "kisegachinskiy",
        "Ключёвка": "klyuchovka",
        "Долгодеревенское": "dolgoderevenskoe",
        "Касарги": "kasargi",
    }.get(name, name.lower().replace(" ", "_"))


def place_reference_lots(roads, water, buildings, reserved):
    placed = []
    variants_near = ["panel_a", "panel_b", "house_d", "apartment", "shop", "house_c"]
    variants_far = ["house_a", "house_b", "house_c", "cottage", "villa", "shop"]
    for road_offset, road in enumerate(roads):
        length = road_length(road)
        if length < 22.0:
            continue
        limit = min(4, max(1, int(length / 48.0)))
        accepted = 0
        lot = 0
        midpoint = tuple(road["points"][len(road["points"]) // 2])
        near_core = math.hypot(*midpoint) < 650.0
        variants = variants_near if near_core else variants_far
        for at_distance, _, _ in core.samples_along(road["points"], 20.0, start=14.0, end=14.0):
            for side in (-1, 1):
                if accepted >= limit:
                    break
                source = {"id": f"reference_{road_offset}_{lot}", "district": "reference"}
                variant = variants[lot % len(variants)]
                scale = 0.80 + (lot % 4) * 0.05
                if variant.startswith("panel"):
                    scale = 0.76 + (lot % 3) * 0.05
                record = core.make_record(road_offset, road, at_distance, side, variant, scale, source, f"reference_{road_offset}_{accepted}")
                lot += 1
                if not core.rect_valid(record, roads, water, buildings + placed, reserved=reserved):
                    continue
                placed.append(record)
                accepted += 1
            if accepted >= limit:
                break
    return placed


def make_forest(roads, water, buildings):
    rng = random.Random(94217)
    trees = []
    for index in range(50000):
        if len(trees) >= 2600:
            break
        point = (rng.uniform(-BOUND + 30.0, BOUND - 30.0), rng.uniform(-BOUND + 30.0, BOUND - 30.0))
        if math.hypot(*point) < 280.0 and rng.random() < 0.88:
            continue
        density = math.sin(point[0] * 0.006) + math.cos(point[1] * 0.007) + math.sin((point[0] + point[1]) * 0.011)
        if rng.random() > max(0.12, min(0.92, 0.58 + density * 0.16)):
            continue
        if not core.point_safe(point, roads, water, buildings, obstacles=[], road_margin=2.0, building_margin=1.5):
            continue
        variant = ("pine", "broadleaf", "birch")[index % 3]
        trees.append({
            "position": [point[0], point[1]],
            "scale": rng.uniform(0.78, 1.32),
            "yaw": rng.uniform(0.0, math.tau),
            "variant": variant,
        })
    for polygon in water:
        for index in range(0, len(polygon), max(1, len(polygon) // 30)):
            point = tuple(polygon[index])
            for offset in (-1, 1):
                candidate = (point[0] + offset * 9.0, point[1] + offset * 9.0)
                if len(trees) >= 3000:
                    break
                if core.point_safe(candidate, roads, water, buildings, obstacles=[], road_margin=2.0, building_margin=1.5):
                    trees.append({"position": [candidate[0], candidate[1]], "scale": 0.9 + (index % 4) * 0.08, "yaw": index * 0.7, "variant": "broadleaf" if index % 2 else "pine"})
    return trees


def raw_height(x, z):
    urban_blend = max(0.0, min(1.0, (math.hypot(x, z) - 300.0) / 600.0))
    hills = (math.sin(x * 0.003) + math.cos(z * 0.004) + math.sin((x + z) * 0.007)) * 8.0
    hills += math.sin(x * 0.011 - z * 0.009) * 3.0
    lake_distance = math.hypot(x - 350.0, z + 350.0)
    valley = -4.0 * math.exp(-(lake_distance * lake_distance) / 500000.0)
    return urban_blend * (hills + valley)


def make_terrain(roads, water, buildings):
    resolution = TERRAIN_RESOLUTION
    cell = MAP_SIZE / (resolution - 1)
    heights = []
    for z_index in range(resolution):
        z = -MAP_SIZE * 0.5 + z_index * cell
        for x_index in range(resolution):
            x = -MAP_SIZE * 0.5 + x_index * cell
            point = (x, z)
            height = raw_height(x, z)
            if math.hypot(x, z) < 300.0:
                height = 0.0
            for road in roads:
                road_distance = min((core.point_to_segment(point, a, b) for a, b in zip(road["points"], road["points"][1:])), default=float("inf"))
                pad_margin = max(10.0, cell * 0.65)
                if road_distance < road["width"] * 0.5 + pad_margin:
                    height = 0.0
                    break
            if height != 0.0:
                for building in buildings:
                    if core.point_polygon_distance(point, building["footprint"]) < max(4.0, cell * 0.65):
                        height = 0.0
                        break
            for polygon in water:
                water_distance = core.point_polygon_distance(point, polygon)
                if water_distance <= 0.0:
                    height = -1.8
                    break
                shore_width = max(12.0, cell)
                if water_distance < shore_width:
                    height *= water_distance / shore_width
            heights.append(height)
    return {
        "map_size": MAP_SIZE,
        "resolution": resolution,
        "min_coordinate": -MAP_SIZE * 0.5,
        "heights": heights,
    }


def make_intersections(roads, core_intersections):
    result = list(core_intersections)
    endpoints = {}
    for road in roads:
        if road.get("source") != "kasargi_reference.png":
            continue
        for point in (road["points"][0], road["points"][-1]):
            key = (round(point[0], 1), round(point[1], 1))
            endpoints.setdefault(key, []).append(point)
    for points in endpoints.values():
        if len(points) > 1:
            point = points[0]
            result.append({"position": [point[0], point[1]], "radius": 7.0})
    return result


def main():
    data = json.loads(CORE_PATH.read_text())
    reference = json.loads(REFERENCE_PATH.read_text())
    source = json.loads(SOURCE_PATH.read_text())
    core.MAP_MIN = -BOUND
    core.MAP_MAX = BOUND
    roads = list(data["roads"])
    for road in reference["roads"]:
        road = dict(road)
        road["index"] = len(roads)
        roads.append(road)
    water = [[tuple(point) for point in polygon] for polygon in source["water"]]
    water.extend([[tuple(point) for point in polygon] for polygon in reference["water"]])
    assert all(polygon_is_simple(polygon) for polygon in water)
    buildings = list(data["buildings"])
    reserved = []
    for key, point in data["landmarks"].items():
        if key in {"player_spawn", "market_seller", "station_driver", "cafe_inside"}:
            continue
        reserved.append({"center": tuple(point), "radius": 6.0 if key == "park" else 3.5})
    buildings.extend(place_reference_lots(roads, water, buildings, reserved))

    labels = list(data.get("labels", []))
    labels.extend(reference["labels"])
    villages = []
    new_landmarks = {}
    new_zones = []
    obstacles = data.get("pedestrian_obstacles", [])
    for label in reference["labels"]:
        name = label["text"]
        if name == "Касарги":
            continue
        slug = slugify(name)
        center = tuple(label["position"])
        landmark = core.find_safe_point(center, roads, water, buildings, clearance=2.0)
        key = "village_" + slug
        new_landmarks[key] = landmark
        villages.append({"name": name, "id": slug, "center": list(landmark), "reference_position": label["position"]})
        zone = core.make_zone(key, landmark, roads, water, buildings, obstacles, 10.0)
        if zone is not None:
            new_zones.append(zone)
    data["landmarks"].update({key: list(point) for key, point in new_landmarks.items()})
    data["pedestrian_zones"].extend(new_zones)
    data["labels"] = labels
    data["roads"] = roads
    data["buildings"] = buildings
    data["water"] = water
    data["trees"] = make_forest(roads, water, buildings)
    data["villages"] = villages
    data["intersections"] = make_intersections(roads, data.get("intersections", []))
    data["terrain"] = make_terrain(roads, water, buildings)
    data["map_size"] = MAP_SIZE
    data["min_coordinate"] = -MAP_SIZE * 0.5
    data["max_coordinate"] = MAP_SIZE * 0.5
    data["region"] = {
        "area_km2": MAP_SIZE * MAP_SIZE / 1000000.0,
        "ring_highway": "Референсная неровная трасса",
        "lake": "Озеро Касарги по user reference",
        "village_names": [village["name"] for village in villages],
        "geographic_note": "Road and water geometry vectorized from the user-supplied reference image and aligned with the original Kasargi core. Terrain is procedural game relief, not survey elevation.",
        "reference_image": "assets/data/kasargi_reference.png",
    }
    data["validation"].update({
        "building_count": len(buildings),
        "pedestrian_zone_count": len(data["pedestrian_zones"]),
        "tree_count": len(data["trees"]),
        "area_km2": MAP_SIZE * MAP_SIZE / 1000000.0,
        "regional_generator": "tools/generate_regional_layout.py + tools/extract_reference_map.py",
        "terrain_resolution": TERRAIN_RESOLUTION,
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
    for index, height in enumerate(data["terrain"]["heights"]):
        x = -MAP_SIZE * 0.5 + (index % TERRAIN_RESOLUTION) * (MAP_SIZE / (TERRAIN_RESOLUTION - 1))
        z = -MAP_SIZE * 0.5 + (index // TERRAIN_RESOLUTION) * (MAP_SIZE / (TERRAIN_RESOLUTION - 1))
        if math.hypot(x, z) < 250.0 and not any(core.point_in_polygon((x, z), polygon) for polygon in water):
            assert abs(height) < 0.001, (x, z, height)
    OUTPUT_PATH.write_text(json.dumps(plain(data), ensure_ascii=False, indent=2) + "\n")
    print(json.dumps({"area_km2": MAP_SIZE * MAP_SIZE / 1000000.0, "roads": len(roads), "buildings": len(buildings), "villages": len(villages), "trees": len(data["trees"]), "zones": len(data["pedestrian_zones"]), "terrain": TERRAIN_RESOLUTION, "output": str(OUTPUT_PATH)}, ensure_ascii=False))


if __name__ == "__main__":
    main()
