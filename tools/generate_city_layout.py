#!/usr/bin/env python3
"""Generate a deterministic, road-first layout for KASARGI.

The source map is OpenStreetMap data.  This script does not reuse OSM building
positions: it smooths road centerlines with centripetal Catmull-Rom curves and
places original building assets on lots derived from arc length and road normals.
"""
from __future__ import annotations

import json
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE_PATH = ROOT / "assets/data/kasargi_map.json"
MANIFEST_PATH = ROOT / "assets/kasargi-original/manifest.json"
OUTPUT_PATH = ROOT / "assets/data/kasargi_core_layout.json"

MAP_MIN = -226.0
MAP_MAX = 226.0
SIDEWALK = 2.0
SETBACK = 2.0
BUILDING_GAP = 2.0
CURVE_SAMPLES = 8
ROAD_MARGIN = 0.65
BUILDING_MARGIN = 0.45
CENTRAL_PLAZA = (4.0, 5.0)
CENTRAL_PLAZA_RADIUS = 10.0

ROAD_BBOX_CACHE = {}
POLYGON_BBOX_CACHE = {}


def bounds2d(points):
    xs = [point[0] for point in points]
    ys = [point[1] for point in points]
    return min(xs), max(xs), min(ys), max(ys)


def road_bounds(road):
    key = id(road)
    if key not in ROAD_BBOX_CACHE:
        ROAD_BBOX_CACHE[key] = bounds2d(road["points"])
    return ROAD_BBOX_CACHE[key]


def polygon_bounds(polygon):
    key = id(polygon)
    if key not in POLYGON_BBOX_CACHE:
        POLYGON_BBOX_CACHE[key] = bounds2d(polygon)
    return POLYGON_BBOX_CACHE[key]


def add(a, b):
    return (a[0] + b[0], a[1] + b[1])


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1])


def mul(a, scalar):
    return (a[0] * scalar, a[1] * scalar)


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1]


def cross(a, b):
    return a[0] * b[1] - a[1] * b[0]


def length(a):
    return math.hypot(a[0], a[1])


def distance(a, b):
    return length(sub(a, b))


def normalized(a):
    size = length(a)
    return (a[0] / size, a[1] / size) if size > 1e-8 else (0.0, 0.0)


def clamp(value, low, high):
    return max(low, min(high, value))


def point_to_segment(point, a, b):
    ab = sub(b, a)
    denominator = dot(ab, ab)
    if denominator < 1e-10:
        return distance(point, a)
    t = clamp(dot(sub(point, a), ab) / denominator, 0.0, 1.0)
    return distance(point, add(a, mul(ab, t)))


def orientation(a, b, c):
    return cross(sub(b, a), sub(c, a))


def on_segment(a, b, point):
    return (
        min(a[0], b[0]) - 1e-7 <= point[0] <= max(a[0], b[0]) + 1e-7
        and min(a[1], b[1]) - 1e-7 <= point[1] <= max(a[1], b[1]) + 1e-7
        and abs(orientation(a, b, point)) < 1e-7
    )


def segments_intersect(a, b, c, d):
    o1 = orientation(a, b, c)
    o2 = orientation(a, b, d)
    o3 = orientation(c, d, a)
    o4 = orientation(c, d, b)
    if ((o1 > 1e-7 and o2 < -1e-7) or (o1 < -1e-7 and o2 > 1e-7)) and (
        (o3 > 1e-7 and o4 < -1e-7) or (o3 < -1e-7 and o4 > 1e-7)
    ):
        return True
    return (
        (abs(o1) <= 1e-7 and on_segment(a, b, c))
        or (abs(o2) <= 1e-7 and on_segment(a, b, d))
        or (abs(o3) <= 1e-7 and on_segment(c, d, a))
        or (abs(o4) <= 1e-7 and on_segment(c, d, b))
    )


def segment_intersection(a, b, c, d):
    r = sub(b, a)
    s = sub(d, c)
    denominator = cross(r, s)
    if abs(denominator) < 1e-8:
        return None
    qp = sub(c, a)
    t = cross(qp, s) / denominator
    u = cross(qp, r) / denominator
    if -1e-7 <= t <= 1.0 + 1e-7 and -1e-7 <= u <= 1.0 + 1e-7:
        return add(a, mul(r, t))
    return None


