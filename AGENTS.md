# Construct Agent Notes

## Project Direction

`Construct` is a Godot 4.6.1 personal game prototype inspired by Minecraft mechanics and the Create mod's design style.

The goal is not to start with a pretty diorama. The goal is to build a Minecraft-like simulation foundation first, then add Create-like factory mechanics on top one system at a time.

Current design target:

- Fixed Minecraft-style simulation at 20 ticks per second.
- Minecraft-style day time of 24000 ticks.
- Block world built from integer grid positions.
- Chunk-first world model, starting from 16x16 chunk logic.
- Data-driven blocks with IDs such as `minecraft:grass_block`.
- Renderer reads from world data instead of manually placing gameplay blocks in scenes.
- Create-inspired mechanics plug into registries, block states, block entities, behaviours, recipes, and kinetic networks.

## Important Constraints

- Do not add broad gameplay features unless explicitly requested.
- Do not rebuild the diorama/player/factory scene without user approval.
- Work one mechanic at a time.
- Preserve the current architecture: simulation data first, visuals second.
- Create mod code may be studied because the code is MIT licensed.
- Create mod assets under `src/main/resources/assets/` are All Rights Reserved. Do not copy them into public-ready project assets.
- If temporary private placeholder assets are used later, keep them separated and documented.

## Local Paths

Project root:

```powershell
Z:\abcd\construct
```

Godot executables:

```powershell
Z:\Godot_v4.6.1-stable_win64.exe\Godot_v4.6.1-stable_win64.exe
Z:\Godot_v4.6.1-stable_win64.exe\Godot_v4.6.1-stable_win64_console.exe
```

Local Create 1.21.1 dev repo for reference:

```powershell
C:\Users\user\Downloads\Create-mc1.21.1-dev\Create-mc1.21.1-dev
```

## Validation Commands

Run these after code changes:

```powershell
& 'Z:\Godot_v4.6.1-stable_win64.exe\Godot_v4.6.1-stable_win64_console.exe' --headless --path 'Z:\abcd\construct' --quit
& 'Z:\Godot_v4.6.1-stable_win64.exe\Godot_v4.6.1-stable_win64_console.exe' --headless --path 'Z:\abcd\construct' --quit-after 2
```

Open editor:

```powershell
& 'Z:\Godot_v4.6.1-stable_win64.exe\Godot_v4.6.1-stable_win64.exe' --path 'Z:\abcd\construct'
```

## Current Implementation

Main scene:

```text
res://scenes/main.tscn
```

Entry script:

```text
res://scripts/main.gd
```

### Core Foundation (Phases 1–2)

- `res://scripts/core/simulation_clock.gd`
  - Fixed 20 TPS simulation clock.
  - Emits `simulation_tick`.
  - Tracks tick number and day time.

- `res://scripts/core/construct_direction.gd`
  - Direction and axis helpers: `north`, `south`, `east`, `west`, `up`, `down`.
  - Axis constants `x`, `y`, `z`.
  - `get_name()`, `from_name()`, `get_axis()`, `axis_vector()`, `directions_for_axis()`.

- `res://scripts/core/construct_block_definition.gd`
  - Block metadata: ID, display name, render model, solidity, face textures.
  - Default state, state property schema, collision/outline shape.
  - Drops, tool requirements, replaceability, placement metadata.
  - `is_full_cube` controls face culling: only full cubes cull neighboring block faces.
  - Block entity type reference.

- `res://scripts/core/construct_block_registry.gd`
  - Runtime block registry.

- `res://scripts/core/construct_block_state.gd`
  - Block ID plus property dictionary.
  - `with_property()` for immutable state updates.

- `res://scripts/core/construct_chunk.gd`
  - Stores block states in local chunk positions.
  - Current X/Z chunk size is 16.

- `res://scripts/core/construct_tag_registry.gd`
  - Block and item tags (e.g. `minecraft:mineable/shovel`, `minecraft:dirt`).

- `res://scripts/core/construct_item_definition.gd`
  - Item metadata: ID, display name, max stack size, place block ID.

- `res://scripts/core/construct_item_registry.gd`
  - Runtime item registry.

- `res://scripts/core/construct_item_stack.gd`
  - Item ID, count, and component properties.

- `res://scripts/core/construct_inventory.gd`
  - Slot-based inventory with hotbar selection.
  - Add, take, set, query stacks.

