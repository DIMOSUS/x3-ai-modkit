# Content shaders

Describes x3rw at engine build `1912b4c4b` (December 2026). Shader files of another build can differ: compare the
names below with the sources your build ships before acting on them.

x3rw renders with DirectX 12 (shader model 6.6, compiled by DXC). Its shaders are written in an **effect language**:
HLSL plus D3DX-style constructs (parameter blocks, selections, states, techniques). The **content shaders**, the ones
that draw what the game's models and materials name (ships, stations, asteroids, planets, moons, nebulae, particles,
weapon and engine effects), are meant to be open for modding. The **render shaders** (lighting, GI, reflections, ray
tracing, shadows, SSAO, fog, bloom, TAA, tone mapping, the HUD renderer, GPU culling) stay closed. A mod changes
content shaders; it cannot change render shaders.

**Availability at `1912b4c4b`: the release ships only the compiled set** (`<mod>\shaders\effects\`: descriptions,
DXIL, `surface.remap`, `aliases.txt`, `deployed_effects.txt`). The content-shader sources and `x3shaderc` are not part
of the release yet; how they will be published is not decided. Until they are, a mod can only edit `surface.remap`
of the compiled set (section 5: new effect names and material values for the existing surface shader). Sections 2,
3 and 6 B describe the workflow for when the sources and compiler are available.

Related: models and their materials - [scenes.md](scenes.md); folders and the mod folder - [game_layout.md](game_layout.md);
running the game with a mod - [testing.md](testing.md); HUD elements - [hud.md](hud.md).

## 1. What is open and what is closed

Source tree layout: `shaders\common\*.hlsli` (shared headers), `shaders\effects\<effect>.hlsl` (one effect per file),
`shaders\effects\<effect>.hlsli` (code shared by an opaque effect and its `_transparent` twin).

| Open (sources ship) | What it draws or provides |
|---|---|
| `effects/surface.hlsli`, `surface.hlsl`, `surface_transparent.hlsl` | the lit surface uber-shader: every ship, station, asteroid, glass (section 5) |
| `effects/surface.remap`, `game_effects.txt`, `aliases.txt` | which material values draw an original effect name; extra names; alias names |
| `effects/planet_v.*`, `planet_haze.hlsl`, `moon.*` | planets, their atmospheres, moons |
| `effects/nebula.*`, `nebulafog.hlsl`, `stardust.hlsl` | sector background, nebula fog, space dust |
| `effects/particles.*`, `effects_transparent.hlsl`, `effects.hlsli`, `engine_transparent.hlsl`, `engine.hlsli` | particles, weapon effects and bullets, engine glows |
| `effects/adeffects.*` | the original's `adeffects` materials: a textured overlay with the colour matrix, prelit |
| `effects/gui2d.*` | compiled and loaded, but the game draws `gui2d` materials (HUD panels, menus, monitor frames) with the closed HUD renderer: editing these files changes nothing on screen in build `1912b4c4b` |
| `effects/z_only.hlsl` | depth-only draws (`Z_Only_Alpha`, `Z_Only_Fast`) |
| `effects/example_*.hlsl` | language examples; the game does not load them |
| `common/x3.hlsli` (the prelude) and the three it includes: `x3_samplers.hlsli`, `x3_states.hlsli`, `x3_meshlets.hlsli` | the renderer interface every effect compiles against (section 3) |
| `common/x3_gbuffer.hlsli`, `common/x3_opaque_effect.hlsli`, `common/x3_legacy_pbr.hlsli` | the G-buffer an opaque effect writes, the prelit G-buffer pass of the old effects, the conversion of X3 materials to PBR values |
| `common/x3_instance_nodes.hlsli`, `ColorMatrix.hlsli`, `LightPoint__VS_INPUT.hlsli`, `VS_*.hlsli` | code shared by several content effects |

| Closed (compiled only) | |
|---|---|
| `effects/x3post.hlsl`, `common/lighting/*`, `x3_brdf`, `x3_clusters`, `x3_temporal`, `x3_bloom`, `x3_ray_surface`, `x3_ray_origin` | lighting resolve, GI, reflections, sun shadows, SSAO, sector fog, IBL, bloom, TAA |
| `effects/x3clusters.hlsl`, `ffx_a`, `ffx_spd` | light clusters, depth pyramid |
| `effects/x3scene_tasks.hlsl` | GPU draw lists |
| `effects/x3ui.hlsl`, `x3_aces2` | the HUD and GUI renderer, tone mapping, the final pass |

Read-only interfaces among the open files: the prelude, `x3_states.hlsli`, `x3_meshlets.hlsli`, `x3_gbuffer.hlsli`
and `x3_legacy_pbr.hlsli` describe data the closed shaders produce or consume. Changing them compiles, but the closed
shaders keep the release's version: a different G-buffer packing, record layout or PBR conversion breaks the picture
or makes it disagree with the ray-traced reflections and GI. Edit effect files; treat these headers as given.

## 2. Workflow

### Tools

- `x3shaderc.exe`: the offline compiler. It uses the game's own effect front-end, so it writes exactly the files the
  game reads. It must come from the same release as the game exe: a compiled description carries a policy hash, and
  the game refuses descriptions of another policy ("compiled with a different source/entry policy").
- `dxcompiler.dll` (DirectX Shader Compiler; `dxil.dll` next to it). x3shaderc and the game look for it next to their
  exe, else in the newest installed Windows 10/11 SDK (`Windows Kits\10\bin\10.*\x64`). The build described used DXC
  1.9.

```
x3shaderc --root <tree>                 compile what is out of date; prints built / FAILED lines and DXC messages
x3shaderc --root <tree> --check         compile nothing; exit 1 when anything is stale or does not compile
x3shaderc --root <tree> --pipelines     every pipeline each pass can need, and the total
x3shaderc --root <tree> --emit <effect> the HLSL the front-end generates for the effect's entries
x3shaderc --root <tree> --deploy <dir>  after a clean compile: copy what the game reads to <dir>\effects
x3shaderc --root <tree> -v              also list up-to-date variants and warnings
```

`<tree>` is a folder with `common\` and `effects\`. The compiled files are written next to the sources
(`effects\<effect>.desc`, `effects\<effect>.<variant>.abi3.dxil`, with `.dep` manifests). A file is rebuilt only when
something recorded in its manifest changed. A compile error leaves the previous compiled files in place.

### Where the game reads compiled shaders

The game reads one compiled set: `<game>\addon_mod\shaders\effects\` (AP) or `<game>\addon2_mod\shaders\effects\`
(FL), or `<folder>\shaders\effects\` when started with `-mod <folder>`. It holds `<effect>.desc`,
`<effect>.<variant>.abi3.dxil`, `aliases.txt`, `surface.remap` and `deployed_effects.txt`. The game loads exactly the
effects `deployed_effects.txt` lists; a variant that is not there is an error, never compiled on the fly.

### Iterating: hot reload

`X3AP_x3.exe -shaders <tree>` (or `X3FL_x3.exe`, or the environment variable `X3_SHADERS_DIR`) makes the game read
the source tree instead of the compiled set. It compiles stale shaders when they are first needed and watches the
tree: after a save (150 ms of quiet) it rebuilds the changed descriptions and the variants already in use and swaps
the pipelines between frames. An edit of `surface.remap` makes the renderer look up its materials again. The folder must contain
`effects\`, else the game stops with a message box.

- Compile errors during hot reload go to the debugger output (`OutputDebugString`, visible in DebugView), not to the
  game's log; the previous shader stays in use. Run `x3shaderc --root <tree>` to see them.
- Remap table errors go to `%TEMP%\x3_gpu.log` (lines starting `x3 remap:`). A material whose effect name is
  unknown (section 5) is skipped without a line.
- In build `1912b4c4b` Develop mode serves only effects whose `.hlsl` is in the tree ("cannot read
  effects/x3post.hlsl"). A tree made of the open sources alone therefore lacks the render effects. If your release
  does not say that `-shaders` accepts the open tree, iterate with x3shaderc and install the compiled files (below).

### Installing a changed shader

1. Compile: `x3shaderc --root <tree>` must end with `0 failed, 0 stale`.
2. Deploy into an empty staging folder, never straight into the game: `x3shaderc --root <tree> --deploy <staging>`.
   `deployed_effects.txt` lists the effects whose sources are in the tree, so a tree without the closed sources
   produces a list without them; copied over the game's list, it would drop the render effects.
3. Back up the game's `shaders\effects\`, then copy from `<staging>\effects\` only the changed effects:
   `<effect>.desc` and every `<effect>.*.abi3.dxil` (for `surface.hlsli`: `surface.*` and `surface_transparent.*`), and
   `surface.remap` if you changed it. Copy `deployed_effects.txt` only for a new effect, as the old list plus its name.
4. Start the game on a copy of a savegame ([testing.md](testing.md)).

A game update replaces the shader set: reinstall shader mods after an update, recompiled with the new release's
sources and x3shaderc.

### Shipping a shader mod; conflicts

- Ship the compiled files of the changed effects (step 3) and the source change as a patch against the release's
  open sources (`git diff` / `diff -u`), so it can be merged and recompiled for another release.
- An effect is compiled whole: two mods that change the same effect (both edit `surface.hlsli`, for example) overwrite
  each other's files; the one installed last wins completely. They can be combined only by merging the source patches
  and compiling once.
- `surface.remap` is one file: mods that add rows must ship their rows separately and append them; a mod that ships
  the whole table replaces everyone else's rows.
- Mods that change different effects coexist when both were compiled from the same release's sources.

## 3. The effect language

The front-end reads an effect through DXC's preprocessor, takes out the language constructs (replacing them with
spaces, so line numbers stay), builds the description and generates the entry points. Everything else is plain HLSL
SM 6.6: the author's functions are not entry points; the generated entries call them.

### The prelude

`common/x3.hlsli` is put in front of every effect by the compiler; an effect does not include it (the files include it
under `#if !X3_EFFECT` only for editors). It provides:

- transforms, the only way to place geometry (there are no raw world matrices; the world is relative to the camera):
  `x3ClipPosition(p)`, `x3WorldPosition(p)`, `x3PrevWorldPosition(p)`, `x3PrevClipPosition(p)`, `x3ClipFromWorld(w)`,
  `x3WorldNormal(n)`, `x3WorldTangent(t)`, `x3CameraPosition()` (always 0), `x3ViewFromWorld(w)` (macro, for vertices
  the CPU writes: particles);
- lights: `x3InstanceLightCount()`, `x3InstanceLight(i)` (up to 8 point lights of the instance), the suns as frame
  parameters (below);
- colour: `x3LegacyColorForDraw(c)` (an sRGB asset colour into the linear working space, ACEScg; unchanged in
  display-referred draws), `x3LegacyColorToLinear`, `x3LegacySunColor`, `x3EmissiveScale()`;
- alpha test: `x3AlphaTestValue`, `x3AlphaMagnified` (the shared cut rule of raster and ray queries);
- blending: `X3BlendOut`, `x3Blend` (the one dual-source state `result = A + dst * B`), `x3SetPixelFog(position)`
  (a blended pixel takes the sector fog in front of it);
- ray queries: `x3SceneTlas()`, `x3TlasRay`, `x3PixelRay`, `x3WorldFromDepth`, hit loaders (`example_rayquery.hlsl`);
- the shared samplers `SS_Material` (filter and address from the material's `t_FilterTypeDiffuse`,
  `t_MinFilterTypeDiffuse`, `t_SamplerAddressMode`, `t_SamplerMaxAnisotropy`), `SS_LinearWrap`, `SS_LinearClamp`,
  `SS_PointClamp`, `SS_AnisoWrap`; the target sets `TG_*` and states `RS_*`; the selection `g_AlphaTest`.

### Parameter blocks

```hlsl
frame    { ... }   // the effect's frame record: filled once per frame by the renderer
instance { ... }   // per drawn instance: what the game sets per node and draw
material { ... }   // the material record: filled when the material changes
dispatch { ... }   // the record of a compute dispatch
```

Inside, D3DX syntax: `type name[N] : SEMANTIC <annotations> = default;`. Every declaration becomes a static the whole
effect reads by name. Only what the code reads goes into the record. Types: scalars, vectors, matrices up to 4x4,
structs, arrays, `Texture*`, `Buffer`, `(RW)StructuredBuffer`, `(RW)ByteAddressBuffer`,
`RaytracingAccelerationStructure`. A texture's default may name a built-in texture: `NONE_WHITE`, `NONE_BLACK`,
`NONE_GRAY`, `NONE_NORMAL`, `NONE_NORMAL_LOW`, `NONE_OCCL_DECAL`, `NONE_ENVI`.

Who fills a field - this decides what a new parameter can do:

| Block | Filled by | A new parameter gets |
|---|---|---|
| `frame` | the renderer's providers, by name or semantic | its default: a mod cannot add providers |
| `instance` | the game per draw, by semantic: `ALPHA` (float), `HUE` (float, degrees), `SATURATION` (float), `QUALITYCOLOR` (float4, FL ship quality), `TEXMATRIX` (float3x2); `surface` also `g_ColorTransform`, `g_OcclusionOff`, `g_Glow`, `g_DetailAlbedoWeight` | its default, unless it has one of these semantics |
| `material` | `surface`: the remap row (section 5); other effects: the material's parameter of the same name | its default, unless a remap row or the material sets it |

Frame parameters every effect may read by name (declared in the prelude): `g_Ambient`, `g_FogClip`, `g_EnableFog`,
`g_ViewportSize`, `g_ViewportSizeInv`, `g_Time` (seconds of game time), `g_mView`, `g_mProj`, `g_mViewInverse`,
`t_BlueNoise` (64x64 noise), `g_SunDirection0/1` (towards the light), `g_SunColor0/1`. Derived parameters (computed,
not stored), declared by semantic with the exact type: `WORLD`, `WORLDPREV`, `WORLDVIEWPROJECTION(PREV)`,
`WORLDINVERSETRANSPOSE`, `VIEWPROJECTION(PREV)` (float4x4), `POINTLIGHTCOUNT`, `POINTLIGHTS`, and the screen textures
`SCENEDEPTH`, `SCENENORMAL`, `MOTIONVECTORS`, `SHADOWMASK`. A parameter with the semantic of a prelude parameter is a
second name for it (`float3 LightDir_Color0 : SUNCOLOR0;`). Material semantics the renderer knows: `DIFFUSE`,
`SPECULAR`, `EMISSIVE`, `ENVIRONMENT`, `NORMAL`, `SPECULARPOWER`, `FRESNEL`, `OCCLUSION`. Any other semantic is a
compile error ("no such semantic").

### Samplers

```hlsl
SamplerState CubeMapTexSampler : SS_LinearClamp { Texture = t_CubeMapTexture; MipFilter = NONE; MaxMipLevel = 3; };
```

Or sample with a shared one by name: `t_Diffuse.Sample(SS_AnisoWrap, uv)`.

### Selections

```hlsl
selection bool g_Lit = true : [true, false];
selection int g_CullMode = BACK : [NONE = 0, BACK = 2];
```

A value the renderer picks per draw, compiled into separate variants. Read it by name in code (`if (g_Lit)`), pass it
as a function argument (`PixelShader = PS(g_Lit);` to a `uniform` parameter), or use it in a state
(`CullMode = g_CullMode;`). Only stages that read it get variants. `Pin g_X = false;` in a pass limits the values the
pass is built for. Each value multiplies variants and pipelines (rules below).

### States, target sets, techniques

```hlsl
technique DEFAULT
{
    pass P0
    {
        VertexShader = VS_Surface();
        PixelShader = PS_Surface();
        RenderState = RS_Material;   // the state block, then this pass's own lines
        CullMode = NONE;
        BackFaceCull = g_OneSided;   // back faces culled per draw from a material bool
    }
}
```

| State | Values |
|---|---|
| `CullMode` | `NONE`, `FRONT`, `BACK` (default `BACK`) |
| `DepthTest`, `DepthWrite` | `true`/`false` |
| `DepthFunc` | `LESS_EQUAL` (default), `LESS`, `EQUAL`, `GREATER`, ... |
| `ColorWriteMask` | 0..15, `RGB`, `RGBA` |
| `DepthBias`, `SlopeScaledDepthBias` | numbers |
| `Blend` | `DUAL_SOURCE` (default) or `NONE` |
| `SrcBlend`, `DestBlend`, `SrcBlendAlpha`, `DestBlendAlpha`, `BlendEnable` | a constant or a material parameter: the factors are data, computed by the pixel shader |
| `AlphaTest`, `AlphaRef` | `AlphaTest = g_AlphaTest;` (a variant), `AlphaRef` 0..255 or a material parameter |
| `BackFaceCull` | a material `bool`: culling as data, the pipeline does not cull |
| `Topology` | `TRIANGLES`, `TRIANGLE_STRIP`, `LINES`, `LINE_STRIP`, `POINTS` |
| `Targets` | a target set (default `TG_Scene`) |
| `Meshlets`, `PoolVertices`, `Vertices` | the geometry path |
| `Screen` | a full-screen pass |
| `Precache` | `false`: not built at start (examples only) |

State blocks (`x3_states.hlsli`): `RS_Material` (opaque: no blending, writes depth, meshlet path, alpha test as the
`g_AlphaTest` variant), `RS_Transparent` (blended: `TG_SceneBlend`, no depth write, pool path, factors from the
material). Target sets: `TG_Scene` (RGBA16F + D32), `TG_SceneBlend`, `TG_GBuffer` (five targets + D32,
`x3_gbuffer.hlsli`), `TG_Post`, `TG_Ui`, `TG_Final`.

Geometry paths: a vertex function whose inputs are what a pool vertex has (`POSITION`, `TEXCOORD0` as float4 with the
second UV in `zw`, `NORMAL`, `TANGENT`, `BINORMAL`, `COLOR0`) is drawn by meshlets (opaque) or from the pools
(transparent, sorted); other inputs mean the effect's own vertices.

Techniques the renderer asks for: `DEFAULT` pass `P0` for a material; for an opaque meshlet draw in a view with
deferred lighting it uses the effect's `DEFERRED` technique instead, if there is one. `DEFERRED` writes the G-buffer
(`X3GBuffer`, `x3PackGBuffer` in `x3_gbuffer.hlsli`; `Targets = TG_GBuffer; Blend = NONE; Meshlets = true;`) and is
lit by the closed lighting resolve. Prelit effects write their colour as `selfillumination` through
`x3_opaque_effect.hlsli` and name their id with `technique DEFERRED < int X3ShaderId = X3_OPAQUE_EFFECT; >`.
Blended materials draw the `<effect>_transparent` twin's `DEFAULT`.

### Editor guards

The language constructs stand under `#if X3_EFFECT` (defined by the compiler) with an `#if !X3_EFFECT` branch that
shows editors plain HLSL, and `#line` directives keep the compiler's line numbers equal to those of the unguarded text.
Put new constructs under the same guard. After adding lines inside a guarded file, messages and the description's
`at=` lines after the edit point can be off by the added lines until the next `#line`; that is cosmetic.

### Rules

- **Pipelines are fixed per effect.** Every pipeline is built at start (`Precache`, the default): build `1912b4c4b`
  enumerates 118, 105 of them precached. A new selection value, state or target set is a new pipeline; one the start
  did not build is created during play (a hitch). `--pipelines` shows the count: keep it unchanged for content changes.
- **Variation is data.** Branch on material values with `[branch] if (g_Flag)` (uniform per draw: no new variant, and
  texture reads in a disabled branch are skipped), as `surface` does with its 17 feature flags. Blend factors and
  two-sidedness are data already; alpha test is the one selection of opaque effects.
- **No implicit derivatives inside branches.** Take `ddx`/`ddy` of the UVs once at the start of the pixel shader and use
  `SampleGrad` (or `SampleLevel`) inside branches.
- **Geometry only through the transform functions.** Positions are camera-relative; never rebuild world positions from
  integers yourself.
- **Opaque and blended are separate effects** (`<effect>.hlsl` with `RS_Material`, `<effect>_transparent.hlsl` with
  `RS_Transparent`); a technique with blending belongs to the `_transparent` file.
- **Keep the record names the renderer writes** (section 5) and the prelude's names.

Variant file names: `<entry>[.<values>][.ix][.at1|.atm][.bn|.bm|.b<factors>].abi3.dxil`, where the entry is
`X3MS_<vs>_<ps>` (meshlets), `X3AS_Meshlets`, `X3VP_<vs>_<ps>` (pool), `X3VS_<vs>_<ps>` (own vertices), `X3PS_<ps>`,
`X3CS_<function>`.

## 4. How a model's material reaches a shader

A body's material names an effect and sets its parameters ([scenes.md](scenes.md)). For an effect material the game
asks for technique `BUMPMAP` when the material has a bump texture, else `DEFAULT`, and uses the effect `<name>2s` for a
two-sided material. The renderer looks the pair up in `surface.remap`: the 25 lit surface effects of the original
(`argon`, `boron`, `khaak`/`xenon`, `paranid`, `split`, `teladi`/`teladi_nodiff`, `terran`, `standard_lighting`,
`xt_standard_lighting`, `xt_standard_lighting_damage`, `xt_terraformer`, `asteroid`, `glass`, and their `2s`) are
drawn by `surface` with the row's values; the names on its `passthrough` line are drawn by their own effect.

The game keeps only the parameters the original effect declares: for the stock names a list compiled into the exe
(argon: `t_DiffuseTexture`, `t_BumpTexture`, `t_SpecularTexture`, `t_LightMapTexture`, `t_CubeMapTexture`,
`g_MatEmissiveColor`, `g_MatColor`, `g_Brightness`, `g_Contrast`, `g_Hue`, `g_Saturation`, `g_EnableGlow`,
`g_BumpMapStrength`, `g_MatMinFresnel`, `g_Color_Envipaint`, the filter and address parameters, and the state and
transform names). A material parameter outside that list is dropped. An effect name with no such list (a name a remap
row introduces) keeps every parameter the material sets.

Per node, the game adds the node's alpha, hue and saturation (scripts set them per ship: below), the FL quality colour
and the UV matrix; the material's own `g_Hue` / `g_Saturation`, if set, are used where the node sets none.

What the ray-traced reflections and GI see of a surface is closed code: it reads the material's diffuse, specular and
light map textures and the row's values, not the surface pixel shader. A colour change made in the surface shader
shows in the rasterised image but not in reflections and bounced light; a texture change shows in both.

## 5. The surface uber-shader

`effects/surface.hlsli` holds the code; `surface.hlsl` draws it opaque or alpha-tested (`DEFAULT`, forward, and
`DEFERRED`, the G-buffer), `surface_transparent.hlsl` blended (`DEFAULT`, sorted, pool path). Both techniques of the
opaque effect and the transparent one share `SampleSurface()`: change the albedo, normal or emission there and every
view shows it.

Per pixel (the originals' maths):

```
albedo = diffuse [detail: asteroid] [quality tint] [colour matrix] [decal from the occlusion map]
light  = sun diffuse * g_DiffuseStrength + Phong highlight * mask * g_SpecularStrength + point lights + emissive
lit    = albedo [pearl tint] * light + cube(R) * specular map * Fresnel * g_ReflectionStrength * g_EnvTint [* albedo]
colour = lit [* occlusion] + light map [+ occlusion rgb: terraformer]
```

(In the deferred views the G-buffer gets the albedo, normal, emission and PBR values from `x3old2pbs`, and the closed
resolve lights them; the forward formula above draws the forward views and the blended twin.)

Material record (`material` block):

| Name | Meaning |
|---|---|
| `t_Diffuse`, `t_Specular`, `t_Normal`, `t_Detail`, `t_Occlusion`, `t_LightMap`, `t_Environment` | textures (defaults `NONE_*`) |
| `g_ShaderId` | the original family (argon 2, khaak 4, split 6, teladi 7, ...): picks the PBR conversion and the G-buffer id |
| `g_OneSided` | back faces culled (0 for `2s` materials) |
| `g_NormalMap`, `g_NormalMapRGB`, `g_DetailNormal`, `g_DamageNormal`, `g_DetailAlbedo`, `g_Occlusion`, `g_OcclusionEmissive`, `g_Decal`, `g_DecalMultiply`, `g_QualityTint`, `g_ColorMatrix`, `g_ColorMixing`, `g_Environment`, `g_EnvNoAlbedo`, `g_LightMap`, `g_ViewPerVertexUnit` | feature flags (comments in `surface.hlsli`) |
| `g_Emissive`, `g_DiffuseStrength`, `g_SpecularPower`, `g_SpecularStrength`, `g_Sun1Weight` | lighting |
| `g_ReflectionStrength`, `g_CubeLod`, `g_EnvTint`, `g_FresnelMin/Max/Exponent` | reflection |
| `g_NormalStrength`, `g_DetailTiling`, `g_DetailNormalStrength`, `g_OcclusionStrength` | normal, detail, occlusion |
| `g_Brightness`, `g_Contrast` | inputs of the colour matrix (the renderer reads them) |
| `g_MixColorX/Y/Z`, `g_MixHighlightColor/Power`, `g_MixLinesColor/Power`, `g_MixWeight` | the pearl tint |

Instance block: `g_AlphaValue : ALPHA`, `g_TexMatrix : TEXMATRIX`, `g_QualityColor : QUALITYCOLOR`,
`g_DetailAlbedoWeight`, `g_Glow`, `g_OcclusionOff`, `g_ColorTransform` (the colour matrix from the material's
brightness and contrast and the node's hue and saturation).

Names the renderer writes itself, keep them: `g_ColorTransform`, `g_OcclusionOff`, `g_OneSided` (two-sided
materials), `g_DetailNormal` (cleared without a detail texture), `g_DiffuseIsLinear`, `g_EnvironmentIsLinear`,
`g_EnvironmentLodScale`, `t_Specular` (black without a specular map), `g_ShaderId` (read for the ray-traced surface).

### `effects/surface.remap`

One row per original effect and technique:

```
<original> <technique> -> <effect> <technique> | <param>=<v[,v...]> ... | <game param>=<surface param> ...
```

- Section 2 fixes values of the surface record (flags 0/1, numbers, vectors). Every stock row lists all 17 flags and
  its constants.
- Section 3 maps a parameter the game material sets (by the game's name) to a surface parameter; a value the material
  sets overrides section 2.
- Lookup: original + technique, original + `*`, original + `DEFAULT`, then the same for the alias's effect, then
  `* <technique>`, `* *`. The `*` rows only serve names the game already accepts: a material's effect name is used
  at all only when a row names it as its original or the shader set has an effect of that name. Any other name
  (a vanilla mod's own `.fx`, a typo) is **not drawn**, with no log line.
- A row's effect is the opaque one; a blended material uses its `_transparent` twin.
- A row whose original is not an effect of the tree must name an original listed in `game_effects.txt` (checked when
  the game reads a source tree; the compiled set does not carry that list). Errors: `surface.remap:<line>: error: ...`.
- `x3shaderc` does not check the table; the game does when it reads it.

To add a flag or constant: declare it in the `material` block with a default that changes nothing, branch on it in
the code, set it in the rows that need it (section 2) or feed it from a material parameter (section 3).

#### A new effect name

A model may name an effect of its own (`mymod_hull`) to get its own surface values without touching the stock rows.
This needs only `surface.remap`, no shader source:

1. Copy the rows of the stock effect it should resemble: for `argon`, the rows `argon DEFAULT`, `argon BUMPMAP`,
   `argon2s DEFAULT`, `argon2s BUMPMAP`. Replace the original name with yours (`mymod_hull`, `mymod_hull2s`), change
   the section 2 values you want different, and keep section 3 (it feeds the material's textures and colours).
   The `2s` rows serve two-sided materials (`g_CullMode = 1`).
2. Append the rows to the `surface.remap` the game reads (`<mod>\shaders\effects\surface.remap`, or the tree's
   `effects\surface.remap` with `-shaders`); never ship the whole file. When working on a source tree, also append
   both names to `effects\game_effects.txt`.
3. Name the effect in the body's materials (`mymod_hull` or `mymod_hull.fx`; case does not matter). A new name keeps
   every parameter the material sets (section 4), so set only the ones section 3 maps.

An x3rw update replaces the compiled set and with it `surface.remap`: reapply the rows after every update. Worked
example with a shader change: section 6 B.

## 6. Recipe: paint variants for ships

Where the variant is chosen decides how:

| Chosen per | Path today | Engine work |
|---|---|---|
| ship type (one model per variant) | a copy of the ship's body whose materials use other textures, or name a new effect name with its own remap rows | none |
| race / family of models | values in the rows of that family's effect (`teladi DEFAULT`, `teladi BUMPMAP`, `2s` rows) | none |
| individual ship at run time | the ship's hue and saturation modifiers, set by script | none for hue/saturation; anything else needs a new per-ship value |
| owner | no data path | needed |

**A. Textures (no shader change).** Copy the body ([scenes.md](scenes.md)), point its materials' `t_DiffuseTexture`
(and light map) at repainted textures, give the variant its own scene and ship type. This shows in every view,
reflections and GI included.

**B. A paint parameter in the surface shader.** Worked example: [examples/paint_variant/](../examples/paint_variant/).

1. Apply `surface_paint.patch` to `effects/surface.hlsli`: a material parameter `float4 g_PaintColor = {1, 1, 1, 0}`
   (rgb the paint, a its strength; 0 changes nothing) and `Paint()`, applied in `SampleSurface()` after the colour
   matrix. Coloured texels take the paint at their own brightness; grey metal keeps its colour.
2. Append `surface.remap.add` to `effects/surface.remap`: rows for a new effect name `argon_paint` (and
   `argon_paint2s`), the argon rows plus `g_PaintColor=0.8,0.1,0.1,1` (section 2) and `g_PaintColor=g_PaintColor`
   (section 3: a material may set its own colour). Append `game_effects.txt.add` to `effects/game_effects.txt`.
3. Compile (`x3shaderc --root <tree>`): `surface` and `surface_transparent` rebuild; the descriptions list
   `param g_PaintColor float4 rate=material`. Install as in section 2.
4. In a copy of the ship's body, set the materials' effect to `argon_paint` (optionally with a `g_PaintColor` float4
   parameter); give it its own scene and ship type ([scenes.md](scenes.md)).

To paint a whole race instead, add `g_PaintColor=...` to section 2 of that race's existing rows (all four of them).
Shader paint does not show in ray-traced reflections and GI (section 4).

**C. Per ship at run time.** A ship's hue and saturation modifiers are stored with the ship and applied to the nodes of
its model: KC `SA_SetHueModifier` / `SA_SetSaturationModifier`; in FL also the MSCI commands 1685 (set hue), 1686
(set saturation), 1687 / 1688 (get) - see the x3kc command reference. The surface shader turns them into
`g_ColorTransform` (a hue rotation of the albedo, rows with `g_ColorMatrix=1`; boron, asteroid and glass rows have it
off). A surface instance parameter declared `float g_NodeHue : HUE = 0;` receives the same value, so a shader may use
it differently, for example as an index into a few paint colours; then set `g_ColorMatrix=0` in the rows that use it,
or the albedo is also hue-rotated. Model nodes flagged to disable colour variation get neither.

A per-ship or per-owner paint selection other than hue and saturation (a paint index saved with the ship, a mask
texture per ship) has no data path in build `1912b4c4b`.