def segment_distance(a, b, c, d):
    if segments_intersect(a, b, c, d):
        return 0.0
    return min(
        point_to_segment(a, c, d),
        point_to_segment(b, c, d),
        point_to_segment(c, a, b),
        point_to_segment(d, a, b),
    )


def edges(polygon):
    return list(zip(polygon, polygon[1:] + polygon[:1]))


def point_in_polygon(point, polygon):
    inside = False
    x, y = point
    for a, b in edges(polygon):
        if on_segment(a, b, point):
            return True
        if (a[1] > y) != (b[1] > y):
            crossing_x = (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1]) + a[0]
            if x < crossing_x:
                inside = not inside
    return inside


def polygon_distance(first, second):
    if point_in_polygon(first[0], second) or point_in_polygon(second[0], first):
        return 0.0
    result = float("inf")
    for a, b in edges(first):
        for c, d in edges(second):
            result = min(result, segment_distance(a, b, c, d))
    return result


def point_polygon_distance(point, polygon):
    if point_in_polygon(point, polygon):
        return 0.0
    return min(point_to_segment(point, a, b) for a, b in edges(polygon))


def rect_corners(center, width, depth, yaw):
    cx, cz = center
    right = (math.cos(yaw), -math.sin(yaw))
    front = (math.sin(yaw), math.cos(yaw))
    rw = mul(right, width * 0.5)
    fd = mul(front, depth * 0.5)
    return [
        sub(sub(center, rw), fd),
        add(center, sub(rw, fd)),
        add(center, add(rw, fd)),
        add(center, sub(fd, rw)),
    ]


def rect_axes(yaw):
    return [(math.cos(yaw), -math.sin(yaw)), (math.sin(yaw), math.cos(yaw))]


def project(polygon, axis):
    values = [dot(point, axis) for point in polygon]
    return min(values), max(values)


def rects_overlap(first, second, gap=BUILDING_GAP):
    """Separating-axis test with a minimum gap between footprints."""
    first_corners = first["footprint"]
    second_corners = second["footprint"]
    first_bounds = bounds2d(first_corners)
    second_bounds = bounds2d(second_corners)
    if (
        first_bounds[1] + gap < second_bounds[0]
        or second_bounds[1] + gap < first_bounds[0]
        or first_bounds[3] + gap < second_bounds[2]
        or second_bounds[3] + gap < first_bounds[2]
    ):
        return False
    axes = rect_axes(first["yaw"]) + rect_axes(second["yaw"])
    for axis in axes:
        first_min, first_max = project(first_corners, axis)
        second_min, second_max = project(second_corners, axis)
        if first_max + gap <= second_min or second_max + gap <= first_min:
            return False
    return True


def rect_road_clear(record, roads):
    corners = record["footprint"]
    rect_edges = edges(corners)
    rect_min_x, rect_max_x, rect_min_y, rect_max_y = bounds2d(corners)
    for road in roads:
        required = road["width"] * 0.5 + SIDEWALK + 0.35
        road_min_x, road_max_x, road_min_y, road_max_y = road_bounds(road)
        if (
            rect_max_x + required < road_min_x
            or road_max_x + required < rect_min_x
            or rect_max_y + required < road_min_y
            or road_max_y + required < rect_min_y
        ):
            continue
        road_points = road["points"]
        for a, b in zip(road_points, road_points[1:]):
            if (
                max(a[0], b[0]) + required < rect_min_x
                or rect_max_x + required < min(a[0], b[0])
                or max(a[1], b[1]) + required < rect_min_y
                or rect_max_y + required < min(a[1], b[1])
            ):
                continue
            if point_in_polygon(a, corners) or point_in_polygon(b, corners):
                return False
            for c, d in rect_edges:
                if segment_distance(a, b, c, d) < required:
                    return False
    return True


def rect_water_clear(record, water_polygons):
    rect_min_x, rect_max_x, rect_min_y, rect_max_y = bounds2d(record["footprint"])
    for polygon in water_polygons:
        poly_min_x, poly_max_x, poly_min_y, poly_max_y = polygon_bounds(polygon)
        if rect_max_x < poly_min_x or poly_max_x < rect_min_x or rect_max_y < poly_min_y or poly_max_y < rect_min_y:
            continue
        if polygon_distance(record["footprint"], polygon) <= 0.5:
            return False
    return True


