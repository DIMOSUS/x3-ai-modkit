# Game layout: editions, install, launch keys, settings, log

Describes X3 remake (x3rw) at engine commit `c6c320928` (December 2026). Where a file is read from, and in
what order, is [file_system.md](file_system.md).

## Editions

x3rw runs two editions from one engine. Each is a separate exe that uses the player's own installation of the game.

| | AP | FL |
|---|---|---|
| Game | X3: Albion Prelude 3.3 | X3: Farnham's Legacy 1.3 with the community patch (`addon2\06.cat`) |
| Game folder | the X3: Terran Conflict folder that has `addon\` | the X3: Terran Conflict folder that has `addon2\` |
| x3rw exe | `X3AP_x3.exe` | `X3FL_x3.exe` |
| Stock exe (not touched, not used) | `X3AP.exe` | `X3FL.exe` |
| Data folder (the edition's own files) | `addon\` | `addon2\` |
| Mod folder | `addon_mod\` | `addon2_mod\` |
| User folder (saves, profiles) | `Documents\Egosoft\X3AP` | `Documents\Egosoft\X3FL` |
| Game options (launcher, menus) | registry `HKCU\Software\EGOSOFT\X3AP` | registry `HKCU\Software\EGOSOFT\X3FL` |

- Both editions sit on top of Terran Conflict: the root catalogues `01.cat`..`13.cat` and the root folders
  (`objects`, `dds`, `tex`, `s`, `mov`, ...) are shared. One game folder can hold both editions (the Steam folder
  does), each with its own data folder and mod folder.
- The x3rw exe shares the user folder and the registry key with the stock exe of its edition. x3rw saves are not
  meant to be loaded by the stock exe.
- Throughout these docs `<data>` means `addon` (AP) or `addon2` (FL), and `<mod>` means the mod folder.

## What the release installs

The release archive is extracted into the game folder. Everything except the binaries goes into the mod folder.

Game folder root:

- `X3AP_x3.exe`, `X3FL_x3.exe`.
- `D3D12\D3D12Core.dll` (the Direct3D 12 Agility SDK). The exe always loads it from its own folder, even with
  `-gamedir`.
- Upscaler DLLs when the release ships them: `nvngx_dlss.dll`, `amd_fidelityfx_loader_dx12.dll`,
  `amd_fidelityfx_upscaler_dx12.dll`.

Mod folder (`addon_mod\`, FL `addon2_mod\`):

| Entry | What | Who writes it |
|---|---|---|
| `01.cat`, `01.dat` | x3rw's own game content: the rebuilt KC objects (AP `L/x3story.obj`, `L/x3galedit.obj`, ...; FL `addon2/L/...`), and the MSCI scripts, Mission Director files and text pages x3rw changed or added. Its member `x3rw/package.json` names the edition and the commit and lists the members. | every release replaces it |
| `shaders\effects\` | the compiled shader set; `deployed_effects.txt` lists the effects that load | every release |
| `fonts\` | the UI fonts for interface scales above 100% | every release |
| `licenses\`, `x3rw_README.txt`, `x3rw_SHA256SUMS.txt` | licences, the player's readme, file checksums | every release |
| `x3rw.default.ini` | the settings template (every key, commented out) | every release |
| `x3rw.ini` | the player's settings | the player; never shipped, never overwritten |
| `x3rw.log`, `x3rw_previous.log` | the game's log | the game |
| `crash\` | crash reports `X3Crash_<AP\|FL>_<date-time>.dmp` + `.txt`, the newest five | the game |
| `renderdoc\` | RenderDoc captures, when used | the game |

- There is no loose `kc\` folder in a release: the KC objects are members of `01.cat`. A loose folder of KC objects
  is used only with `-kc` (below).
- The exe ends at start-up with a message when the mod folder has no `shaders\effects\deployed_effects.txt` (unless
  `-shaders` is given) or no UI fonts.
- Never edit or repack `01.cat`: the next release replaces it. A mod uses loose files in the mod folder and its own
  catalogue pair with the next free number (`02.cat`/`02.dat` for the first mod;
  [file_system.md](file_system.md#installing-a-mod)).
- Uninstalling x3rw is deleting the x3rw exes, `D3D12\`, the upscaler DLLs and the mod folders. The game folder's own
  files are never changed by an install.

## Launch keys

Keys are case-insensitive. The relative path of an x3rw key below is relative to the folder the exe was started in
(the start directory), whatever `-gamedir` or `-w` do. A folder that does not exist ends the exe with a message
naming it. Each path key also has an environment variable; the command line wins.

| Key | Variable | What |
|---|---|---|
| `-gamedir <dir>` | `X3_GAME_DIR` | The game folder (must contain `addon\` for AP, `addon2\` for FL). Becomes the working directory: catalogues, loose files and the default mod folder come from there. Without it the working directory is the start directory, so the exe must be started in the game folder (a shortcut's "Start in"). |
| `-w <dir>` | | The original game's working-directory key; changes the working directory once more, after `-gamedir`. |
| `-mod <dir>` | `X3_MOD_DIR` | Use another folder as the mod folder instead of `<game>\<mod>`. It replaces the whole mod folder: shaders, fonts, `x3rw.ini`, the log and the content. Meant for development builds, not for installing a mod. |
| `-overlay <dir>` | `X3_OVERLAY_DIR` | A folder in the game folder's layout (`addon\scripts\x.xml`, `objects\...`, AP `L\x3story.obj`) read before everything except `-kc`. Development and testing: lay a mod over the game without installing it. |
| `-kc <dir>` | `X3_KC_DIR` | A folder of KC objects: its `x3story.obj`, `x3galedit.obj`, `x3intro.obj`, `x3config.obj` are loaded instead of the game's, each only if present. A file there that is not a KC object ends the exe naming it. |
| `-shaders <dir>` | `X3_SHADERS_DIR` | The shader source tree (it must contain `effects\`): stale shaders are compiled at start and edited ones reload while the game runs. Without it the compiled set in `<mod>\shaders` is used. |
| `-settings <file>` | `X3_SETTINGS` | Read this settings file instead of `<mod>\x3rw.ini`; `none` reads none. |
| `-noabout` | | Skip the launcher dialog (the game options and the mods-menu selection come from the registry as saved). |
| `-skipintro` | | Skip the intro. |

The precedence among `-kc`, `-overlay`, the mod folder and the game's files is in
[file_system.md](file_system.md#the-layers). Running the game for tests: [testing.md](testing.md).

## Settings

- The game's own options (video, sound, controls, the mods-menu package) stay where the original game keeps them:
  the launcher, the in-game menus and the registry key of the edition.
- x3rw's own features are tuned in `<mod>\x3rw.ini`: `[section]`, `key = value`, comments start with `;` or `#`.
  Without the file every setting has its default. To start, copy `x3rw.default.ini` to `x3rw.ini` and uncomment the
  keys to change; the template lists every key with its default, range and explanation.
- Precedence: command line > environment variable > `x3rw.ini` > default. Every key also works as the switch
  `-<section>.<key> <value>` and the variable `X3_<SECTION>_<KEY>` (some keys keep an older switch name, which the
  template names).
- The game checks the file about once a second. "Live" settings change at once, the others at the next start; the
  log says which.
- A mod must not ship `x3rw.ini`: it is the player's file.

## The log

- `<mod>\x3rw.log`, written on every run; the run before is `x3rw_previous.log`. At 8 MB the log moves to
  `x3rw_previous.log` and starts over.
- When the mod folder cannot be written (a game folder under Program Files), the log is
  `Documents\Egosoft\<X3AP|X3FL>\x3rw.log`; its second line says why.
- It holds: settings messages (unknown keys, bad values, reloads), the script log (KC objects loaded,
  `SE_Dprintf`/`SE_DMprintf` output, script errors and task error reports), game controller messages, start-up
  failures (the same text as the message box), a lost graphics device, and after a crash the exception and the
  script call stack.
- Read it after every test run of a mod: a script error, a missing file or a rejected setting shows up there first.
  Debugging scripts: [testing.md](testing.md).
- Crash reports go to `<mod>\crash\`. The original game's `X3Crash.log` is still written to the working directory.