- `res://scripts/core/construct_world_item.gd`
  - World-dropped item record with position and stack.

- `res://scripts/core/construct_recipe_definition.gd`
  - Recipe type, input ingredients, output stacks, duration, heat.

- `res://scripts/core/construct_recipe_ingredient.gd`
  - Item or tag ingredient with count.

- `res://scripts/core/construct_recipe_registry.gd`
  - Runtime recipe registry.

- `res://scripts/core/construct_world.gd`
  - Owns block registry, block entity registry, item registry, tag registries, recipe registry, and player inventory.
  - Converts world positions to chunk/local positions.
  - `set_block()` runs lifecycle: destroy old block entity, set state, create new block entity, notify neighbors, queue mesh rebuild.
  - `place_block()` with item consumption and placement face logic.
  - `break_block()` with drop generation and inventory pickup.
  - World item spawning and pickup.
  - Ticks world time and block entities at 20 TPS.
  - Kinetic rebuild request/execution pipeline.
  - Can clear all chunk/block/item data for save reloads.

- `res://scripts/core/construct_world_serializer.gd`
  - Saves and loads world block data, block entity data, player inventory, and world items as JSON.
  - Current save path is `user://worlds/dev_world.json`.
  - Block entity data saved per-position with type and behaviour data.

### Block Entity System (Phase 2)

- `res://scripts/core/construct_block_entity.gd`
  - Base block entity with `setup`, `tick`, `lazy_tick`, `initialize`, `read`, `write`, `destroy`.
  - Owns composable behaviours by type.
  - `on_block_state_changed()` and `on_neighbor_changed()` forwarded to behaviours.
  - Lazy tick counter with configurable rate (default 10 ticks).

- `res://scripts/core/construct_block_entity_behaviour.gd`
  - Composable behaviour base class with `initialize`, `tick`, `lazy_tick`, `read`, `write`, `destroy`.
  - `on_block_changed()` and `on_neighbor_changed()` hooks.

- `res://scripts/core/construct_block_entity_registry.gd`
  - Maps type IDs to block entity scripts.
  - `create()` instantiates and calls `setup()`.

- `res://scripts/core/construct_debug_ticker_block_entity.gd`
  - Debug ticking block that increments a saved counter at 20 TPS.

- `res://scripts/core/behaviours/construct_debug_display_behaviour.gd`
  - Stores debug text lines for overlay display.

- `res://scripts/core/behaviours/construct_inventory_behaviour.gd`
  - Placeholder inventory behaviour.

- `res://scripts/core/behaviours/construct_processing_behaviour.gd`
  - Placeholder processing behaviour.

### Kinetic System (Phase 4)

- `res://scripts/core/behaviours/construct_kinetic_behaviour.gd`
  - Stores `speed`, `source_pos`, `network_id`, `capacity`, `stress`, `overstressed`, `speed_conflict`.
  - Stores per-block `generated_speed`, `max_speed`, `stress_impact`, `stress_capacity`.
  - `configure()` sets kinetic options from block type.
  - `reset_network_values()` and `apply_network_values()` for propagator rebuild cycle.
  - Full `read()`/`write()` serialization for all kinetic state.
  - `get_effective_speed()` returns 0 when overstressed.
  - `is_source()` checks for non-zero generated speed and positive stress capacity.
  - Requests kinetic rebuild on read, block change, and destroy. Normal neighbor edits do not force a rebuild by themselves.

- `res://scripts/core/construct_kinetic_block_entity.gd`
  - Extends `ConstructBlockEntity`.
  - Attaches `ConstructKineticBehaviour` and `ConstructDebugDisplayBehaviour`.
  - Per-block-type kinetic options:
    - `create:creative_motor`: generated speed ±16 RPM (sign from facing direction), stress capacity 16384, stress impact 0.
    - `create:millstone`: stress impact 4.
    - `create:mechanical_press`: stress impact 8.
    - Default (shaft, cogwheel, large cogwheel, gearbox): stress impact 0.
  - `_get_signed_generated_speed()` derives sign from facing direction.

- `res://scripts/core/construct_kinetic_network.gd`
  - Tracks `source_positions`, `member_positions`, `capacity`, `stress`.
  - `overstressed`, `speed_conflict`, `max_speed_exceeded` flags.
  - `add_member()` accumulates stress and capacity weighted by absolute speed.
  - `finalize()` sets overstressed flag.