def rect_obstacle_clear(record, obstacles):
    center = record["position"]
    for obstacle in obstacles:
        if point_polygon_distance(obstacle["center"], record["footprint"]) < obstacle["radius"] + BUILDING_MARGIN:
            return False
    return True


def rect_reserved_clear(record, reserved):
    for circle in reserved:
        if point_polygon_distance(circle["center"], record["footprint"]) < circle["radius"]:
            return False
    return True


def rect_valid(record, roads, water, buildings, reserved=None, obstacles=None):
    if any(not (MAP_MIN <= point[0] <= MAP_MAX and MAP_MIN <= point[1] <= MAP_MAX) for point in record["footprint"]):
        return False
    if not rect_road_clear(record, roads) or not rect_water_clear(record, water):
        return False
    if obstacles and not rect_obstacle_clear(record, obstacles):
        return False
    if reserved and not rect_reserved_clear(record, reserved):
        return False
    return not any(rects_overlap(record, other) for other in buildings)


def point_safe(point, roads, water, buildings, obstacles=None, road_margin=ROAD_MARGIN, building_margin=BUILDING_MARGIN):
    if not (MAP_MIN <= point[0] <= MAP_MAX and MAP_MIN <= point[1] <= MAP_MAX):
        return False
    for road in roads:
        required = road["width"] * 0.5 + road_margin
        road_min_x, road_max_x, road_min_y, road_max_y = road_bounds(road)
        if point[0] < road_min_x - required or point[0] > road_max_x + required or point[1] < road_min_y - required or point[1] > road_max_y + required:
            continue
        road_distance = min(
            (point_to_segment(point, a, b) for a, b in zip(road["points"], road["points"][1:])),
            default=float("inf"),
        )
        if road_distance < required:
            return False
    for polygon in water:
        poly_min_x, poly_max_x, poly_min_y, poly_max_y = polygon_bounds(polygon)
        if point[0] < poly_min_x - 0.35 or point[0] > poly_max_x + 0.35 or point[1] < poly_min_y - 0.35 or point[1] > poly_max_y + 0.35:
            continue
        if point_polygon_distance(point, polygon) < 0.35:
            return False
    for building in buildings:
        if point_polygon_distance(point, building["footprint"]) < building_margin:
            return False
    for obstacle in obstacles or []:
        if distance(point, obstacle["center"]) < obstacle["radius"] + 0.4:
            return False
    return True


def segment_safe(a, b, roads, water, buildings, obstacles=None, road_margin=ROAD_MARGIN, building_margin=BUILDING_MARGIN):
    if not point_safe(a, roads, water, buildings, obstacles, road_margin, building_margin):
        return False
    if not point_safe(b, roads, water, buildings, obstacles, road_margin, building_margin):
        return False
    for road in roads:
        required = road["width"] * 0.5 + road_margin
        for c, d in zip(road["points"], road["points"][1:]):
            if segment_distance(a, b, c, d) < required:
                return False
    for polygon in water:
        for c, d in edges(polygon):
            if segments_intersect(a, b, c, d):
                return False
    for building in buildings:
        for c, d in edges(building["footprint"]):
            if segment_distance(a, b, c, d) < building_margin:
                return False
        if point_in_polygon(a, building["footprint"]) or point_in_polygon(b, building["footprint"]):
            return False
    for obstacle in obstacles or []:
        if point_to_segment(obstacle["center"], a, b) < obstacle["radius"] + 0.4:
            return False
    return True


