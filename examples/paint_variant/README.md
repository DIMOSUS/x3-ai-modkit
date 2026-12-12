# Paint variant through the surface shader

For x3rw engine commit `1912b4c4b`. Explained in [docs/shaders.md](../../docs/shaders.md), section 6 B. Needs the
content-shader sources and `x3shaderc`, which the release does not ship yet (docs/shaders.md, "Availability").

| File | Apply to the open shader sources |
|---|---|
| `surface_paint.patch` | `git apply` (or `patch -p1`) in the `shaders` folder: adds `g_PaintColor` and `Paint()` to `effects/surface.hlsli` |
| `surface.remap.add` | append to `effects/surface.remap`: rows for the effect name `argon_paint` / `argon_paint2s` |
| `game_effects.txt.add` | append to `effects/game_effects.txt` |

Then `x3shaderc --root <shaders>`, install `surface.*`, `surface_transparent.*` and `surface.remap` (docs/shaders.md,
section 2), and give a copy of a ship's body materials of effect `argon_paint`.

Status: the patch applies to that build's `surface.hlsli` and the tree compiles (`surface` and `surface_transparent`
rebuilt, 0 failed; `surface.desc` lists `g_PaintColor float4 rate=material`, so the rows' four values fit).
*Unverified in the game:* the look of the paint, and a body material that names `argon_paint`.