- `res://scripts/core/construct_rotation_propagator.gd`
  - `rebuild()` collects all kinetic block entities, finds connected components via BFS.
  - Assigns speeds from sources through the network using speed modifiers.
  - Connection rules implemented:
    - **Shaft connection**: axis-aligned blocks with shaft towards the shared face, modifier 1x.
    - **Small cog to small cog**: adjacent on non-axis face, same rotation axis, modifier -1x.
    - **Large cog to small cog**: diagonal (distance² = 2) in the cog's plane, modifier -2x (large→small) or -0.5x (small→large).
    - **Large cog to large cog**: perpendicular axes, diagonal connection, sign depends on axis direction components.
    - **Gearbox**: `_get_axis_modifier()` applies direction-dependent sign changes for perpendicular shaft connections.
  - `_has_shaft_towards()` encodes per-block-type shaft face rules:
    - Shaft, cogwheel, large cogwheel: shaft on axis faces.
    - Gearbox: shaft on non-axis faces.
    - Creative motor: shaft on facing direction.
    - Millstone: shaft on bottom face only.
    - Mechanical press: shaft on facing axis faces.
  - Speed conflicts detected when multiple sources disagree.
  - Max speed exceeded flag when any member exceeds 256 RPM.

### Content Registration

- `res://scripts/content/construct_content.gd`
  - Registers block entity types: `construct:debug_ticker`, `create:kinetic`.
  - Registers items and blocks for:
    - `minecraft:grass_block`, `minecraft:dirt`, `minecraft:stone`.
    - `construct:debug_ticker`.
    - `create:shaft`, `create:cogwheel`, `create:large_cogwheel`, `create:gearbox`, `create:creative_motor`.
    - `create:depot`, `create:mechanical_press`, `create:millstone`.
  - Create blocks use state properties (`axis` or `facing`) with placement metadata.
  - `populate_starting_inventory()` gives all test blocks.
  - `ensure_debug_items()` adds missing debug/Create items to existing inventories.

### Rendering

- `res://scripts/rendering/block_world_renderer.gd`
  - Renders world block entries into one generated chunk mesh.
  - Culls hidden faces by checking neighboring block states.
  - Groups generated faces by texture material.
  - Reads each visible face texture from the block definition's face texture slots.
  - Uses nearest texture filtering.

- `res://scripts/rendering/minecraft_model_loader.gd`
  - Minecraft JSON model loader for private testing assets.
  - Supports `textures`, `elements`, `from`/`to`, per-face texture references, per-face UVs, simple element rotation.

### Camera

- `res://scripts/camera/orbit_camera.gd`
  - Orthographic orbit camera.
  - Target is locked to the current 16x16 chunk center.
  - Right mouse drag rotates.
  - Mouse wheel zooms.
  - Arrow keys rotate/pitch.
  - `Q` and `E` zoom.
  - Vertical mouse dragging was intentionally inverted per user preference.

### Input

- `res://scripts/input/block_picker.gd`
  - Block selection and simple editing.
  - Uses camera ray vs block AABBs from world data, not Godot physics collision.
  - Draws a yellow line outline around the selected block.
  - Shows a translucent placement ghost at the exact target cell.
  - Left click breaks the block currently under the cursor.
  - Middle click or `F` places the selected block type against the face currently under the cursor.
  - Right mouse is reserved for camera orbit only.
  - Number keys select placement block: `1` grass, `2` dirt, `3` stone.
  - Emits `world_edited` after changes; `main.gd` saves the world and rebuilds only dirty chunk meshes from world data.

### UI

- `res://scripts/ui/debug_overlay.gd`
  - Minimal HUD in top-right corner: tick count and selected block name.
  - Press `F3` to toggle the full debug panel.
  - Full panel has semi-transparent dark background with sections: world, selection, hotbar, kinetics, registry, controls.
  - Compact two-row hotbar display with selected slot indicator.

- `res://scripts/ui/hotbar_ui.gd`
  - Visual hotbar anchored to bottom-center of screen.
  - 9 slots with dark semi-transparent panel background.
  - Generates isometric 3D block preview icons via `SubViewport` at startup.
  - Each registered block gets a cube rendered from an isometric camera angle and captured as a texture.
  - Selected slot highlighted with gold border.
  - Stack count displayed in bottom-right corner of each slot.
  - Fallback hash-colored icons for blocks without textures.

## Current World Content