def smooth_polyline(raw_points, samples=CURVE_SAMPLES):
    """Centripetal Catmull-Rom, alpha=0.5; no per-segment road assets."""
    points = []
    for point in raw_points:
        p = (float(point[0]), float(point[1]))
        if not points or distance(points[-1], p) > 1e-6:
            points.append(p)
    if len(points) < 2:
        return points
    result = []
    for index in range(len(points) - 1):
        p1 = points[index]
        p2 = points[index + 1]
        p0 = points[index - 1] if index > 0 else add(p1, sub(p1, p2))
        p3 = points[index + 2] if index + 2 < len(points) else add(p2, sub(p2, p1))
        t0 = 0.0
        t1 = t0 + max(distance(p0, p1), 1e-4) ** 0.5
        t2 = t1 + max(distance(p1, p2), 1e-4) ** 0.5
        t3 = t2 + max(distance(p2, p3), 1e-4) ** 0.5
        for step in range(samples):
            t = t1 + (t2 - t1) * step / samples
            a1 = add(mul(p0, (t1 - t) / (t1 - t0)), mul(p1, (t - t0) / (t1 - t0)))
            a2 = add(mul(p1, (t2 - t) / (t2 - t1)), mul(p2, (t - t1) / (t2 - t1)))
            a3 = add(mul(p2, (t3 - t) / (t3 - t2)), mul(p3, (t - t2) / (t3 - t2)))
            b1 = add(mul(a1, (t2 - t) / (t2 - t0)), mul(a2, (t - t0) / (t2 - t0)))
            b2 = add(mul(a2, (t3 - t) / (t3 - t1)), mul(a3, (t - t1) / (t3 - t1)))
            c = add(mul(b1, (t2 - t) / (t2 - t1)), mul(b2, (t - t1) / (t2 - t1)))
            result.append(c)
    result.append(points[-1])
    return result


def polyline_length(points):
    return sum(distance(a, b) for a, b in zip(points, points[1:]))


def sample_at_distance(points, target):
    traversed = 0.0
    for a, b in zip(points, points[1:]):
        segment_length = distance(a, b)
        if segment_length < 1e-8:
            continue
        if traversed + segment_length >= target:
            t = (target - traversed) / segment_length
            point = add(a, mul(sub(b, a), t))
            return point, normalized(sub(b, a))
        traversed += segment_length
    return points[-1], normalized(sub(points[-1], points[-2]))


def samples_along(points, spacing, start=7.0, end=7.0):
    total = polyline_length(points)
    if total <= start + end:
        return
    current = start
    while current <= total - end:
        point, tangent = sample_at_distance(points, current)
        yield current, point, tangent
        current += spacing


def load_assets():
    manifest = json.loads(MANIFEST_PATH.read_text())
    return {entry["name"]: entry for entry in manifest["assets"]}


ASSETS = load_assets()


def make_record(road_index, road, at_distance, side, variant, scale, source, tag=""):
    points = road["points"]
    point, tangent = sample_at_distance(points, at_distance)
    normal = (-tangent[1], tangent[0])
    native = ASSETS[variant]["native_size"]
    width = native[0] * scale
    height = native[1] * scale
    depth = native[2] * scale
    offset = road["width"] * 0.5 + SIDEWALK + SETBACK + depth * 0.5
    center = add(point, mul(normal, side * offset))
    front = mul(normal, -side)
    yaw = math.atan2(front[0], front[1])
    footprint = rect_corners(center, width, depth, yaw)
    entrance = add(center, mul(front, depth * 0.5 + 1.2))
    record = {
        "id": f"{tag or 'lot'}_{road_index}_{int(round(at_distance * 10))}_{side}_{source.get('id', '')}",
        "tag": tag,
        "asset": ASSETS[variant]["file"],
        "variant": variant,
        "position": list(center),
        "size": [width, depth],
        "height": height,
        "native_size": native,
        "scale": scale,
        "yaw": yaw,
        "footprint": [list(point) for point in footprint],
        "entrance": list(entrance),
        "district": source.get("district", "inner"),
        "source_id": source.get("id", tag),
        "road_index": road_index,
        "road_name": road["name"],
        "side": side,
        "road_setback": SIDEWALK + SETBACK,
        "minimum_gap": BUILDING_GAP,
    }
    return record


