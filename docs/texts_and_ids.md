# Texts, pages and ID ranges

Describes x3rw at engine commit `f6e33559a` (AP and FL). Page-by-page counts of the stock game and of x3rw:
[reference/ap/text_pages.md](../reference/ap/text_pages.md), [reference/fl/text_pages.md](../reference/fl/text_pages.md)
(ids and counts only).

## Text files

- Folder `addon\t\` (AP) or `addon2\t\` (FL). A text file is numbered `NNNN` (4 digits) and exists per language as
  `NNNN-L<lang>.xml` / `.pck` (`-L044` English, `-L049` German, `-L007` Russian, ...), or language-neutral as
  `NNNN.xml`. When the game asks for file `NNNN` it takes the variant of the current language if there is one,
  else the neutral one; which folder or catalogue wins is in [file_system.md](file_system.md).
- Format:

  ```xml
  <?xml version="1.0" encoding="UTF-8"?>
  <language id="44">
    <page id="9600" title="My mod" descr="">
      <t id="1">Text one</t>
    </page>
  </language>
  ```

  The texts are stored under the language of `<language id>` (1..998), not the one in the file name. One file may
  hold many pages.
- Text content: `(...)` is a comment and is removed; write `\(` and `\)` for parentheses. A line break becomes a
  space. Escapes: `\n`, `\t`, `\r`, `\b`, octal `\033` (the colour codes), `\x` = x.

### English fallback

In any language other than English, loading text file `NNNN` also imports the English file `NNNN-L044` (the KC
`UiTextFonts.LoadText`, which every start-up file, MSCI `load text` and MD `<load_text>` goes through). A lookup
(`SE_ReadText`, `read text`, `{page,id}` in texts) that misses in the player's language then takes the English text;
`ReadText<page>-<id>` appears only when English lacks it too. A text the player's language has is never replaced.
So an untranslated file, page or id shows in English; a mod that ships only `-L044` files is readable in every
language, and its translations take over id by id. A file counts as present when either variant exists (FL's
`0004`, `0005`, ... sequence too).

## Which files are loaded

| When | AP | FL |
|---|---|---|
| Start and every game load/restart | `0001`, `0003`, `0004`, `9500` | `0001`, `0003`, then `0004`, `0005`, ... up to the first missing number, then `9500` |
| MSCI `load text: id=N` | any `N` in 1..9999 | same |
| Mission Director `<load_text fileid="N"/>` | any `N` in 1..9999 | same |
| Launcher / settings | `0002`, `9501` | `0002`, `9501` |

`conversations.xml` in the same folder is not a page file (the conversation library reads it). Other stock files
(AP `0123`, FL `9998` of the community patch) are loaded by the scripts that need them.

## Page ids and merging

- Page ids in the file are folded: AP takes 300001..349999 minus 300000, 350001..379999 minus 350000,
  380001..399999 minus 380000. FL does the same and also 390001..399999 minus 390000. Any other id is used as it
  is. So a page `350017` is page 17; do not give a new page an id in 300001..399999 unless you mean the folded page.
- All files feed one table per language: page -> text id -> text. A page that appears in several files is one page;
  an id loaded later replaces the text of the same page and id loaded earlier. Load order therefore decides who
  wins: the start-up files in the order above, then whatever scripts load, in the order they load it.
- To change a stock text, put the same page and id into your own file and have it loaded after `0001` (FL: as one
  of the sequential files `0004`+, or by a script; AP: by a script or MD `load_text`).
- Scripts read a text by page and id (MSCI `read text`, KC `SE_ReadText(page, id)`); in KC a missing text reads
  as `ReadText<page>-<id>`.
- Type names: the T* tables' `nameTextId` is an id on page 17 ([data_types.md](data_types.md)); the scripts take
  the description from the next id (`nameTextId + 1`), so reserve two ids per type. The engine's own object names
  use page 17 for ids >= 1000 and page 35 below.

## Checking texts

A page and id that does not resolve shows as `ReadText<page>-<id>` (inside another text a `{page,id}` that does not
resolve shows as `=TextIDNotFound=`). [tools/x3texts.py](../tools/x3texts.py) loads the texts as the game does
(the layers of [x3files.py](../tools/x3files.py), the load order, language selection, page folding, later files
replacing earlier ones) and answers where a text comes from and what is wrong.

```
python tools/x3texts.py "<game>" --lang all get 17 2011           the string per language, its file, what it shadows, a preview
python tools/x3texts.py "<game>" page 9500                        the page's ids and ranges, and which files supply them
python tools/x3texts.py "<game>" files                            per file number and language: the file the game reads
python tools/x3texts.py "<game>" check                            the mod's text problems; exit 1 when a reference does not resolve
python tools/x3texts.py "<game>" --install "<mod in game layout>" check
python tools/x3texts.py "<game>" check --scope stock,x3rw         the baseline: problems the game itself already has
```

- `check` and `get` model the English fallback; `--no-english-fallback` models the plain import of the stock game.
- Load order (`--load`): by default the start-up files plus every file a script loads (MSCI `load text`, also
  through a variable set to a constant just before, and MD `<load_text>`). A file nothing loads is never seen by the
  game: `check` lists it as "never loaded". `--add N` models a file your script loads in a way the tool cannot read.
- `get` preview: `{page,id}` expanded, `\n` as a line break, colour codes `\033<c>` as `[cyan]`, `[red]`, ... and
  `[/]` for `\033X` (the list is in `--help`); the stored string already has `(comments)` removed.
- `check` reads the references of the files the game loads: MSCI scripts (`read text`, `sprintf`, logbook, encyclopedia,
  hotkeys, graphs, ... with constant page and id), director files (`pageid`/`textid` attributes and `{page,id}` in any
  attribute or text), type files (`nameTextId`: page 17, page 35 below id 1000; the description `nameTextId + 1`
  on page 17) and the `{page,id}` inside the texts. It checks every playable language (those that have `0001`) or
  `--lang`. It also lists the mod's text files that are shadowed, never loaded, not XML or stored under another
  `<language id>`, pages missing in some languages, ids the mod defines twice, and ids the mod shares with stock or
  x3rw texts (who wins).
- Scope: references are grouped by who supplies the file: `mod` (mod folder, `-overlay`, `--install`, mods-menu
  package), `x3rw` (its package `01.cat`), `stock`. The stock games have unresolved references of their own (missing
  type descriptions, incomplete translations, a few broken ids); check them with `--scope stock,x3rw` before
  blaming a mod.
- The same id twice in one `<page>` keeps both copies in the game, and which one a lookup finds is not predictable:
  `check` lists it under duplicates; do not ship it.
- A mod's own `x3story.obj` is replaced by x3rw's: text files that only the mod's KC object loaded are never loaded
  on x3rw. Load them from a setup script (`load text`) or MD `<load_text>`.

## Ranges in use (engine commit f6e33559a)

Counted from the installed stock games (AP: `addon/01..04.cat` + stock loose files; FL: `addon2/01..06.cat`, i.e.
with the community patch, + loose) and from x3rw's own text files:

| | AP | FL |
|---|---|---|
| Stock text files | `0001` (all pages), `0002`, `0003`, `0123` | `0001`, `0002`, `0003`, `9998` (community patch) |
| Stock pages (after folding) | 442 pages, 7..8558 | 472 pages, 7..9998 |
| Stock text ids (one language) | 39 318 | 45 413 |
| Stock pages above 7999 | 8000, 8552, 8558 | 8000, 8552, 8558, 9619, 9998 |
| x3rw files | `9500`, `9501` | `9500`, `9501` |
| x3rw pages | 9500 (26 ids, 1..200), 9501 (11 ids) | 9500 (41 ids, 1..300), 9501 (11 ids) |
| x3rw ids on stock pages | 1903: 6011 | 1903: 6011; 2003: 3400..3408 (script command names, shipped in `9500`) |

Text ids inside pages are not small: stock pages use ids up to 916 760 173 (pages 1323..1327); page 17 goes up to
240032, page 35 to 1104802 (FL). Never assume a free id from the page size; check the page in the reference or in
the game's files. Ids are 32-bit signed integers.

## Proposal: reserved ranges (not yet approved)

This is a proposal for the x3rw author to approve; until then treat it as a recommendation.

| Range | Owner | Use |
|---|---|---|
| Text files `9500`..`9599`, pages `9500`..`9599` | x3rw | x3rw's own texts. New x3rw texts go here, not onto stock pages. |
| Text files `0004`..`0099` | x3rw | FL loads `0004`+ in sequence at start; keep the sequence for x3rw so that two mods never fight over `0004`. |
| Pages 300001..399999 | nobody | folded onto low pages (see above). |
| Text files `7000`..`9499` (except numbers a stock game uses) | mods | One file number per mod, loaded by the mod's setup script (`load text: id=N`) or MD `load_text`. |
| Pages `10000`..`299999` | mods | New pages of new mods, in blocks of 100 per mod (block = page / 100). No stock or x3rw page is there. |
| Pages below `10000` already used by a vanilla mod | that mod | A ported vanilla mod keeps its page ids. |
| Ids 1 000 000 000 + 10 000 x block .. + 9 999 on stock pages (17 for type names, ...) | mods | Above every stock id and below the 32-bit limit; the same block number as the mod's pages, so two mods do not collide. |

A registry of mod blocks could live in this repository (a table appended by pull request).
