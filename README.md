# gazette

My own morning paper for my (jailbroken) Kindle, and Mote: a little star-eating creature who lives in it.

## What's here

- `kindle/gazette.koplugin/`: the Gazette app for KOReader
  - `main.lua`: draws the pages (The Nest, Puzzle)
  - `nest.lua`: Mote's rules (hunger, energy, moods, Field Notes diary)
  - `puzzle.lua`: Starword's rules (scoring, on-screen keyboard)
  - `creature.lua`: Mote's pixel art, one set of face changes per mood
  - `puzzlewords.lua`: the daily words, which you can edit (lowercase, 5 letters)
  - `fonts/`: Instrument Serif (titles), Libre Caslon Text (other serif text), DM Mono (small labels). Free Google Fonts, licences included
- `tests/`: checks run on the Mac with `sh tests/run_tests.sh` (the screen test mimics the Kindle's KOReader v2026.07, including how it finds fonts)
- `previews/creature-moods.png`: Mote's eight moods

The paper itself (daily stories + automatic download) isn't built yet. What goes in it is decided in `paper/editorial-brief.md`.

## Putting it on the Kindle

1. Plug the Kindle into the Mac. It shows up as a drive called **Kindle**.
2. Go to `koreader` → `plugins`.
3. **First time only:** delete the old `dino.koplugin` folder if it's there.
4. Copy the whole `gazette.koplugin` folder (from `kindle/` here) into `plugins`.
5. Eject, open KOReader. If it was already open: top menu → ⋮ → **Exit** → **Restart KOReader**.
6. Top menu → **Tools** (wrench) → **Gazette**.

To update later, repeat steps 1–5, replacing the folder. Mote's progress is saved separately (`koreader/settings/gazette.lua`), so updates don't reset him. Delete that file to hatch a new Mote.

## How it works

- **Hold anywhere** to close. The underlined link top-left switches between The Nest and Puzzle.
- **Starword:** tap letters on the keyboard, then **Enter**. Dark tile = right letter, right place; light grey = in the word, wrong place; faded = not in the word. Keys fade the same way.
- Solving it puts **one star in the jar** (once a day).
- **Feed a star**: belly up one notch (max 5). Not while he's asleep.
- **Tuck in / Goodnight**: Goodnight shows while he's asleep; tap it to wake him.
- Belly drops a notch every 8h awake (16h asleep). Energy drops a notch every 4h awake and comes back a notch every 1.5h asleep.
- **Moods** (first match wins): asleep → *Dreaming*; empty belly → *Gloomy*; nearly empty → *Grumpy*; tired → *Drowsy*; fed in the last 2h → *Pleased* (*Delighted* if you also solved today's puzzle); peckish → *Restless*; full → *Pleased*; otherwise *Curious*.
- **Field Notes**: a new diary line every day, plus a line each time you feed him, tuck him in or wake him.
- To rename him, change `DEFAULT_NAME` in `nest.lua` before he hatches, or edit `name` in his save file.
