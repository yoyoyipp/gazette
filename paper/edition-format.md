# edition format

Each morning's paper is one file, `edition.json`, in UTF-8. The Kindle app reads it with `kindle/gazette.koplugin/edition.lua`; anything that doesn't fit these rules is quietly dropped (a bad story never breaks the whole paper).

```json
{
  "number": 7,
  "date": "2026-12-07",
  "stories": [
    {
      "section": "planner",
      "headline": "Short, plain headline",
      "dek": "One sentence saying what it is and why it matters.",
      "source": "The Guardian",
      "published": "2026-12-06",
      "byline": "Optional author name",
      "body": [
        "First paragraph.",
        "## A subheading",
        "Another paragraph."
      ]
    }
  ],
  "parola": {
    "word": "sfumatura",
    "pronunciation": "sfoo-ma-TOO-ra",
    "part": "noun, feminine",
    "meaning": "a nuance; a subtle shade of colour or meaning",
    "example_it": "Ha colto ogni sfumatura del discorso.",
    "example_en": "She caught every nuance of the speech.",
    "note": "Optional: a line of etymology or usage."
  }
}
```

## Fields

| Field | Required | Notes |
|---|---|---|
| `number` | yes | Edition number, counting up from 1 |
| `date` | yes | `YYYY-MM-DD`, the morning it's for. The Kindle treats any other date as "not today's paper" |
| `stories[].section` | yes | One of `breaking`, `discovery`, `oyster`, `gavel`, `planner`, `goodnews`. The app shows them in that order whatever order they're written in |
| `stories[].headline` | yes | Plain text. Shown at up to 2 lines on the front page |
| `stories[].dek` | no | One sentence. Shown under the headline on the story's first page |
| `stories[].source` | yes* | Publication name. *The editorial brief requires it |
| `stories[].published` | yes* | `YYYY-MM-DD` the source was published |
| `stories[].byline` | no | |
| `stories[].body` | yes | List of paragraphs, plain text. A paragraph starting `## ` is a subheading. No HTML, no markdown links |
| `parola` | no | `word` and `meaning` required; others optional |

- **No section is required.** Breaking is often absent. One story per section is normal; two is allowed.
- **Reading time** is worked out on the Kindle (about 200 words a minute), so don't include it.
- Keep text as plain Unicode: curly quotes and accented letters are fine; no emoji.