def generic_template(source, center):
    variant = source.get("variant", "house")
    if center[1] > 55.0:
        variant = ["villa", "cottage", "house_c", "house_b"][int(source.get("id", 0)) % 4]
    elif center[1] < -80.0 and abs(center[0]) < 75.0:
        central_variants = ["panel_a", "panel_b", "panel_c", "house_d", "apartment"]
        variant = central_variants[int(source.get("id", 0)) % len(central_variants)]
    elif source.get("levels", 1) >= 3 and source.get("id", 0) % 3 == 0:
        variant = "house_d" if int(source.get("id", 0)) % 2 else "apartment"
    elif variant == "house":
        variant = ["house_a", "house_b", "house_c", "cottage"][int(source.get("id", 0)) % 4]
    if variant not in ASSETS:
        variant = "house_a"
    scale = clamp(0.78 + (int(source.get("area", 60)) % 17) * 0.025 + (int(source.get("levels", 1)) % 3) * 0.04, 0.78, 1.18)
    if variant == "tower":
        scale = clamp(scale, 0.72, 1.0)
    if variant.startswith("panel"):
        scale = clamp(scale, 0.72, 0.95)
    return variant, scale


def find_safe_point(desired, roads, water, buildings, clearance=1.0, northern=False):
    def acceptable(point):
        if northern and point[1] >= -0.5:
            return False
        return point_safe(
            point,
            roads,
            water,
            buildings,
            road_margin=max(ROAD_MARGIN, clearance),
            building_margin=max(BUILDING_MARGIN, clearance),
        )

    if acceptable(desired):
        return desired
    for radius in range(2, 101, 2):
        for angle_index in range(24):
            angle = angle_index * math.tau / 24.0
            point = (desired[0] + math.cos(angle) * radius, desired[1] + math.sin(angle) * radius)
            if acceptable(point):
                return point
    raise RuntimeError(f"No safe point near {desired}")


def place_near(desired, variant, tag, roads, water, placed, scale=1.0):
    source = {"id": tag, "district": "special"}
    best = None
    best_score = float("inf")
    for road_index, road in enumerate(roads):
        for at_distance, _, _ in samples_along(road["points"], 4.0, start=5.0, end=5.0):
            for side in (-1, 1):
                record = make_record(road_index, road, at_distance, side, variant, scale, source, tag)
                if not rect_valid(record, roads, water, placed):
                    continue
                score = distance(record["position"], desired)
                if score < best_score:
                    best = record
                    best_score = score
    if best is None:
        raise RuntimeError(f"Could not place special building {tag} near {desired}")
    placed.append(best)
    return best


def find_landmarks(raw_landmarks, specials, roads, water, buildings):
    by_tag = {record["tag"]: record for record in specials}
    result = {}
    clearances = {
        "park": 7.0,
        "market": 4.0,
        "station": 3.0,
        "business": 6.0,
        "south_villas": 5.0,
        "gas_station": 3.0,
        "a_frame": 3.0,
        "golden_keys": 3.0,
    }
    northern = {"park", "market", "station", "business"}
    for key, point in raw_landmarks.items():
        desired = tuple(point)
        if key == "gas_station" and "gas_station" in by_tag:
            desired = tuple(by_tag["gas_station"]["entrance"])
        result[key] = find_safe_point(desired, roads, water, buildings, clearances.get(key, 2.0), key in northern)
    for key, tag in (("shop_gleb", "shop_gleb"), ("shop_baz", "shop_baz"), ("shop_electro", "shop_electro"), ("cafe_outside", "cafe")):
        if tag in by_tag:
            entrance = tuple(by_tag[tag]["entrance"])
            result[key] = entrance if point_safe(entrance, roads, water, buildings, road_margin=ROAD_MARGIN, building_margin=0.2) else find_safe_point(entrance, roads, water, buildings, 0.8)
    if "station" in by_tag:
        result["station"] = tuple(by_tag["station"]["entrance"])
    result["player_spawn"] = find_safe_point(add(result["park"], (0.0, 18.0)), roads, water, buildings, 1.0)
    result["market_seller"] = find_safe_point(add(result["market"], (0.0, 8.0)), roads, water, buildings, 1.0)
    result["station_driver"] = find_safe_point(add(result["station"], (8.0, 0.0)), roads, water, buildings, 1.0)
    result["cafe_inside"] = (0.0, 300.0)
    return result


