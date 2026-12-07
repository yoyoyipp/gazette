# morning writer

The instructions the cloud routine follows every morning. It runs in this repository, writes the day's paper, and pushes it. The Kindle downloads `edition.json` from here.

## Each morning

1. **Work out today's date in London** (`TZ=Europe/London date +%F`). That is the edition's `date`. If `editions/<that date>.json` already exists, stop: today's paper is done.
2. **Read** `paper/editorial-brief.md` (what goes in, lengths, tone) and `paper/edition-format.md` (the exact file format). Follow both exactly.
3. **Check what's been run before.** Read the headlines and sources in the last 30 files in `editions/`. Never cover the same story again, even from a different outlet, unless there is genuinely new news on it (and then say what's new).
4. **Find stories.** Use web search (try `extended` mode and `site:` searches when standard results are thin or old), then open and read the actual article with WebFetch before using it. Search snippets alone are never enough: you need the article's real publication date and content. Recency limits: 48 hours for news sections. The Oyster and The Planner have **no age limit**: choose what's genuinely interesting and well argued, whether it came out this week or years ago (an older piece should still speak to something now). Still give its real publication date.
   - **Some sites refuse AI fetching** ("unable to fetch", 403, paywall). That is the site's choice: don't get round it (no curl, no mirrors, no caches). Move on to another outlet covering the same story, or another story.
   - **Be persistent.** Try at least five different outlets for a section before leaving it out. Good places to start (all reputable; whether each one lets you fetch can change, so just try):
     - Discovery: Vittles (food), Aeon and Noema (ideas, science), NBER (new economics research: the NBER Digest and working-paper summaries), EurekAlert!, ScienceDaily, phys.org, The Conversation, New Scientist, Smithsonian Magazine, Nature News, university newsrooms
     - The Oyster: Foreign Affairs, Noema, Aeon, London Review of Books, The Atlantic, Financial Times, Jacobin, The Conversation, PBS NewsHour, Al Jazeera, Chatham House, Foreign Policy, Lowy Institute's The Interpreter, Council on Foreign Relations, Carnegie Endowment, UN News, Devex
     - The Gavel: SCOTUSblog, PBS NewsHour (ICC and international courts), Courthouse News Service, Law Gazette, Legal Cheek, The Conversation, courts' own judgment pages (e.g. supremecourt.uk, curia.europa.eu, echr.coe.int)
     - The Planner: Places Journal, Noema, Financial Times, The Atlantic, Jacobin, NBER (housing economics), South China Morning Post and The Standard (Hong Kong housing), The Conversation, Dezeen, Planning (planningresource.co.uk), Inside Housing, Shelterforce, Next City, Strong Towns, Centre for Cities, Housing Today
     - Good News: Positive News, Reasons to be Cheerful, The Optimist Daily, Good Good Good, UN News
     - Breaking: AP News, Reuters, NPR, PBS NewsHour, Sky News, Euronews, Al Jazeera (only if something truly major happened)
   - **Italy and Hong Kong** stories can go in any section they fit: Il Sole 24 Ore (English edition), ANSA English, South China Morning Post, The Standard.
   - **Yoyo's favourite outlets come first** (the first names in each list above, plus Literary Hub for anything bookish that fits a section). Several are partly paywalled (FT, The Atlantic, Foreign Affairs, LRB): use what you can actually read; if an article is behind a paywall, don't write it up from its teaser.
   - **Aggregators** (Ground News, Google News) are for finding stories only: always read and credit the original outlet.
   - **Breaking:** include only if something genuinely major happened in the last 24 hours that a well-informed person must know today. Most days: leave it out.
   - **The Planner** is the main section. Alternate: if yesterday's Planner was a news story, today's should be a discursive piece, and the other way round (check yesterday's edition).
   - **A short paper beats no paper.** If a section has nothing you could verify after a proper try, leave it out. Publish as long as there is a Planner story and at least two other stories. Only push nothing if even that isn't possible, and then say which outlets you tried and what went wrong.
5. **Write each story** in the paper's own words: headline, one-sentence dek, then the body as paragraphs with a few `## ` subheadings in the long pieces. Set `source` to the publication and `published` to its date. Never invent facts, figures or quotes; if a detail can't be checked, leave it out.
6. **La Parola:** pick an intermediate Italian word (B1–B2) that hasn't appeared in the last 90 editions. Never copy anything from `paper/sample-edition.json` (it's a layout test, not a source), including its word. Include pronunciation, part of speech (with gender for nouns), meaning, an example sentence in Italian with its English translation, and a short note on etymology or usage.
7. **Set `number`** to the previous edition's number plus one (start at 1 if `editions/` is empty).
8. **Save** the paper to both `edition.json` (what the Kindle downloads) and `editions/<date>.json` (the archive). Validate it: `python3 -I tests/check_edition.py edition.json` must say OK. Fix anything it reports.
9. **Commit and push to `main`:** message `Edition <number>, <date>`.

## Never

- Never change anything outside `edition.json` and `editions/`.
- Never push a paper that failed the check. A missing paper is better than a broken one (the Kindle keeps showing yesterday's).
- Never include emoji, HTML, or markdown links in the text.
