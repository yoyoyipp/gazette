# Gazette

Yoyo's personal morning paper for her **jailbroken Kindle Paperwhite 5** (1236×1648, KOReader **v2026.07.2**), plus Mote, a pixel creature who lives in it. Inspired by "Pip's Gazette" (an Instagram reel). Started 7 Dec 2026. Personal project, nothing to do with the Mark Beaumont site.

Yoyo is not a developer: explain in plain English, and test before saying something works. Her plain-English note on this project is `~/Desktop/PERSONAL/home/core/ai/kindle gazette.md`; update it when something meaningful changes.

## Status

- **Built and working on the Kindle:** the KOReader app `gazette.koplugin` with **The Nest** (Mote) and **Puzzle** (Starword).
- **Built, passing Mac tests, not yet seen on the Kindle (7 Dec 2026):** the **Front Page** (the app now opens on it: masthead, Mote strip, one row per story, La Parola, Puzzle), **story pages** (tap Next page / swipe left; split to fit the screen) and **La Parola**. It reads `koreader/gazette/edition.json` on the Kindle and downloads a new one over WiFi from `EDITION_URL` in `main.lua` (raw GitHub URL of `edition.json` in this repo). If today's paper is already saved and WiFi is on, opening the Gazette quietly re-downloads it and redraws only if the file changed (`checkForNewer`), so a same-day re-run of the writer reaches the Kindle. To re-run the writer for a day that already has a paper, rename `editions/<date>.json` first (the writer stops if it exists).
- **Public repo:** https://github.com/yoyoyipp/gazette (whole project; Yoyo chose public so the Kindle needs no login). `edition.json` at the top is today's paper; `editions/` is the archive used to avoid repeats.
- **Morning writer:** cloud scheduled task `gazette-morning-edition` (https://claude.ai/code/routines/trig_01T9LgccY4B4yVNi78Vyjw3g), daily at 06:30 UTC (06:30 GMT / 07:30 BST, so before 8:00 London all year), Sonnet, no connectors (it reads untrusted web pages; keep it that way). It follows `paper/morning-writer.md`, validates with `tests/check_edition.py`, and pushes straight to `main`. Change what it writes by editing those paper/ files and pushing, not the task.
- Editorial rules and section names live in `paper/editorial-brief.md`. Sections: **Breaking, Discovery, The Oyster** (world affairs), **The Gavel** (law), **The Planner** (housing & urban planning, her main interest), **Good News**, plus **La Parola** (Italian word of the day, intermediate). Recent stories only, always with source and date, never repeated.

## Layout

```
kindle/gazette.koplugin/   # the KOReader app (copied to the Kindle as-is)
  main.lua                 # drawing only: pages, header/footer, Tap wrapper, fonts, colours
  nest.lua                 # Mote's rules: hunger, energy, moods, stars, Field Notes
  puzzle.lua               # Starword rules: scoring, on-screen typing, keyboard shading
  creature.lua             # Mote's pixel art: 20x26 BASE + per-mood row overrides
  puzzlewords.lua          # daily answer list (lowercase, 5 letters, no duplicates)
  edition.lua              # reads edition.json: drops bad stories, section order, reading time, page splitting
  fonts/                   # bundled fonts + OFL licences
  _meta.lua                # menu name/description (no `name` field: deprecated)
tests/run_tests.sh         # runs everything below
tests/test_rules.lua       # rules (pure Lua)
tests/test_screen.lua      # real main.lua with stand-in KOReader widgets; "taps" through every page
tests/make_fixture.py      # turns the sample edition into today's test paper for test_screen
tests/check_edition.py     # validates a real edition (fields, dates, lengths) before it's pushed
paper/editorial-brief.md   # what goes in each edition
paper/edition-format.md    # the edition.json format
paper/sample-edition.json  # hand-written sample (not real news) for testing the layout
paper/morning-writer.md    # the daily routine's instructions
previews/                  # PNGs shown to Yoyo (moods, font options, font mix)
```

`scripts/make_sleepscreen.py` draws the KOReader sleep screen (`sleepscreen/mote-asleep.png`, copied to `koreader/screensaver/` on the Kindle). Yoyo's choices: small Mote asleep, pixel garden (original sprites, not the stock reference she showed), stars, the Wordsworth stanza in flat DM Mono lines, no titles, no credit.

Rules files have no screen code, so they're testable on the Mac. Keep it that way.

## Testing

`sh tests/run_tests.sh` (needs `luajit`, installed via Homebrew). The screen test runs inside a pretend KOReader folder (`fonts/` + `plugins/gazette.koplugin`) with a font loader that behaves like v2026.07's. It catches crashes and wiring mistakes, **not appearance**. Only a photo from the Kindle shows that. To preview art or fonts before Yoyo copies anything, render a PNG with Python/PIL from the real data or font files and show it to her.

## Putting it on the Kindle

When the Kindle is plugged in it mounts at `/Volumes/Kindle`. Copy with:

```
rsync -a --delete --exclude ".DS_Store" --exclude "._*" kindle/gazette.koplugin/ /Volumes/Kindle/koreader/plugins/gazette.koplugin/
```

Then `diff -rq` to confirm. Yoyo ejects and restarts KOReader (⋮ → Exit → Restart KOReader), then Tools → Gazette.

**Debugging:** KOReader's log is `/Volumes/Kindle/koreader/crash.log` (read it with `grep -a`). Check it before guessing. The Kindle's own KOReader source is in `/Volumes/Kindle/koreader/frontend/`. Read that rather than GitHub master, which is newer and differs.

## Hard-won rules

- **Fonts:** this KOReader's `Font:getFace` always prepends `./fonts/`, even to absolute or `./` paths. `main.lua` therefore tries `../plugins/gazette.koplugin/fonts/<file>` first, remembers what loads, and falls back to built-ins (with a log line) instead of crashing. Don't "simplify" this.
- **Font roles:** `FONT.title` = Instrument Serif (big names: Mote, Starword, masthead). `FONT.text` / `FONT.italic` = Libre Caslon Text (all other serif text). `FONT.label` / `FONT.labelmed` = DM Mono (small uppercase labels, buttons). Yoyo chose these; Instrument Serif alone looked "squashed".
- Libre Caslon **italic** turns "st" into a ligature by default. `text()` inserts a zero-width non-joiner automatically.
- DM Mono has **no arrow glyphs**. Links are underlined words, not arrows.
- Don't letter-space mono labels with thin spaces: every gap renders a full character wide.
- **E-ink greys render much lighter than on a monitor.** The palette in `main.lua` leans dark on purpose. Don't lighten it.
- **Never use the `"fast"` refresh.** It's black-and-white only and makes grey letters, borders and keys vanish. Use `"ui"`, and `"full"` when switching pages.
- **Gestures:** story pages turn by swipe, by the Next/Previous page links, or by tapping the left/right third of the screen (`onTapZone`, which only fires for taps no link took). The plugin registers a Dispatcher action `gazette_open` ("Open Gazette") so Yoyo can put it on a gesture.
- Mote's save is `koreader/settings/gazette.lua` (key `mote`), separate from the app, so updates never reset him.
- `PixelArt` colours: `#` ink, `o` paper (inside the head), `g` grey, `.` transparent. Every sprite row must be exactly 20 characters (tests check this).
