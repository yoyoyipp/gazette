# morning writer

The instructions the cloud routine follows every morning. It runs in this repository, writes the day's paper, and pushes it. The Kindle downloads `edition.json` from here.

## Each morning

1. **Work out today's date in London** (`TZ=Europe/London date +%F`). That is the edition's `date`. If `editions/<that date>.json` already exists, stop: today's paper is done.
2. **Read** `paper/editorial-brief.md` (what goes in, lengths, tone) and `paper/edition-format.md` (the exact file format). Follow both exactly.
3. **Check what's been run before.** Read the headlines and sources in the last 30 files in `editions/`. Never cover the same story again, even from a different outlet, unless there is genuinely new news on it (and then say what's new).
4. **Find stories with web search.** For each section, search for recent reporting and read the actual articles, not just search snippets. Recency limits: 48 hours for news sections, 7 days for The Oyster and The Planner. Check every story's publication date. Prefer reputable outlets (major newspapers, wire services, specialist publications, journals and universities for Discovery, courts' own judgments for The Gavel).
   - **Breaking:** include only if something genuinely major happened in the last 24 hours that a well-informed person must know today. Most days: leave it out.
   - **The Planner** is the main section. Alternate: if yesterday's Planner was a news story, today's should be a discursive piece, and the other way round (check yesterday's edition).
5. **Write each story** in the paper's own words: headline, one-sentence dek, then the body as paragraphs with a few `## ` subheadings in the long pieces. Set `source` to the publication and `published` to its date. Never invent facts, figures or quotes; if a detail can't be checked, leave it out.
6. **La Parola:** pick an intermediate Italian word (B1–B2) that hasn't appeared in the last 90 editions. Include pronunciation, part of speech (with gender for nouns), meaning, an example sentence in Italian with its English translation, and a short note on etymology or usage.
7. **Set `number`** to the previous edition's number plus one (start at 1 if `editions/` is empty).
8. **Save** the paper to both `edition.json` (what the Kindle downloads) and `editions/<date>.json` (the archive). Validate it: `python3 -I tests/check_edition.py edition.json` must say OK. Fix anything it reports.
9. **Commit and push to `main`:** message `Edition <number>, <date>`.

## Never

- Never change anything outside `edition.json` and `editions/`.
- Never push a paper that failed the check. A missing paper is better than a broken one (the Kindle keeps showing yesterday's).
- Never include emoji, HTML, or markdown links in the text.
