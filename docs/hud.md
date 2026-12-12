# Adding an element to the HUD

Describes x3rw at engine commit `1912b4c4b` (AP and FL, x3story release 1805500000). The way scripts draw in 2D is
documented in x3kc [docs/screen.md](https://github.com/DIMOSUS/x3kc/blob/main/docs/screen.md): read it first; this
page says what is different on x3rw and walks through a complete example.

## Who draws what

| Part | Drawn by | Moddable |
|---|---|---|
| Target brackets, target overlay, radar picture, tooltips, the FPS counter | the exe (C++) | no; settings only (`[render] fpsCounter` in `x3rw.ini`, [game_layout.md](game_layout.md)) |
| Menus, side monitors' text, the weapons and info panels, game tips, messages | KC scripts (x3story), through B3D scenes, bodies and writable textures | yes, in KC |
| Bodies (quads) and their textures | game data in the catalogues: `objects/effects/menugfx/...`, `types/Materials`, `types/Fonts` | yes, as data ([scenes.md](scenes.md)) |

On DirectX 12 the 2D scenes go through x3rw's own 2D effect: the scene is rendered and post-processed, then the
interface and HUD are composited on top in sRGB. A script does not see this: it allocates scenes, cameras and
instances and writes into writable textures with the same natives as in the original game, and they behave the same
way. x3rw's frame planner sorts each camera into a role by its flags and priority (`B3D_CameraSetFlags`,
`B3D_CameraSetPri`): a camera with flags 0 (no depth, no clear) is a 2D interface camera, and the priorities order
the interface (HUD overlay 61, GUI 90-200 with subtitles 140 and game tips 150, the cursor 200). Use flags 0 and a
priority between 61 and 199 for a HUD element.

**UI scale.** x3rw has an interface scale (100% to 300%, from the Graphics menu or derived from the resolution).
Scripts work in logical pixels: `B3D_ScreenGetWidth()` / `B3D_ScreenGetHeight()` return the physical size divided by
the scale, and a pixel-space instance (flag `0x200`) is scaled about its anchor edge, size and position together.
Lay out against the logical width and anchor to the edge you mean (`0x1000` left, `0x2000` right, `0x4000` top,
`0x8000` bottom); never assume 1024 or 1920. Above 100% the engine draws the game's text, script text included,
with the Noto faces of the mod folder's `fonts\` (FreeType and HarfBuzz) at the physical resolution instead of the
game's bitmap font; `B3D_TexTextWidth` still answers in logical pixels. (A `-fontscale` other than 1 keeps the
stock font path.)

## Resources: where they live

| Resource | Where | Note |
|---|---|---|
| 2D bodies (`GUI/tooltip`, `GUI/gametip`, `hud_weapons_2d`, ...) | the game's catalogues, `objects/effects/menugfx/` | a body's material names its texture; the bodies with writable textures are in screen.md's table |
| Writable textures | rows of `addon\types\Materials` marked `MPF_GENERATED`, `MPF_WRITEABLE` (size in the row) | one file for the whole game; a mod-folder `types\Materials` replaces it entirely |
| HUD and large fonts | `addon\types\Fonts` (the `HUD` and `LARGE` lines); in KC the globals `gHudFont`, `gLargeFont` | |
| UI fonts above 100% scale | `<AP>\addon_mod\fonts\NotoSans-Regular.ttf`, `NotoSansCJK-Regular.ttc` | part of the x3rw package, not a script resource |
| Text for the element | your page in a `t` file ([texts_and_ids.md](texts_and_ids.md)); `SE_ReadText(page, id)` in KC | |

