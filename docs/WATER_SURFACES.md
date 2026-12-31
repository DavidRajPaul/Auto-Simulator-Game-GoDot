# Chennai water — mobile-first quality contract
The existing PR #182 keeps the same water body outlines, barriers, collision and flood gameplay. Inland remains one mesh, with UV.x = metres from the bank, UV.y = kind (0 canal, 1 river, 2 pond, 3 tank). Marina is one clipped 32 m grid mesh, body kind 4. All are visual only. The mesh is constructed once at city load, not per chunk activation. One world-water controller publishes shared rain, night and sky colour values; Wind.gd continues to own wind_dir and wind_strength for water, trees and other foliage.

## Quality tiers and performance
| Tier | Shader | Work |
|---|---|---|
| Low | water_lowpoly / marina_sea | Static opaque colour, baked depth gradient, Fresnel, no sampled noise, no displacement or animated rain |
| Medium | same opaque shader | Two vertex Gerstner components, amplitude fades with camera distance, one texture sample (existing ground_detail atlas), optional procedural rain rings, shoreline-distance foam, analytic sky-colour Fresnel |
| High (explicit opt-in) | water_advanced | Medium + screen and reverse-Z depth, refractive UV offset with depth rejection, dual scrolling noise caustics, optional mirrored-camera viewport |
High graphics alone defaults to Medium water; set Project Settings > General > Advanced Settings > namma_auto/water_high_enabled=true to allow High when graphics=High (2). Advanced-only uniforms are compiled out of the two opaque wrappers; a false uniform alone cannot prevent a screen copy. Optional planar: namma_auto/water_planar_enabled=true; one 640-pixel-wide SubViewport at 8 Hz, only near the water bounds, excludes water layer 20. It mirrors one horizontal plane (-0.02 m); it is not an oblique-clipped reflection, underwater objects may appear, snapshots may lag. Keep off on phones until measured. The sky fallback is analytic sky-colour Fresnel, not a dynamic skybox cubemap; existing Atmosphere intentionally disables real-time radiance. No FPS or mobile cost guarantee.

## Presets (Resources, defaults; world inland batches kind-specific colours)
| Parameter | Marina | Tank | Cooum | Road puddle |
|---|---|---|---|---|
| Resource | water_ocean.tres | water_tank.tres | water_river.tres | water_puddle.tres |
| Kind | 4 | 3 | 1 | transparent puddle adapter |
| Wave height m | 0.28 | 0.025 | 0.065 | 0 |
| Wavelength m | 128 | 16 | 18 | — |
| Speed | 1.15 | 0.45 | 0.65 | 1.2 ring rate |
| Depth ramp m from bank | 45 | 5 | 7 | transparent muddy water |
| Foam width m | 5 | 0.35 | 0.6 | quest flood uses existing feathered wet edge |
| Foam strength | 0.75 | 0.18 | 0.30 | — |
| Fresnel | 0.55 | 0.40 | 0.40 | 0.30 |
| Caustic strength High | 0.30 | 0.30 | 0.30 | off |
| Rain response | 0.30 | 0.70 | 0.80 | procedural rings, 1.8 cells/m |
| Bioluminescence | 0 default, 0.85 optional | 0 | 0 | 0 |
Colors are source_color sRGB inputs. Tank green, urban river olive-teal, ocean coastal turquoise to blue, roads muddy brown. Actual underwater scenery is required for credible refraction and caustics; there is no real depth/bathymetry in OSM. The High shader blends actual depth only near the baked shore to avoid interpreting a uniform ground plane as shallow water everywhere.

## Inspector
1. Add MeshInstance3D (or select an imported OSM polygon). Use ArrayMesh data from the generator: UV.x stores true distance from the shore, UV.y water kind. A procedural plane used for tests must provide these UVs too; stock PlaneMesh normalized UVs are not meaningful shore distances. For a rectangular experimental surface, author a subdivided mesh and bake min distance to its four edges into UV.x.
2. Set MeshInstance3D > Material Override > Load > assets/materials/water_ocean.tres etc. For a standalone fixed body use the tank/river preset, not the mixed inland preset. Keep Cast Shadow off. Set VisualInstance3D > Layers to layer 20; main camera renders all layers. For gameplay material duplication and tier selection use WaterEnvironmentController.make_material.
3. Inland vertices are ~4 m apart; use wavelength at least 4× vertex spacing. Marina grid is 32 m, wavelength 128 m. For a close standalone 16 m wave use 2–4 m spacing, e.g. a 32 m PlaneMesh with Subdivide Width and Depth 15 plus baked shore UVs. Do not subdivide every 250 m terrain tile. For displaced meshes set Extra Cull Margin above the maximum crest.
4. Shader Parameters > quality_tier = Low/Medium or choose High shader only on an explicit advanced material copy. Toggles: displacement_enabled, gerstner_enabled, foam_enabled, ripple_enabled, rain_enabled, reflection_enabled, depth_fade_enabled, refraction_enabled, caustics_enabled and night_bioluminescence. A calm tank uses low amplitude; do not use offshore wavelength there.
5. In Project Settings > Shader Globals confirm wind_dir, wind_strength, rain_intensity, water_night_factor and water_sky_colour exist. WaterEnvironmentController is already in main_chennai.tscn. For a custom scene provide these globals via its controller. Bioluminescence is optional on the ocean only and is multiplied by night; leave off for ordinary Chennai nights.
6. Godot 4.5.1 Mobile / Compatibility need no separate “enable depth texture” checkbox. High shader uses hint_depth_texture and hint_screen_texture; the opaque scene is copied before transparents. It cannot see other transparent objects. Depth texture is reverse-Z and uses renderer-specific NDC reconstruction. No normal-roughness texture (Forward+ only).

## Verification
Run Godot 4.5.1 headless import, tests/run_water_surface_tests.tscn and existing phases, perf probe and APK/AAB CI. The water-specific visual job renders actual city views in Compatibility (Low, Medium noon/sunset/night, rain, High, optional bioluminescence) and Mobile High. The screenshots are not phone measurements. Initial local isolated Godot 4.8 checks: 37/0; ocean 16,083 triangles, 254 ms host build. Local shader rasterization and actual Android performance not yet verified. Target 150 draw calls / 60 FPS, not a claim. High reflection may exceed the draw budget; keep opt-in.
