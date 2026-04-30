# Construct Implementation Plan

## Project Goal

`Construct` is a Godot 4.6.1 personal prototype inspired by Minecraft mechanics and Create mod systems.

The goal is to build a small single-chunk/floating-island factory game foundation that behaves close enough to Minecraft 1.21.1 mechanics for Create-style blocks and machines to be implemented accurately over time.

This is not a direct public-ready Create mod port. Create code is MIT licensed, but Create assets are All Rights Reserved. Any copied Create assets must be treated as temporary private testing assets and replaced before any public release.

## Local References

Project root:

```powershell
Z:\abcd\construct
```

Local Create 1.21.1 dev repo:

```powershell
C:\Users\user\Downloads\Create-mc1.21.1-dev\Create-mc1.21.1-dev
```

Godot console validation:

```powershell
& 'Z:\Godot_v4.6.1-stable_win64.exe\Godot_v4.6.1-stable_win64_console.exe' --headless --path 'Z:\abcd\construct' --quit
& 'Z:\Godot_v4.6.1-stable_win64.exe\Godot_v4.6.1-stable_win64_console.exe' --headless --path 'Z:\abcd\construct' --quit-after 2
```

## Current Construct Foundation

Already implemented:

- Fixed 20 TPS simulation clock.
- Minecraft-style 24000-tick day counter.
- Integer block world using chunks with 16x16 X/Z footprint.
- Generated starter stack: grass at `y=0`, dirt at `y=-1`, stone at `y=-2`.
- Data-driven block IDs such as `minecraft:grass_block`.
- Generated face-culled chunk mesh renderer.
- Face texture slots on block definitions: `top`, `side`, `bottom`, `all`.
- Orthographic orbit camera locked to the starter chunk center.
- Minecraft-like block raycast selection.
- Left click breaks, middle click or `F` places against the selected face.
- Placement ghost preview.
- Save/load for world block data at `user://worlds/dev_world.json`.

Important rule: world data is the source of truth. Scenes and meshes must be generated from world/block/block-entity data, not manually arranged as gameplay state.

## Create Repo Core Findings

Create 6.0.11 for Minecraft 1.21.1 / NeoForge 21.1.219 is organized around these layers:

- Minecraft base layer: blocks, block states, items, item stacks, recipes, block entities, tick loop, neighbor updates, placement rules.
- Create registration layer: `AllBlocks`, `AllItems`, `AllBlockEntityTypes`, `AllRecipeTypes`.
- Block entity foundation: `SmartBlockEntity` owns initialization, ticking, lazy ticking, save/load, destruction, and attached behaviours.
- Behaviour composition: `BlockEntityBehaviour` lets machines add inventory, processing, filtering, display, belt input, or other reusable modules.
- Kinetics: `KineticBlockEntity`, `RotationPropagator`, `TorquePropagator`, and `KineticNetwork`.
- Processing: recipes share `ProcessingRecipe` with item inputs, fluid inputs, item outputs, fluid outputs, duration, heat condition, and probabilistic outputs.
- Logistics: belts use logical transported item records, not free physics objects.

Key Create files inspected:

- `AllBlocks.java`
- `AllItems.java`
- `AllBlockEntityTypes.java`
- `AllRecipeTypes.java`
- `content/kinetics/base/KineticBlockEntity.java`
- `content/kinetics/RotationPropagator.java`
- `content/kinetics/TorquePropagator.java`
- `content/kinetics/KineticNetwork.java`
- `foundation/blockEntity/SmartBlockEntity.java`
- `foundation/blockEntity/behaviour/BlockEntityBehaviour.java`
- `content/processing/recipe/ProcessingRecipe.java`
- `content/kinetics/belt/BeltBlockEntity.java`
- `content/kinetics/belt/transport/BeltInventory.java`
- `content/kinetics/belt/transport/TransportedItemStack.java`

## Architecture Mapping For Godot

Minecraft/Create concept to Construct implementation:

