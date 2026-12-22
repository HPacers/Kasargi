# KASARGI

Godot 4.5.1 project for the KASARGI open-world mobile game.

## Current status

This repository contains a playable vertical slice, not a finished AAA game. It includes a main menu with New Game/Continue, an OpenStreetMap-derived 3D city with northern central, surrounding and southern villa districts, animated clothed humanoid player and NPCs, patrolling pedestrians, varied player and AI vehicles, a main quest chain, five branching side quests, dialogue, four 3D interiors, enlarged touch controls, a minimap, a full-screen pan/zoom map, functional graphics/audio/camera/gameplay settings, save/load, synthesized audio and Android export configuration.

The city uses OpenStreetMap data for Kasargi near Chelyabinsk for road corridors, water bodies and attribution. `tools/generate_city_layout.py` smooths each centerline with a centripetal Catmull-Rom curve (alpha 0.5), then generates deterministic roadside lots by arc length and road normals. Buildings are original procedural GLB assets from `tools/generate_kasargi_assets.py`, not ready-made building shells. Each lot stores its footprint, yaw, native bounds, entrance, four-meter asphalt setback and two-meter minimum gap; runtime collision boxes use those same dimensions. Road surfaces are continuous indexed ribbon meshes with intersection pads, not one road asset per turn. Recessed transparent windows have geometric interior rooms behind them for real parallax. Pedestrians are restricted to generated safe zones and validated patrol segments that avoid roads, buildings, water and the fountain. The upper district concentrates the main quests and dense traffic; the southern district is quieter and intended mainly for exploration. Characters combine a rigged base body with separate CC0 clothing and hairstyle meshes. Vehicles use the CC0 Quaternius Realistic Car Pack alongside other CC0 models. The visual style remains stylized low-poly: photorealistic AAA art, a full campaign, production-scale optimization and device-tested performance are not claimed.

## Run

Open the project in Godot 4.5.1 or newer and run `scenes/main.tscn`.

Desktop controls:

- WASD or arrow keys: move
- Shift: run
- Mouse drag: rotate camera
- E or Enter: interact
- F: enter/exit a vehicle
- Escape: pause
- F5/F9: save/load

Touch controls are provided by the on-screen joystick and buttons. Camera rotation uses screen drag. Tap the minimap to open the full-screen map; drag to pan, use the wheel or a pinch gesture to zoom, and use **К игроку** to recenter.

The project is configured for landscape Android play with an expanding stretch aspect ratio.

## Project structure

- `scenes/`: main menu, main, player, NPC, vehicle, building and HUD scenes
- `scripts/`: world generation, road geometry, pedestrian safety network, shared city map data, player, camera, NPCs, vehicles, quests, UI, audio and settings
- `tools/generate_city_layout.py`: reproducible smooth-road and roadside-lot generator
- `tools/generate_kasargi_assets.py`: original building GLB generator
- `assets/kasargi-original/`: original building assets, manifest and CC0 license
- `assets/data/kasargi_layout.json`: generated roads, footprints, landmarks and pedestrian zones
- `assets/kenney/`: CC0 models and original license files
- `assets/quaternius/`: CC0 humanoid characters and animation library
- `assets/audio/`: original synthesized audio cues
- `tests/smoke_test.gd`: headless gameplay smoke test
- `tests/map_controls_test.gd`: map, orientation and directional-control checks
- `tests/continue_test.gd`: save restoration and main-menu settings checks
- `tests/story_settings_test.gd`: clothing/hair animation, vehicles, interiors, all story branches and gameplay settings
- `tests/city_layout_test.gd`: smooth-road/ribbon geometry, exact footprint collisions, original asset bounds, geometric parallax structure and NPC road safety
- `export_presets.cfg`: Android ARM64 export preset
- `dist/KASARGI.apk`: signed debug APK when included in a delivery

## Validation

```bash
godot --headless --path . --editor --quit
godot --headless --path . --script res://tests/smoke_test.gd
godot --headless --path . --script res://tests/map_controls_test.gd
godot --headless --path . --script res://tests/continue_test.gd
godot --headless --path . --script res://tests/story_settings_test.gd
godot --headless --path . --script res://tests/city_layout_test.gd
```

The smoke test checks world/player creation, skeletal animation, movement, the complete Aina quest chain, save/load, the side quest, cafe entrance/exit and vehicle enter/exit/driving. The map/control test checks landscape settings, northern quest locations, wide roads, model facing, W/A/S/D directions, camera-relative movement, joystick input, vehicle steering, and full-screen map opening/panning/zooming. The continue test checks save restoration, main-menu save detection, and menu settings. The story/settings test checks all five branching quests and their proximity objectives, four interiors, OSM attribution, realistic vehicle models and wheel nodes, separate audio buses, HUD scaling, camera inversion, density settings, and actual outfit/hair skeleton animation. The layout test checks the Catmull-Rom data against runtime smoothing, continuous ribbon indices, exact collision/footprint transforms, native GLB bounds, transparent glass with geometric interiors, culling collision state, and every NPC/zone patrol segment. Headless tests do not verify visual appearance or Android device performance.

## Android build

Android export requires Godot 4.5.1 export templates, Java 17, Android platform-tools and build-tools. ETC2/ASTC texture compression is enabled in `project.godot` because Godot's headless Android exporter requires it.

```bash
godot --headless --path . --export-release Android build/KASARGI-unsigned.apk
apksigner sign --ks debug.keystore --ks-pass pass:android --key-pass pass:android \
  --out dist/KASARGI.apk build/KASARGI-unsigned.apk
apksigner verify --verbose dist/KASARGI.apk
```

The included APK is signed with a debug certificate and is intended for installation/testing, not public distribution.
