"""Copy the sample edition with today's date, and write it as a Lua table
for the screen test (the Mac has no KOReader JSON reader)."""
import datetime, json, sys

src, json_out, lua_out = sys.argv[1:4]
ed = json.load(open(src, encoding="utf-8"))
ed["date"] = datetime.date.today().isoformat()
ed["number"] = 1  # the sample is No. 0, which the app never treats as a real paper
json.dump(ed, open(json_out, "w", encoding="utf-8"), ensure_ascii=False, indent=1)

def lua(v):
    if isinstance(v, bool): return "true" if v else "false"
    if isinstance(v, (int, float)): return repr(v)
    if isinstance(v, str): return "\"" + "".join(c if c not in "\\\"\n" else {"\\": "\\\\", "\"": "\\\"", "\n": "\\n"}[c] for c in v) + "\""
    if isinstance(v, list): return "{" + ", ".join(lua(x) for x in v) + "}"
    if isinstance(v, dict): return "{" + ", ".join("[%s] = %s" % (lua(k), lua(x)) for k, x in v.items()) + "}"
    if v is None: return "nil"
    raise TypeError(v)

open(lua_out, "w", encoding="utf-8").write("return " + lua(ed) + "\n")
