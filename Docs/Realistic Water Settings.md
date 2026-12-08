# Realistic water settings

Realistic water can be customized per route with STF files in:

```
<route>\OpenRails\ENVFILES\
```

Create `Defaultwater-settings.dat` for route-wide defaults. Water textures named
in a settings file must be placed in:

```
<route>\OpenRails\ENVFILES\TEXTURES\
```

Texture entries are file names, not paths. When an entry is omitted, Open Rails
uses the built-in realistic-water texture (or the water surface from the route's
environment file).

## Default settings

The root block is `Water_Settings`. You can copy this template into
`Defaultwater-settings.dat` and change the values you want. These are the
built-in numeric defaults. Texture entries are omitted so the route's existing
water texture or the built-in textures continue to be used.

```text
SIMISA@@@@@@@@@@JINX0t1t______

Water_Settings (
    Flow_Direction ( 1 1 )
    Flow_Speed ( 0.05 )
    UV_Scale ( 0.3125 )
    Distortion_Scale ( 0.01 )
    Wave_Distortion_Scale ( 0.01 )
    Normal_Strength ( 1.2 )
    Reflection_Edge_Fade ( 0.04 )
    Reflection_Height_Offset ( 0.25 )
    Reflection_Blur_Base ( 0.002 )
    Reflection_Blur_Roughness ( 0.006 )
    Base_Color_Mix ( 0.45 )
    No_Reflection_Brightness ( 0.45 )
    Reflection_Strength ( 0.45 )
    Reflection_Fresnel_Strength ( 0.32 )
    Roughness_Blur_Mix ( 0.65 )
    Fresnel_Bias ( 0.02 )
    Fresnel_Strength ( 0.98 )
    Fresnel_Power ( 5 )
    Sun_Glint_Power ( 96 )
    Sun_Glint_Strength ( 0.18 )
    Sun_Glint_Roughness ( 0.24 )
    Alpha ( 0.98 )
    Bottom_Depth ( 3 )
)
```

To use custom textures, add any of these optional entries inside
`Water_Settings`:

```text
Surface_Texture ( "river.dds" )
Base_Texture ( "water-base.dds" )
Roughness_Texture ( "water-roughness.dds" )
Normal_Texture ( "water-normal.dds" )
Distortion_Texture ( "water-distortion.dds" )
Bottom_Texture ( "water-bottom.dds" )
```

Texture values are file names, not paths; put the files in
`OpenRails\ENVFILES\TEXTURES`. `Surface_Texture` replaces the route environment
water texture for the reflective layer. The other entries replace their
corresponding realistic-water maps.

`Reflection_Height_Offset` raises the reflection plane above the water surface,
in metres. The default is `0.25`; set it to `0` to disable the offset.

`Flow_Direction` is an X/Z offset direction; `(1 0)` flows along X and `(0 1)`
flows along Z. Negative values reverse the direction. The default `(1 1)` flows
along both axes. `Flow_Speed` controls the animation rate.

## Per-tile settings

To select another settings file for a single world tile, add this token to that
tile's world file (`WORLD\w±xxxxxx±xxxxxx.w`):

```text
ORTSWaterSettings ( "Dirty-Watersettings.dat" )
```

The named file is resolved in `OpenRails\ENVFILES`. The token applies to water
on that tile only; tiles without it use `Defaultwater-settings.dat`. The
realistic-water option must be enabled in Open Rails for these settings to be
used.

## Terrain puddles

**Terrain puddles** is available under **Options > Experimental** and is on by
default for new settings. While raining, it uses the black areas of the built-in
`Puddles.dds` mask for dark patches with environment and sun reflections; white
areas remain dry. Puddles also reflect the scene, including trains, buildings,
and sky, with subtle distortion, within 200 m of the camera. The scene
reflection is rendered at half resolution. Beyond that, puddles retain their
environment and sun reflections as they fade out between 200 m and 500 m. The
effect is rendered directly on the terrain surface, so it does not cover
scenery objects. It is limited to nearly level ground, follows rain intensity,
and is disabled during snow.

Reflective water calculates a reflection height for each visible water tile;
tiles at exactly the same height share a reflection pass. Tile height is
averaged from its four water corners. Routes with many visible water tiles at
different heights may require more rendering work. Water reflections use full
resolution within 300 m of the camera and half resolution farther away.