- `BlockPos` -> `Vector3i`.
- `Direction` -> six `Vector3i` directions plus named direction/axis helpers.
- `BlockState` -> `ConstructBlockState` with `block_id` and property dictionary.
- `Block` -> `ConstructBlockDefinition` plus placement/use/drop/render metadata.
- `BlockEntity` -> future `ConstructBlockEntity` stored by world position.
- `SmartBlockEntity` -> future base class with `initialize`, `tick`, `lazy_tick`, `read`, `write`, `destroy`.
- `BlockEntityBehaviour` -> future composable behaviour scripts.
- `ItemStack` -> future `ConstructItemStack` with `item_id`, `count`, and components/properties.
- `RecipeType` -> future recipe registry keyed by IDs such as `minecraft:crafting_shaped` and `create:milling`.
- `KineticBlockEntity` -> future kinetic block entity behaviour or subclass storing RPM/network/stress state.
- `TransportedItemStack` -> future belt item record with stack, belt position, previous position, side offset, lock flags, and processing state.

## Phase 1: Minecraft-Correct Substrate

Purpose: make base block/item/world mechanics reliable before Create systems depend on them.

Tasks:

- Add direction and axis helpers: `north`, `south`, `east`, `west`, `up`, `down`, `x`, `y`, `z`.
- Add block tags and item tags.
- Extend block definitions with `default_state`, state property schema, collision shape, outline shape, drops, tool requirements, replaceability, and placement callback metadata.
- Make `set_block()` run lifecycle hooks: destroy old block entity, set state, create new block entity, notify neighbors, and queue mesh rebuild.
- Add item registry, item definitions, and `ConstructItemStack`.
- Add player inventory/hotbar data model.
- Add shaped and shapeless crafting registry.
- Add block drops and item pickup.

Do not add Create machines in this phase except placeholder registrations needed to test the substrate.

## Phase 2: Block Entities And Behaviours

Purpose: match the structure Create uses for every meaningful machine.

Tasks:

- Add `ConstructBlockEntityRegistry`.
- Store block entities in `ConstructWorld` by `Vector3i`.
- Save/load block entity data alongside block states.
- Add base `ConstructBlockEntity` with:
  - `world`
  - `world_pos`
  - `block_state`
  - `initialized`
  - `lazy_tick_rate`
  - `lazy_tick_counter`
  - `read(data)`
  - `write()`
  - `initialize()`
  - `tick()`
  - `lazy_tick()`
  - `destroy()`
- Add `ConstructBlockEntityBehaviour` with:
  - `initialize`
  - `tick`
  - `lazy_tick`
  - `read`
  - `write`
  - `on_neighbor_changed`
  - `destroy`
- Add basic behaviours:
  - inventory behaviour
  - kinetic behaviour
  - processing behaviour
  - simple debug display behaviour

First test block entity should be a debug ticking block that increments a saved counter at 20 TPS.

## Phase 3: Asset And Model Pipeline

Purpose: support Create-like block shapes instead of only full cubes.

Tasks:

- Add a Minecraft JSON model loader for private testing assets.
- Support model fields:
  - `textures`
  - `elements`
  - `from`
  - `to`
  - per-face texture references
  - per-face UVs
  - simple element rotation
- Add blockstate variant selection based on block state properties such as `axis`, `facing`, `part`, and `waterlogged`.
- Keep renderer data-driven: model ID and block state select mesh generation.
- Keep copied Create textures/models isolated under a clearly private temporary folder.

Initial target models:

- `create:shaft`
- `create:cogwheel`
- `create:large_cogwheel`
- `create:gearbox`
- `create:creative_motor`
- `create:depot`
- `create:mechanical_press`
- `create:millstone`

## Phase 4: Kinetic MVP

Purpose: make the first real Create-like power network.

Core data for kinetic block entities:

- `speed`
- `source_pos`
- `network_id`
- `network_dirty`
- `update_speed`
- `capacity`
- `stress`
- `overstressed`
- `last_stress_applied`
- `last_capacity_provided`

Implement in this order:

1. `create:creative_motor`
   - Directional block.
   - Provides generated RPM.
   - Default speed can match Create's `16 RPM` debug default.
   - Max allowed speed should respect Create's `256 RPM` max.

2. `create:shaft`
   - Axis block.
   - Has shaft connection toward faces on the same axis.
   - Transfers rotation at `1x`.

3. `create:cogwheel`
   - Axis block.
   - Small cog to adjacent small cog reverses speed with `-1x`.

4. `create:large_cogwheel`
   - Axis block.
   - Large to small transfers `-2x` or `-0.5x` depending on direction.
   - Large cog adds diagonal propagation locations.