The mod folder mirrors the data folder for loose files (`<AP>\addon_mod\types\Materials.txt` would be read before
the game's), so a new writable texture is a new row in a full copy of `Materials`, and a new quad is a new body that
names it. Neither was tried for this page; two mods that both replace `Materials` conflict. The proven route is the
one screen.md describes: share an existing body's writable texture.

## Differences from x3kc's screen.md on x3rw

- **Tooltips clear their texture.** x3rw's tooltip, like the original exe's, fills all of texture 1230 (256 x 256)
  with transparent black each time it draws a tooltip, then draws its frame and text from the top left. An element
  that lives in a strip of that texture is blank from then until it draws again: redraw on a timer (a few times a
  second), not only when the value changes.
- **The FPS counter is built in.** x3rw draws its own FPS counter (FPS, CPU and GPU frame time) in the top right
  corner when the player switches it on. Class id 9500, which x3kc's example uses, is free in x3rw's x3story at this
  build (x3rw's former KC counter was replaced by the exe's), so the example compiles, but it draws in the same
  corner. On x3rw do not install it; place your own elements elsewhere.
- **Build and install** against x3rw's object, not the stock one: `--base` on the object from
  `addon_mod\01.cat`, `--target x3_src-ap` / `x3_src-fl`, and the result in the mod folder's next catalogue
  (`02.cat`), not in `addon\05.cat`, which x3rw's own `01.cat` hides ([scripts.md](scripts.md#building-a-kc-mod)).
- The radar texture (66) is still cleared and redrawn by the exe every frame, as screen.md says.

## Worked example: a hull gauge

`examples/hud_hull_gauge/`: the player ship's hull in percent at the top centre of the screen, `Hull 87%`, red
below 50%. It uses the tooltip body and the bottom strip (rows 232..255) of texture 1230, like x3kc's FPS
counter, so do not combine the two.

Files:
- [`HullGauge.kc`](../examples/hud_hull_gauge/HullGauge.kc): the class (its own scene, camera and instance;
  per-frame `Vbi`; `Reset` after a load).
- [`emulate.py`](../examples/hud_hull_gauge/emulate.py): runs the class on x3kc's VM emulator with a fake player
  ship.

Steps (AP; FL: `addon2_mod`, member `addon2/L/x3story.obj`, `--target x3_src-fl`):

```
x3kc cat "<AP>/addon_mod/01.cat" l/x3 -o pkg                                  # x3rw's objects: pkg/l/*.obj
x3kc decompile pkg/l/x3story.obj src --names auto --no-offsets --split       # src/x3story.kcs + parts
x3kc add src class HullGauge                                                 # src/HullGauge.kc + index line
cp examples/hud_hull_gauge/HullGauge.kc src/HullGauge.kc
```

`x3kc add` prints the class id it chose (9500 on x3rw 1805500000, the first free id at or above 9500); if it chose
another, change `= 9500` in the class line and `GAUGE` in `emulate.py`.

Hook it into `src/Client.kc`: the first line of `Vbi()` and of `Restart(arg1)` (names as `--names auto` gives
them):

```c
    function Vbi() {
        HullGauge.Vbi();
        ...
    function Restart(arg1) {
        HullGauge.Reset();
        ...
```

Build, check, pack:

```
mkdir out
x3kc compile src/x3story.kcs -o out/x3story.obj --base pkg/l/x3story.obj --build 1805512345 --target x3_src-ap
python examples/hud_hull_gauge/emulate.py <x3kc folder> out/x3story.obj      # "HullGauge: ok"
x3kc cat mymod/02.cat --pack L/x3story.obj=out/x3story.obj
```

Install `02.cat` and `02.dat` into `<AP>\addon_mod\`, or for a quick look start the game with `-kc out`
([testing.md](testing.md)). The build id rule and what it means for saves: [scripts.md](scripts.md#building-a-kc-mod).

What was checked on 1805500000 (AP):
- `compile --base`: `new class 9500`, `11597 mapped, 0 gone, 0 WRONG`, 5 strings appended: release saves load.
- `emulate.py`: the scene is made once, `Hull 80%` then `Hull 40%` (in red) are drawn, an unchanged value within
  250 ms is not redrawn, `Reset` makes a new scene.
- An AP world stand with the null device (`--null`), a copy of a save of an x3rw release, the object once through
  `-kc` and once as `addon_mod\02.cat` over x3rw's `01.cat`: the save loads, `HullGauge.Draw` runs (a temporary
  `SE_Dprintf` logged `draw 100, screen width 1024`), no `kc error` from the class.
- **Not checked:** the picture. The null device draws nothing, so the position at the top centre, the strip cut,
  the colours and the look at UI scales above 100% are unverified; look in the game before publishing.

Adapting it: change what `Vbi` measures and what `Draw` prints. Keep `Reset` (handles are stale after a load), keep
the timed redraw (tooltips clear the strip), place the quad from `B3D_ScreenGetWidth()` every draw (resolution and
UI scale change at run time), keep work per frame small (the gauge reads two values and compares).