def make_zone(zone_id, desired, roads, water, buildings, obstacles, preferred_radius=12.0):
    for center_radius in range(0, 25, 2):
        for angle_index in range(16 if center_radius else 1):
            angle = angle_index * math.tau / (16 if center_radius else 1)
            center = add(desired, (math.cos(angle) * center_radius, math.sin(angle) * center_radius))
            for zone_radius in (preferred_radius, 10.0, 8.0, 6.0, 4.0):
                route_radius = min(zone_radius * 0.55, 7.0)
                route = []
                valid = True
                for index in range(12):
                    route_angle = index * math.tau / 12.0 + 0.13
                    point = add(center, (math.cos(route_angle) * route_radius, math.sin(route_angle) * route_radius))
                    if not point_safe(point, roads, water, buildings, obstacles):
                        valid = False
                        break
                    route.append(point)
                if not valid:
                    continue
                if all(segment_safe(route[index], route[(index + 1) % len(route)], roads, water, buildings, obstacles) for index in range(len(route))):
                    return {
                        "id": zone_id,
                        "center": list(center),
                        "radius": zone_radius,
                        "route": [list(point) for point in route],
                    }
    return None


def find_intersections(roads):
    intersections = []
    for first_index, first in enumerate(roads):
        for second_index in range(first_index + 1, len(roads)):
            second = roads[second_index]
            for a, b in zip(first["points"], first["points"][1:]):
                for c, d in zip(second["points"], second["points"][1:]):
                    point = segment_intersection(a, b, c, d)
                    if point is None:
                        continue
                    if any(distance(point, existing["position"]) < 3.0 for existing in intersections):
                        continue
                    intersections.append({
                        "position": list(point),
                        "radius": max(first["width"], second["width"]) * 0.5 + 1.5,
                    })
    return intersections[:100]


def rounded(value):
    if isinstance(value, float):
        return round(value, 4)
    if isinstance(value, list):
        return [rounded(item) for item in value]
    if isinstance(value, dict):
        return {key: rounded(item) for key, item in value.items()}
    return value