5. `create:gearbox`
   - Axis block.
   - Has shafts toward faces not on its own axis.
   - Direction modifiers depend on incoming source face.

6. `KineticNetwork`
   - Tracks source members and normal members.
   - Capacity = sum source capacity multiplied by absolute speed.
   - Stress = sum member stress multiplied by absolute speed.
   - Overstress when `stress > capacity`.

7. `RotationPropagator`
   - Finds connected neighbors.
   - Propagates generated source speed through valid kinetic connections.
   - Handles removed sources by clearing dependent subnetworks and finding alternate sources.
   - Rejects incompatible opposite-speed connections.

## Phase 5: Basic Create Items, Blocks, And Recipes

Initial items:

- `create:andesite_alloy`
- `create:copper_sheet`
- `create:brass_ingot`
- `create:whisk`
- `create:belt_connector`
- `create:wrench`

Initial blocks:

- `create:andesite_casing`
- `create:shaft`
- `create:cogwheel`
- `create:large_cogwheel`
- `create:gearbox`
- `create:creative_motor`
- `create:depot`
- `create:belt`
- `create:millstone`
- `create:mechanical_press`
- `create:basin`
- `create:mechanical_mixer`

Initial recipes from Create data:

- Andesite alloy: andesite + iron nugget.
- Shaft: 2 andesite alloy -> 8 shafts.
- Cogwheel: shaft + plank.
- Large cogwheel: shaft + 2 planks.
- Andesite casing: andesite alloy applied to stripped log/wood.
- Belt connector: 6 dried kelp.
- Millstone: cogwheel + andesite casing + stone.
- Mechanical press: shaft + andesite casing + iron block.
- Depot: andesite alloy + andesite casing.
- Basin: andesite alloy pattern.
- Mechanical mixer: cogwheel + andesite casing + whisk.

## Phase 6: First Playable Create Loop

Target gameplay loop:

1. Place `creative_motor`.
2. Place shaft chain.
3. Attach millstone.
4. Insert processable item.
5. Millstone consumes input and produces recipe output based on RPM.
6. Add depot and mechanical press.
7. Item on depot can be pressed.
8. Add belts to move logical item records between machine positions.

Machine rules:

- Millstone processing speed should follow Create's style: `clamp(abs(speed / 16), 1, 512)`.
- Belt movement should follow Create's style: `speed / 480` blocks per tick.
- Machine should not process when effective speed is zero or overstressed.

## Phase 7: Belts And Logistics

Purpose: implement Create-style item movement accurately enough for factory basics.

Tasks:

- Add belt block placement using `belt_connector`.
- Add belt controller block entity.
- Store belt chain length, index, controller position, casing/cover flags later.
- Store transported items only on controller.
- Implement `ConstructTransportedItemStack`:
  - `stack`
  - `belt_position`
  - `previous_belt_position`
  - `side_offset`
  - `angle`
  - `inserted_at`
  - `inserted_from`
  - `locked`
  - `locked_externally`
  - `processing_type`
  - `processing_time`
- Implement item spacing so records do not overlap.
- Implement belt end behavior:
  - insert into next inventory if possible
  - eject to world item otherwise
  - stop if blocked

## Acceptance Tests Before Expanding Scope

Required tests before adding more Create blocks:

- Save/load keeps blocks, block entities, inventories, timers, and kinetic data.
- Breaking one shaft updates or stops the affected kinetic network.
- Opposite-speed sources conflict instead of silently merging.
- Overstress makes effective speed zero.
- Motor -> shaft -> shaft preserves RPM and sign.
- Motor -> small cog -> small cog reverses sign.
- Large cog -> small cog applies the correct 2x or 0.5x ratio.
- Gearbox changes axis and sign according to connected face.
- Millstone does not process at zero speed.
- Millstone processes faster at higher RPM.
- Depot stores exactly one visible item stack.
- Press processes an item on depot only when powered.
- Belt moves item records at 20 TPS and persists them through save/load.

## Implementation Discipline

- Work one mechanic at a time.
- Do not build broad diorama/player/AI/factory features until the base systems are stable.
- Prefer data registries and generated visuals over scene-authored gameplay state.
- Every new persistent system must be covered by save/load before it is used by gameplay.
- Every Create-like mechanic should cite the Create file or generated recipe data it was based on in code comments or docs.
- Validate with the Godot console after code changes.
