"""Check an edition file before it goes to the Kindle.
Usage:  python3 -I tests/check_edition.py edition.json [--today YYYY-MM-DD]
Prints OK, or one line per problem (and exits 1)."""
import datetime, json, re, sys

SECTIONS = ["breaking", "discovery", "oyster", "gavel", "planner", "goodnews"]
LONG = {"oyster", "planner"}
DATE = re.compile(r"^\d{4}-\d{2}-\d{2}$")
EMOJI = re.compile("[\U0001F300-\U0001FAFF☀-➿]")

def main(argv):
    path = argv[1]
    today = argv[argv.index("--today") + 1] if "--today" in argv else None
    problems = []
    try:
        ed = json.load(open(path, encoding="utf-8"))
    except Exception as e:
        print(f"can't read {path} as JSON: {e}"); return 1
    if not isinstance(ed, dict):
        print("the file isn't a JSON object"); return 1

    d = ed.get("date")
    if not (isinstance(d, str) and DATE.match(d)):
        problems.append("date must be YYYY-MM-DD"); d = None
    if today and d and d != today:
        problems.append(f"date is {d}, expected {today}")
    if not isinstance(ed.get("number"), int) or ed["number"] < 1:
        problems.append("number must be a whole number, 1 or more")

    stories = ed.get("stories")
    if not isinstance(stories, list) or not stories:
        problems.append("stories must be a non-empty list"); stories = []
    seen = {}
    for i, s in enumerate(stories, 1):
        where = f"story {i}"
        if not isinstance(s, dict):
            problems.append(f"{where}: not an object"); continue
        sec = s.get("section")
        where = f"story {i} ({sec})"
        if sec not in SECTIONS:
            problems.append(f"{where}: section must be one of {', '.join(SECTIONS)}")
        seen[sec] = seen.get(sec, 0) + 1
        for field in ("headline", "dek", "source", "published"):
            if not (isinstance(s.get(field), str) and s[field].strip()):
                problems.append(f"{where}: missing {field}")
        pub = s.get("published")
        if d and isinstance(pub, str) and DATE.match(pub):
            age = (datetime.date.fromisoformat(d) - datetime.date.fromisoformat(pub)).days
            limit = None if sec in LONG else 2  # Oyster and Planner: any age
            if age < 0:
                problems.append(f"{where}: published {pub} is after the edition date")
            elif limit is not None and age > limit:
                problems.append(f"{where}: published {pub} is {age} days old (limit {limit})")
        elif pub is not None:
            problems.append(f"{where}: published must be YYYY-MM-DD")
        body = s.get("body")
        if not (isinstance(body, list) and body and all(isinstance(p, str) and p.strip() for p in body)):
            problems.append(f"{where}: body must be a list of non-empty paragraphs"); body = []
        text = " ".join([s.get("headline") or "", s.get("dek") or ""] + body)
        if re.search(r"<[a-zA-Z/][^>]*>|\]\(http", text):
            problems.append(f"{where}: contains HTML or a markdown link")
        if EMOJI.search(text):
            problems.append(f"{where}: contains emoji")
        words = len(" ".join(body).split())
        lo, hi = (700, 1400) if sec in LONG else (250, 800)
        if not lo <= words <= hi:
            problems.append(f"{where}: body is {words} words (aim {lo}-{hi})")
    for sec, n in seen.items():
        if n > 2:
            problems.append(f"{sec}: {n} stories (at most 2)")
    for sec in ("planner",):
        if sec not in seen:
            problems.append("The Planner is missing (it's the main section)")

    p = ed.get("parola")
    if not isinstance(p, dict):
        problems.append("parola is missing")
    else:
        for field in ("word", "pronunciation", "part", "meaning", "example_it", "example_en"):
            if not (isinstance(p.get(field), str) and p[field].strip()):
                problems.append(f"parola: missing {field}")

    if problems:
        for line in problems: print(line)
        return 1
    print(f"OK: edition {ed['number']}, {d}, {len(stories)} stories")
    return 0

if __name__ == "__main__":
    sys.exit(main(sys.argv))
