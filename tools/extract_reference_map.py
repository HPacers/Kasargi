#!/usr/bin/env python3
"""Vectorize the user-supplied Kasargi reference map using only Python stdlib."""
from __future__ import annotations

import json
import math
import struct
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
IMAGE_PATH = ROOT / "assets/data/kasargi_reference.png"
OUTPUT_PATH = ROOT / "assets/data/kasargi_reference.json"
KASARGI_PIXEL = (210.0, 520.0)
GAME_SCALE = 1.8
CORE_CLIP = 260.0


def load_png(path: Path):
    data = path.read_bytes()
    position = 8
    compressed = b""
    while position < len(data):
        size = struct.unpack(">I", data[position:position + 4])[0]
        kind = data[position + 4:position + 8]
        chunk = data[position + 8:position + 8 + size]
        position += size + 12
        if kind == b"IHDR":
            width, height, depth, color, _, _, interlace = struct.unpack(">IIBBBBB", chunk)
            if depth != 8 or color not in (2, 6) or interlace != 0:
                raise ValueError("Expected a non-interlaced RGB/RGBA8 PNG")
        elif kind == b"IDAT":
            compressed += chunk
    channels = 4 if color == 6 else 3
    stride = width * channels
    raw = zlib.decompress(compressed)
    rows = []
    previous = [0] * stride
    offset = 0
    for _ in range(height):
        filter_type = raw[offset]
        offset += 1
        current = list(raw[offset:offset + stride])
        offset += stride
        for index in range(stride):
            left = current[index - channels] if index >= channels else 0
            above = previous[index]
            upper_left = previous[index - channels] if index >= channels else 0
            if filter_type == 1:
                current[index] = (current[index] + left) & 255
            elif filter_type == 2:
                current[index] = (current[index] + above) & 255
            elif filter_type == 3:
                current[index] = (current[index] + ((left + above) // 2)) & 255
            elif filter_type == 4:
                estimate = left + above - upper_left
                dl = abs(estimate - left)
                da = abs(estimate - above)
                du = abs(estimate - upper_left)
                predictor = left if dl <= da and dl <= du else (above if da <= du else upper_left)
                current[index] = (current[index] + predictor) & 255
        rows.append([tuple(current[index:index + channels]) for index in range(0, stride, channels)])
        previous = current
    return width, height, rows


def is_road(pixel):
    red, green, blue, *_ = pixel
    return 65 <= red <= 190 and green > red + 8 and blue > green + 5 and blue > red + 20 and not (red < 50 and blue > 80)


def is_water(pixel):
    red, green, blue, *_ = pixel
    return blue > 70 and blue > red + 40 and green > red + 25 and red < 60


def largest_component(mask, width, height):
    remaining = {(x, y) for y in range(height) for x in range(width) if mask[y][x]}
    best = set()
    while remaining:
        start = remaining.pop()
        component = {start}
        stack = [start]
        while stack:
            x, y = stack.pop()
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    point = (x + dx, y + dy)
                    if point in remaining:
                        remaining.remove(point)
                        component.add(point)
                        stack.append(point)
        if len(component) > len(best):
            best = component
    return best


def neighbors(point, pixels):
    x, y = point
    return [(x + dx, y + dy) for dy in (-1, 0, 1) for dx in (-1, 0, 1) if (dx or dy) and (x + dx, y + dy) in pixels]


def skeletonize(pixels):
    pixels = set(pixels)
    while True:
        changed = False
        for step in (0, 1):
            remove = []
            for x, y in pixels:
                p2 = (x, y - 1) in pixels
                p3 = (x + 1, y - 1) in pixels
                p4 = (x + 1, y) in pixels
                p5 = (x + 1, y + 1) in pixels
                p6 = (x, y + 1) in pixels
                p7 = (x - 1, y + 1) in pixels
                p8 = (x - 1, y) in pixels
                p9 = (x - 1, y - 1) in pixels
                sequence = [p2, p3, p4, p5, p6, p7, p8, p9, p2]
                transitions = sum(sequence[index] == 0 and sequence[index + 1] == 1 for index in range(8))
                count = sum(sequence[:8])
                if not 2 <= count <= 6 or transitions != 1:
                    continue
                if step == 0:
                    condition = not (p2 and p4 and p6) and not (p4 and p6 and p8)
                else:
                    condition = not (p2 and p4 and p8) and not (p2 and p6 and p8)
                if condition:
                    remove.append((x, y))
            if remove:
                changed = True
                pixels.difference_update(remove)
        if not changed:
            return pixels


def edge_key(a, b):
    return (a, b) if a < b else (b, a)


def trace_graph(pixels):
    nodes = {point for point in pixels if len(neighbors(point, pixels)) != 2}
    clusters = {}
    cluster_pixels = []
    for node in nodes:
        if node in clusters:
            continue
        cluster_index = len(cluster_pixels)
        cluster = {node}
        clusters[node] = cluster_index
        stack = [node]
        while stack:
            current = stack.pop()
            for following in neighbors(current, nodes):
                if following not in clusters:
                    clusters[following] = cluster_index
                    cluster.add(following)
                    stack.append(following)
        cluster_pixels.append(cluster)
    centers = [(sum(point[0] for point in cluster) / len(cluster), sum(point[1] for point in cluster) / len(cluster)) for cluster in cluster_pixels]
    visited = set()
    paths = []

    def walk_from_cluster(cluster_index, node, following):
        edge_key(node, following)
        if edge_key(node, following) in visited:
            return None
        visited.add(edge_key(node, following))
        path = [following]
        previous, current = node, following
        while current not in nodes:
            candidates = [point for point in neighbors(current, pixels) if point != previous and edge_key(current, point) not in visited]
            if len(candidates) != 1:
                return None
            next_point = candidates[0]
            visited.add(edge_key(current, next_point))
            path.append(next_point)
            previous, current = current, next_point
        other_cluster = clusters[current]
        if other_cluster == cluster_index:
            return None
        return [centers[cluster_index]] + path + [centers[other_cluster]]

    for cluster_index, cluster in enumerate(cluster_pixels):
        for node in cluster:
            for following in neighbors(node, pixels):
                if following in nodes:
                    continue
                path = walk_from_cluster(cluster_index, node, following)
                if path is not None and path_length(path) >= 3.0:
                    paths.append(path)
    if not nodes:
        visited = set()
        for point in pixels:
            for following in neighbors(point, pixels):
                if edge_key(point, following) in visited:
                    continue
                path = [point, following]
                visited.add(edge_key(point, following))
                previous, current = point, following
                while current != point:
                    candidates = [next_point for next_point in neighbors(current, pixels) if next_point != previous and edge_key(current, next_point) not in visited]
                    if len(candidates) != 1:
                        break
                    next_point = candidates[0]
                    visited.add(edge_key(current, next_point))
                    path.append(next_point)
                    previous, current = current, next_point
                if len(path) > 2:
                    paths.append(path)
    return paths


def merge_graph_paths(paths):
    paths = [list(path) for path in paths if len(path) >= 2]
    while True:
        endpoints = {}
        for index, path in enumerate(paths):
            endpoints.setdefault(path[0], []).append((index, 0))
            endpoints.setdefault(path[-1], []).append((index, 1))
        merge = None
        for point, incidents in endpoints.items():
            if len(incidents) == 2 and incidents[0][0] != incidents[1][0]:
                merge = (point, incidents)
                break
        if merge is None:
            return paths
        _, incidents = merge
        (first_index, first_end), (second_index, second_end) = incidents
        first = paths[first_index]
        second = paths[second_index]
        if first_end == 0:
            first.reverse()
        if second_end == 1:
            second.reverse()
        merged = first + second[1:]
        paths = [path for index, path in enumerate(paths) if index not in (first_index, second_index)]
        paths.append(merged)


def perpendicular_distance(point, start, end):
    dx, dy = end[0] - start[0], end[1] - start[1]
    if dx == 0 and dy == 0:
        return math.dist(point, start)
    return abs(dy * point[0] - dx * point[1] + end[0] * start[1] - end[1] * start[0]) / math.hypot(dx, dy)


def rdp(points, epsilon=1.4):
    if len(points) <= 2:
        return points
    maximum = 0.0
    index = 0
    for candidate in range(1, len(points) - 1):
        current = perpendicular_distance(points[candidate], points[0], points[-1])
        if current > maximum:
            maximum = current
            index = candidate
    if maximum > epsilon:
        left = rdp(points[:index + 1], epsilon)
        right = rdp(points[index:], epsilon)
        return left[:-1] + right
    return [points[0], points[-1]]


def path_length(points):
    return sum(math.dist(a, b) for a, b in zip(points, points[1:]))


def transform(point):
    return ((point[0] - KASARGI_PIXEL[0]) * GAME_SCALE, (point[1] - KASARGI_PIXEL[1]) * GAME_SCALE)


def inside_interval(a, b, bound=CORE_CLIP):
    enter, leave = 0.0, 1.0
    for axis in (0, 1):
        origin = a[axis]
        delta = b[axis] - a[axis]
        if abs(delta) < 1e-9:
            if origin < -bound or origin > bound:
                return None
            continue
        first = (-bound - origin) / delta
        second = (bound - origin) / delta
        if first > second:
            first, second = second, first
        enter = max(enter, first)
        leave = min(leave, second)
        if enter > leave:
            return None
    return enter, leave


def clip_core(points):
    pieces = []
    current = []

    def flush():
        nonlocal current
        if path_length(current) > 1.0:
            pieces.append(current)
        current = []

    for a, b in zip(points, points[1:]):
        interval = inside_interval(a, b)
        if interval is None:
            outside = [(a, b)]
        else:
            enter, leave = interval
            outside = []
            if enter > 0.0001:
                outside.append((a, (a[0] + (b[0] - a[0]) * enter, a[1] + (b[1] - a[1]) * enter)))
            if leave < 0.9999:
                outside.append(((a[0] + (b[0] - a[0]) * leave, a[1] + (b[1] - a[1]) * leave), b))
        for start, end in outside:
            if current and math.dist(current[-1], start) > 0.01:
                flush()
            if not current:
                current = [start, end]
            else:
                current.append(end)
        if interval is not None:
            flush()
    flush()
    return pieces


def extract_roads(width, height, rows):
    mask = [[is_road(pixel) for pixel in row] for row in rows]
    component = largest_component(mask, width, height)
    skeleton = skeletonize(component)
    paths = merge_graph_paths(trace_graph(skeleton))
    roads = []
    for path in paths:
        if path_length(path) < 5.0:
            continue
        simplified = rdp(path)
        if len(simplified) < 2:
            continue
        transformed = [transform(point) for point in simplified]
        for piece in clip_core(transformed):
            piece = rdp(piece, 0.35)
            if len(piece) < 2:
                continue
            main_road = path_length(path) > 100.0
            roads.append({
                "name": "Референсная трасса" if main_road else "Улица референсной карты",
                "ref": "USER_REFERENCE",
                "type": "primary" if main_road else "residential",
                "width": 16.0 if main_road else 10.0,
                "points": [[round(point[0], 3), round(point[1], 3)] for point in piece],
                "source": "kasargi_reference.png",
            })
    return roads


def polygon_area(points):
    return abs(sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(points, points[1:] + points[:1]))) * 0.5


def extract_water_contours(component):
    edges = set()
    for x, y in component:
        if (x, y - 1) not in component:
            edges.add(((x, y), (x + 1, y)))
        if (x + 1, y) not in component:
            edges.add(((x + 1, y), (x + 1, y + 1)))
        if (x, y + 1) not in component:
            edges.add(((x + 1, y + 1), (x, y + 1)))
        if (x - 1, y) not in component:
            edges.add(((x, y + 1), (x, y)))
    outgoing = {}
    for edge in edges:
        outgoing.setdefault(edge[0], []).append(edge)
    unused = set(edges)
    contours = []
    while unused:
        edge = next(iter(unused))
        start = edge[0]
        loop = []
        while edge in unused:
            unused.remove(edge)
            loop.append(edge[0])
            candidates = [candidate for candidate in outgoing.get(edge[1], []) if candidate in unused]
            if not candidates:
                break
            edge = candidates[0]
        if len(loop) < 4:
            continue
        simplified = rdp(loop + [loop[0]], 1.8)[:-1]
        if len(simplified) >= 3 and polygon_area(simplified) > 500.0:
            contours.append(simplified)
    return contours


def extract_water(width, height, rows):
    core_min_x = KASARGI_PIXEL[0] - CORE_CLIP / GAME_SCALE
    core_max_x = KASARGI_PIXEL[0] + CORE_CLIP / GAME_SCALE
    core_min_y = KASARGI_PIXEL[1] - CORE_CLIP / GAME_SCALE
    core_max_y = KASARGI_PIXEL[1] + CORE_CLIP / GAME_SCALE
    mask = [[is_water(pixel) and not (core_min_x <= x <= core_max_x and core_min_y <= y <= core_max_y) for x, pixel in enumerate(row)] for y, row in enumerate(rows)]
    remaining = {(x, y) for y in range(height) for x in range(width) if mask[y][x]}
    components = []
    while remaining:
        start = remaining.pop()
        component = {start}
        stack = [start]
        while stack:
            x, y = stack.pop()
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    point = (x + dx, y + dy)
                    if point in remaining:
                        remaining.remove(point)
                        component.add(point)
                        stack.append(point)
        if len(component) > 1000:
            components.append(component)
    contours = []
    for component in components:
        contours.extend(extract_water_contours(component))
    result = []
    for contour in contours:
        transformed = [transform(point) for point in contour]
        result.append([[round(point[0], 3), round(point[1], 3)] for point in transformed])
    return result


def main():
    width, height, rows = load_png(IMAGE_PATH)
    roads = extract_roads(width, height, rows)
    water = extract_water(width, height, rows)
    label_positions = {
        "Абдырова": (120, 25),
        "Илимбетова": (570, 55),
        "Кисегачинский": (120, 250),
        "Касарги": (215, 585),
        "Ключёвка": (575, 505),
        "Долгодеревенское": (900, 505),
    }
    labels = []
    for name, point in label_positions.items():
        transformed = transform(point)
        labels.append({"text": name, "position": [round(transformed[0], 3), round(transformed[1], 3)], "kind": "village"})
    output = {
        "source": "assets/data/kasargi_reference.png",
        "source_note": "User-supplied reference map; road and water geometry vectorized from the image.",
        "transform": {"kasargi_pixel": list(KASARGI_PIXEL), "game_scale": GAME_SCALE, "core_clip": CORE_CLIP},
        "roads": roads,
        "water": water,
        "labels": labels,
    }
    OUTPUT_PATH.write_text(json.dumps(output, ensure_ascii=False, indent=2) + "\n")
    print(json.dumps({"roads": len(roads), "water": len(water), "labels": len(labels), "output": str(OUTPUT_PATH)}, ensure_ascii=False))


if __name__ == "__main__":
    main()
