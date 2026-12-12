# Content shader sources and their compiler

This folder holds the **content shaders** of x3rw - the effects that draw what models and materials name: ships,
stations, asteroids and glass (`surface`), planets, moons and atmospheres, nebulae and nebula fog, space dust,
particles, weapon and engine effects, the depth-only pass - and `bin/x3shaderc.exe`, the compiler that turns them into
the files the game loads. The render shaders (lighting, GI, reflections, ray tracing, shadows, SSAO, fog, bloom, TAA,
tone mapping, the HUD renderer, GPU culling) are not here; the game ships them compiled. The effect language, the
prelude and the surface remap table are described in [docs/shaders.md](../docs/shaders.md).

`build.json` names the x3rw engine commit these sources and `x3shaderc.exe` come from, and the DXC version that
engine's own build compiles with. Sources, compiler and game must be of the same build (see "Matching builds").

| Path | What |
|---|---|
| `effects/<effect>.hlsl` | one effect per file; `<effect>_transparent.hlsl` is the blended twin of an opaque effect |
| `effects/<effect>.hlsli` | code an effect shares with its twin |
| `effects/surface.remap`, `game_effects.txt`, `aliases.txt` | the remap table, the game's effect names it may use, alias names |
| `common/x3.hlsli` | the prelude: the compiler puts it in front of every effect |
| `common/*.hlsli`, `common/*.h` | headers the effects include; the prelude's headers describe data the closed render shaders share (treat them as given) |
| `shadertoolsconfig.json` | include folder for HLSL editors (HLSL Tools) |
| `bin/x3shaderc.exe` | the offline compiler (about 640 KB, x64; needs only Windows and DXC) |
| `bin/licenses/` | licences of the libraries linked into `x3shaderc.exe` |

## 1. Get DXC

`x3shaderc.exe` compiles with Microsoft's DirectX Shader Compiler, which is not part of this repository. Download it
from Microsoft's official GitHub release:

- Release **v1.9.2602** ("DX Compiler Release for Feb 2026"):
  <https://github.com/microsoft/DirectXShaderCompiler/releases/tag/v1.9.2602>, file `dxc_2026_02_20.zip`. This is the
  release of commit `21d28f72` that `build.json` names (`"dxcompiler": "1.9.5184 (21d28f72)"`), the compiler of
  x3rw's own build. When `build.json` names another commit, take the release whose notes name that commit.