def main():
    source = json.loads(SOURCE_PATH.read_text())
    raw_roads = source["roads"]
    roads = []
    for index, road in enumerate(raw_roads):
        smoothed = smooth_polyline(road["points"])
        roads.append({
            "index": index,
            "name": road["name"],
            "ref": road.get("ref", ""),
            "type": road["type"],
            "width": road["width"],
            "points": [list(point) for point in smoothed],
        })
    water = [[tuple(point) for point in polygon] for polygon in source["water"]]
    raw_buildings = source["buildings"]
    raw_landmarks = source["landmarks"]
    specials = []
    special_specs = [
        ("shop_gleb", "shop", (-65.0, -20.0), 1.0),
        ("shop_baz", "shop", (-90.0, -5.0), 1.0),
        ("shop_electro", "shop", (-30.0, -75.0), 1.0),
        ("cafe", "shop", (-93.0, -10.0), 0.9),
        ("station", "apartment", (25.0, -145.0), 0.9),
        ("gas_station", "shop", (-28.0, -82.0), 0.9),
        ("central_tower_a", "panel_a", (-12.0, -118.0), 0.85),
        ("central_tower_b", "panel_b", (38.0, -118.0), 0.85),
        ("central_apartment", "panel_c", (15.0, -82.0), 0.85),
        ("south_villa_a", "villa", (-110.0, 90.0), 1.0),
        ("south_villa_b", "villa", (-80.0, 110.0), 1.0),
        ("south_villa_c", "villa", (-50.0, 90.0), 1.0),
        ("a_frame_building", "house_b", (55.0, -25.0), 1.0),
        ("golden_keys_building", "shop", (20.0, -175.0), 0.9),
    ]
    for tag, variant, desired, scale in special_specs:
        place_near(desired, variant, tag, roads, water, specials, scale)
    placed = list(specials)
    interim_landmarks = find_landmarks(raw_landmarks, specials, roads, water, placed)
    reserved = []
    for key, point in interim_landmarks.items():
        if key in {"player_spawn", "market_seller", "station_driver", "cafe_inside"}:
            continue
        reserved.append({"center": point, "radius": 7.0 if key == "park" else 4.0})
    reserved.append({"center": CENTRAL_PLAZA, "radius": CENTRAL_PLAZA_RADIUS})
    lot_index = 0
    for road_index, road in enumerate(roads):
        road_lot_count = 0
        for at_distance, _, _ in samples_along(road["points"], 14.0, start=10.0, end=10.0):
            for side in (-1, 1):
                source_building = raw_buildings[(lot_index * 11 + road_index * 7) % len(raw_buildings)]
                provisional = make_record(road_index, road, at_distance, side, "house_a", 1.0, source_building)
                variant, scale = generic_template(source_building, provisional["position"])
                record = make_record(road_index, road, at_distance, side, variant, scale, source_building)
                lot_index += 1
                if len(placed) >= 190 or road_lot_count >= 14:
                    break
                if not rect_valid(record, roads, water, placed, reserved=reserved):
                    continue
                placed.append(record)
                road_lot_count += 1
            if len(placed) >= 190 or road_lot_count >= 14:
                break
        if len(placed) >= 190:
            break
    landmarks = find_landmarks(raw_landmarks, specials, roads, water, placed)
    obstacles = [{"id": "park_fountain", "center": landmarks["park"], "radius": 5.5}]
    zone_specs = [
        ("park", landmarks["park"], 12.0),
        ("market", landmarks["market"], 12.0),
        ("station", landmarks["station"], 10.0),
        ("business", landmarks["business"], 12.0),
        ("south_villas", landmarks["south_villas"], 14.0),
        ("gas_station", landmarks["gas_station"], 9.0),
        ("a_frame", landmarks["a_frame"], 9.0),
        ("golden_keys", landmarks["golden_keys"], 9.0),
        ("shop_gleb", landmarks.get("shop_gleb", landmarks["market"]), 8.0),
        ("shop_baz", landmarks.get("shop_baz", landmarks["market"]), 8.0),
        ("shop_electro", landmarks.get("shop_electro", landmarks["market"]), 8.0),
        ("cafe", landmarks.get("cafe_outside", landmarks["market"]), 8.0),
        ("north_road", (1.0, -65.0), 10.0),
        ("east_road", (72.0, -16.0), 10.0),
        ("market_east", (58.0, -25.0), 10.0),
    ]
    zones = []
    for zone_id, desired, radius in zone_specs:
        zone = make_zone(zone_id, desired, roads, water, placed, obstacles, radius)
        if zone is not None:
            zones.append(zone)
    intersections = find_intersections(roads)
    output = {
        "format": 1,
        "attribution": source["attribution"],
        "source": source["source"],
        "generator": "tools/generate_city_layout.py",
        "road_formula": "centripetal Catmull-Rom, alpha=0.5; continuous mitered ribbon mesh at runtime",
        "placement": {
            "sidewalk_width": SIDEWALK,
            "building_setback_from_sidewalk": SETBACK,
            "minimum_building_gap": BUILDING_GAP,
            "sampling": "deterministic arc-length lots on both road sides",
        },
        "roads": roads,
        "buildings": placed,
        "landmarks": {key: list(point) for key, point in landmarks.items()},
        "pedestrian_zones": zones,
        "pedestrian_obstacles": obstacles,
        "intersections": intersections,
        "validation": {
            "original_osm_building_positions_reused": False,
            "road_setback_from_asphalt": SIDEWALK + SETBACK,
            "minimum_building_gap": BUILDING_GAP,
            "building_count": len(placed),
            "pedestrian_zone_count": len(zones),
        },
    }
    # Validate the actual output, not just the candidate generator.
    for record in placed:
        assert rect_road_clear(record, roads), record["id"]
        assert rect_water_clear(record, water), record["id"]
        for other in placed:
            if record is not other:
                assert not rects_overlap(record, other), (record["id"], other["id"])
    for zone in zones:
        route = [tuple(point) for point in zone["route"]]
        assert len(route) >= 3
        assert all(segment_safe(route[index], route[(index + 1) % len(route)], roads, water, placed, obstacles) for index in range(len(route))), zone["id"]
    OUTPUT_PATH.write_text(json.dumps(rounded(output), ensure_ascii=False, indent=2) + "\n")
    print(json.dumps({"roads": len(roads), "buildings": len(placed), "zones": len(zones), "intersections": len(intersections), "output": str(OUTPUT_PATH)}, ensure_ascii=False))


if __name__ == "__main__":
    main()