- One 16x16 single-chunk stack.
- Grass layer: `minecraft:grass_block` at `x=0..15`, `y=0`, `z=0..15`.
- Dirt layer: `minecraft:dirt` at `x=0..15`, `y=-1`, `z=0..15`.
- Stone layer: `minecraft:stone` at `x=0..15`, `y=-2`, `z=0..15`.

## Create Mod Architecture Notes

Use the local Create repo as an architectural reference, not as a direct port.

Important Create systems already inspected:

- `content/kinetics/base/KineticBlockEntity.java`
  - Stores RPM, source, network ID, stress, capacity, overstressed state.

- `content/kinetics/RotationPropagator.java`
  - Propagates shaft/cog/gear rotation through a network.

- `content/kinetics/KineticNetwork.java`
  - Tracks stress capacity and stress usage.

- `foundation/blockEntity/SmartBlockEntity.java`
  - Base ticking block entity with modular behaviours and lazy ticks.

- `foundation/blockEntity/behaviour/BlockEntityBehaviour.java`
  - Composable block entity behaviours.

- `content/processing/recipe/ProcessingRecipe.java`
  - Shared processing recipe model with inputs, outputs, duration, fluids, and heat.

- `content/kinetics/belt/transport/TransportedItemStack.java`
  - Belts store transported items as logical records with fractional belt positions, not as free physics entities.

- `content/contraptions/Contraption.java`
  - Contraptions are assembled local block collections with storage, actors, movement behaviours, and transforms.

## Completed Phases

### Phase 1: Minecraft-Correct Substrate ✅

- Direction and axis helpers.
- Block tags and item tags.
- Extended block definitions with default state, state property schema, collision/outline shape, drops, tool requirements, replaceability, placement metadata.
- `set_block()` lifecycle: destroy old block entity, set state, create new, notify neighbors, queue mesh rebuild.
- Item registry, item definitions, item stacks.
- Player inventory with hotbar.
- Block drops and item pickup.

### Phase 2: Block Entities And Behaviours ✅

- Block entity registry with type-to-script mapping.
- Block entities stored in `ConstructWorld` by `Vector3i`.
- Block entity data saved/loaded alongside block states.
- Base `ConstructBlockEntity` with initialize, tick, lazy tick, read, write, destroy.
- `ConstructBlockEntityBehaviour` with composable lifecycle hooks.
- Debug ticker block entity for testing.
- Debug display, inventory, kinetic, and processing behaviours.

### Phase 3: Asset And Model Pipeline ✅

- Minecraft JSON model loader (`minecraft_model_loader.gd`).
- Supports textures, elements, from/to, per-face texture references, per-face UVs, simple element rotation.

### Phase 4: Kinetic MVP ✅

- `ConstructKineticBehaviour` with full speed/stress/network state.
- `ConstructKineticBlockEntity` with per-block-type kinetic options.
- `ConstructKineticNetwork` with stress/capacity tracking and overstress detection.
- `ConstructRotationPropagator` with BFS propagation and speed conflict detection.
- Implemented kinetic blocks:
  - `create:creative_motor` — directional, 16 RPM, max 256, stress capacity 16384.
  - `create:shaft` — axis block, 1x shaft transfer.
  - `create:cogwheel` — small-to-small reversal at -1x.
  - `create:large_cogwheel` — large-to-small at -2x/-0.5x, diagonal propagation.
  - `create:gearbox` — perpendicular shaft routing with direction-dependent sign.
  - `create:millstone` — bottom shaft, stress impact 4.
  - `create:mechanical_press` — facing-axis shaft, stress impact 8.
- Validation tests all pass: shaft chain, cog reversal, gear ratios, gearbox output, stress/save-load.

## Next Recommended Milestones

Recommended next step (Phase 5):

1. Register initial Create items: `create:andesite_alloy`, `create:copper_sheet`, `create:brass_ingot`, `create:whisk`, `create:belt_connector`, `create:wrench`.
2. Register initial Create blocks: `create:andesite_casing`, `create:basin`, `create:mechanical_mixer`, `create:belt`.
3. Add crafting recipes from Create data (andesite alloy, shaft, cogwheel, etc.).

After that (Phase 6):

1. First playable Create loop: motor → shaft → millstone processing.
2. Depot + mechanical press item processing.
3. Belts for logical item movement.

Avoid adding player AI, house, crops, or broad factory mechanics until the base block/chunk/world systems are stable.