- From the zip, copy `bin\x64\dxcompiler.dll` and `bin\x64\dxil.dll` into `shaders\bin\`, next to `x3shaderc.exe`.

`x3shaderc.exe` loads `dxcompiler.dll` from its own folder; without one there it takes the newest installed Windows
SDK's (`Windows Kits\10\bin\10.*\x64`), and `--dxc <path to dxcompiler.dll>` names another. Another DXC version also
compiles, but the bytecode then differs from the release's; use the named release.

DXC is Microsoft's, under its own licence (the `LICENSE-*` files in the zip); it is not redistributed here.

## 2. Compile

While you edit, let the game compile and hot-reload the sources itself (section 6). x3shaderc builds the files you
install and ship.

From the repository root:

```
shaders\bin\x3shaderc.exe --root shaders
```

It compiles every content effect that is out of date: the description `effects\<effect>.desc` and one bytecode file
per variant, `effects\<effect>.<variant>.abi3.dxil`, with a `.dep` manifest each (these build files are not tracked by
git). A file is rebuilt only when something its manifest records changed. The last line must say `0 failed, 0 stale`.
Errors come as `<file>:<line>:<column>: error: <text>`; a compile error keeps the previous build files.

After a clean compile it reads `effects\surface.remap` and checks it as the game does: every row's names, techniques,
parameters and value counts, originals from `effects\game_effects.txt`. A wrong row ends the run with
`effects/surface.remap:<line>: error: ...` and exit code 1, and nothing is deployed.

Other forms:

```
shaders\bin\x3shaderc.exe --root shaders --check          compile nothing; exit 1 when anything is stale or fails
shaders\bin\x3shaderc.exe --root shaders -v               also the up-to-date variants and the warnings
shaders\bin\x3shaderc.exe --root shaders --pipelines      every pipeline each pass can need, and the total
shaders\bin\x3shaderc.exe --root shaders --emit surface   the HLSL the compiler generates for an effect's entries
```

## 3. Install into the game

The game reads one compiled set: `<game folder>\addon_mod\shaders\effects\` (Albion Prelude) or
`<game folder>\addon2_mod\shaders\effects\` (Farnham's Legacy). It loads exactly the effects listed in
`deployed_effects.txt` there; each effect is its `<effect>.desc` and its `<effect>.*.abi3.dxil` files. It never
compiles anything itself.

Deploy the effects you changed straight into that set (back up `shaders\effects\` first):

```
shaders\bin\x3shaderc.exe --root shaders --deploy "<game folder>\addon_mod\shaders" --effects surface,surface_transparent
```

`--deploy` compiles first and deploys only after a clean compile and a valid remap table. Into a folder that already
holds a set it replaces the named effects - their old `.desc` and every old `.dxil` are removed, then the new ones
copied - and keeps every other effect, the closed render effects included, on `deployed_effects.txt`. Name every
effect whose sources you changed: a change in `effects\surface.hlsli` changes `surface` and `surface_transparent`; a
change in a `common\` header changes every effect that includes it. Without `--effects` it deploys every content
effect and also copies `aliases.txt` and `surface.remap` over the game's.

Then start the game on a copy of a savegame ([docs/testing.md](../docs/testing.md)). An effect the game cannot load
(compiled by another build's `x3shaderc.exe`, a damaged or missing file) is not drawn, and the game's log
(`x3rw.log` in the mod folder) names it: `x3 shaders: effect <name> not loaded: <why>`.

## 4. Ship a shader mod

A shader mod ships, per changed effect, `addon_mod\shaders\effects\<effect>.desc` and every
`addon_mod\shaders\effects\<effect>.*.abi3.dxil` (FL: `addon2_mod\...`), to be extracted over the game's set. Take
them from the game folder after step 3, or deploy into an empty staging folder
(`--deploy <staging> --effects <effects>`) and take its `effects\` files.

- **Never ship `deployed_effects.txt`.** A staging folder's list names only your effects; copied over the game's, it
  would unload every other effect. A changed stock effect is on the game's list already.
- A **new** effect (a new `.hlsl`) must be added to the player's list: its name as one more line of
  `deployed_effects.txt`. Say so in the mod's install notes.
- **Remap rows** (new effect names, changed values) ship as rows to append to the game's `surface.remap`, never as the
  whole file ([docs/shaders.md](../docs/shaders.md), section 5).
- Ship the source change too (a patch against this folder), so it can be merged with other mods and recompiled for
  the next release.

**Two mods that change the same effect** overwrite each other's files: the one installed last wins the whole effect.
They combine only by merging their source changes and compiling once. Mods that change different effects coexist.

## 5. Matching builds and x3rw updates

- Compile with the `x3shaderc.exe` of the player's x3rw build, from the sources of the same build: this folder as of
  the commit `build.json` names. Every description records a hash of the compiler's source policy (the prelude and
  its record layout); the game refuses a description of another policy with "compiled with a different source/entry
  policy". Builds with the same policy load each other's files, but nothing guarantees that the renderer of one build
  fills what another build's shaders read: recompile for every release.
- An x3rw update replaces the whole stock set - every stock effect's files, `deployed_effects.txt`, `aliases.txt`,
  `surface.remap` - so it overwrites installed shader mods. Reinstall them after the update, recompiled from this
  folder as updated for that release.

## 6. Iterating: hot reload

The working loop is the game itself reading this folder:

```
X3AP_x3.exe -shaders "<modkit>\shaders"          (FL: X3FL_x3.exe; or the environment variable X3_SHADERS_DIR)
```

The game then compiles the content effects from these sources when they are first needed (the build files go next
to the sources, as with x3shaderc) and takes every effect without a source here - the closed render effects - from
its installed set (`addon_mod\shaders`). It watches the folder: after you save a file (150 ms of quiet) it rebuilds
the changed descriptions and the variants in use and swaps them between frames; an edit of `surface.remap` makes the
renderer look up its materials again. A compile error keeps the previous shader on screen and goes to the game's log
(`x3rw.log` in the mod folder: `x3 shaders: <effect>.<entry>: <message>`).

The game needs DXC for this: put `dxcompiler.dll` and `dxil.dll` (step 1) next to `X3AP_x3.exe` / `X3FL_x3.exe` in the
game folder, or have a Windows SDK installed. Without `-shaders` the game never loads DXC.

When the result is right, compile with x3shaderc and install or ship it (steps 2-4): the game started without
`-shaders` reads only the installed set.

## Licences

The shader sources and the documentation here are under the repository's [LICENSE](../LICENSE). `x3shaderc.exe` is
built from x3rw's sources and links render_backend (MIT), EASTL and EABase (BSD): their texts are in `bin/licenses/`.
DXC is under Microsoft's own licence and is downloaded by you (step 1).
