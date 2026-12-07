-- Checks Mote's rules and the Starword puzzle.
-- Run from the gazette folder:  luajit tests/test_rules.lua
package.path = "kindle/gazette.koplugin/?.lua;" .. package.path
local Nest = require("nest")
local Puzzle = require("puzzle")
local Creature = require("creature")
local WORDS = require("puzzlewords")
local Edition = require("edition")

local passed, failed = 0, 0
local function check(name, cond)
    if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. name) end
end
local function same(a, b) return table.concat(a, ",") == table.concat(b, ",") end
local H = 3600
local DAY = "2026-12-07"

---------------------------------------------------------------- word list
local seen = {}
for _, w in ipairs(WORDS) do
    check("word is 5 lowercase letters: " .. w, #w == 5 and w:match("^%l+$"))
    check("no duplicate: " .. w, not seen[w]); seen[w] = true
end

---------------------------------------------------------------- creature art
for _, mood in ipairs({ "curious", "pleased", "delighted", "restless", "grumpy", "gloomy", "drowsy", "asleep" }) do
    local rows = Creature.sprite(mood)
    local ok = #rows == Creature.HEIGHT
    for _, r in ipairs(rows) do ok = ok and #r == Creature.WIDTH and not r:find("[^#og%.]") end
    check("sprite " .. mood .. " is a clean 20x26 grid", ok)
end
check("unknown mood falls back to curious", same(Creature.sprite("nonsense"), Creature.sprite("curious")))

---------------------------------------------------------------- scoring
check("all hits", same(Puzzle.score("crane", "crane"), {"hit","hit","hit","hit","hit"}))
check("all miss", same(Puzzle.score("fudgy", "crane"), {"miss","miss","miss","miss","miss"}))
check("near", same(Puzzle.score("nacre", "crane"), {"near","near","near","near","hit"}))
check("repeat letter, once in answer", same(Puzzle.score("eerie", "crane"), {"miss","miss","near","miss","hit"}))
check("repeat letter in answer", same(Puzzle.score("loose", "moose"), {"miss","hit","hit","hit","hit"}))
check("speed vs abide", same(Puzzle.score("speed", "abide"), {"miss","miss","near","miss","near"}))

check("same word all day", Puzzle.pick_word(WORDS, DAY) == Puzzle.pick_word(WORDS, DAY))
local distinct, n = {}, 0
for d = 1, 28 do distinct[Puzzle.pick_word(WORDS, string.format("2026-02-%02d", d))] = true end
for _ in pairs(distinct) do n = n + 1 end
check("varied words across a month (" .. n .. ")", n >= 25)

---------------------------------------------------------------- on-screen keyboard
local function type_word(s, w) for i = 1, #w do Puzzle.type_letter(s, w:sub(i, i)) end end

local s = Nest.new_state(0, DAY)
Puzzle.ensure_game(s, WORDS, DAY)
local answer = s.game.answer
local wrong = answer == "zebra" and "tiger" or "zebra"

type_word(s, "abc")
check("typing builds the row", s.game.typing == "abc")
check("enter with 3 letters refused", not (Puzzle.submit(s)) and #s.game.guesses == 0)
type_word(s, "defg")
check("row stops at 5 letters", s.game.typing == "abcde")
Puzzle.delete_letter(s); Puzzle.delete_letter(s)
check("delete removes letters", s.game.typing == "abc")
for _ = 1, 10 do Puzzle.delete_letter(s) end
check("delete on empty row is harmless", s.game.typing == "")

type_word(s, wrong)
check("wrong guess accepted", (Puzzle.submit(s)) and #s.game.guesses == 1 and s.game.typing == "")
check("no star for a wrong guess", s.stars == 0)

local ks = Puzzle.letter_states(s.game)
local marks = Puzzle.score(wrong, answer)
local consistent = true
for i = 1, 5 do
    local ch = wrong:sub(i, i)
    if marks[i] == "hit" and ks[ch] ~= "hit" then consistent = false end
end
check("keyboard shading keeps the best result per letter", consistent)
check("untried letters have no shading", ks["q"] == nil or wrong:find("q"))

type_word(s, answer:upper())
check("right guess wins (any case)", (Puzzle.submit(s)) and s.game.won and s.game.done)
check("star earned", s.stars == 1 and s.total_wins == 1)
type_word(s, answer)
check("no typing after solving", s.game.typing == "")
check("can't win twice", not (Puzzle.submit(s)) and s.stars == 1)
Puzzle.ensure_game(s, WORDS, DAY)
check("same day keeps the game", s.game.won)
Puzzle.ensure_game(s, WORDS, "2026-12-08")
check("new day, fresh game", not s.game.done and #s.game.guesses == 0 and s.game.typing == "")

local lose = Nest.new_state(0, DAY)
Puzzle.ensure_game(lose, WORDS, DAY)
local w2 = lose.game.answer == "zebra" and "tiger" or "zebra"
for _ = 1, 6 do type_word(lose, w2); Puzzle.submit(lose) end
check("six misses ends the game with no star", lose.game.done and not lose.game.won and lose.stars == 0)

---------------------------------------------------------------- feeding & bed
local p = Nest.new_state(0, DAY) -- fullness 3, energy 4
check("can't feed with an empty jar", not (Nest.feed(p, 0, DAY, "08:00")) and p.fullness == 3)
p.stars = 3
check("feeding uses a star", Nest.feed(p, 10, DAY, "08:00") and p.stars == 2 and p.fullness == 4)
check("feeding writes a note", #p.notes == 1 and p.notes[1].time == "08:00")
Nest.feed(p, 20, DAY, "08:01")
check("full at 5, star kept", p.fullness == 5 and not (Nest.feed(p, 30, DAY, "08:02")) and p.stars == 1)
check("tuck in", Nest.sleep(p, 40, DAY, "22:00") and p.asleep)
check("no feeding while asleep", not (Nest.feed(p, 50, DAY, "22:01")))
check("can't tuck in twice", not (Nest.sleep(p, 50, DAY, "22:01")))
check("wake", Nest.wake(p, 60, DAY, "07:00") and not p.asleep)
check("only the last 4 notes kept", #p.notes == 4)

---------------------------------------------------------------- time passing
local t = Nest.new_state(0, DAY) -- fullness 3, energy 4
Nest.tick(t, 7 * H)
check("7h awake: hunger unchanged, energy -1", t.fullness == 3 and t.energy == 3)
Nest.tick(t, 8 * H)
check("8h awake: hunger -1, energy -2 total", t.fullness == 2 and t.energy == 2)
Nest.sleep(t, 8 * H, DAY, "x")
Nest.tick(t, 8 * H + 3 * H)
check("3h asleep: energy back up 2", t.energy == 4)
Nest.tick(t, 8 * H + 30 * H)
check("energy caps at 5", t.energy == 5)
check("slower hunger asleep (30h asleep = 1 notch)", t.fullness == 1)
Nest.tick(t, 1000 * H)
check("hunger never below 0", t.fullness == 0)
check("clock going backwards is harmless", Nest.tick(t, 0) and t.fullness == 0)

---------------------------------------------------------------- moods
local function mood_of(fields, now)
    local m = Nest.new_state(0, DAY)
    for k, v in pairs(fields) do m[k] = v end
    return Nest.mood(m, now or 100 * H, DAY)
end
check("asleep beats everything", mood_of{ asleep = true, fullness = 0 } == "asleep")
check("empty = gloomy", mood_of{ fullness = 0 } == "gloomy")
check("nearly empty = grumpy", mood_of{ fullness = 1 } == "grumpy")
check("tired = drowsy", mood_of{ fullness = 3, energy = 1 } == "drowsy")
check("just fed = pleased", mood_of({ fullness = 3, last_fed = 100 * H - 60 }) == "pleased")
check("just fed after solving = delighted",
    mood_of({ fullness = 3, last_fed = 100 * H - 60, game = { date = DAY, won = true } }) == "delighted")
check("solved yesterday doesn't count",
    mood_of({ fullness = 3, last_fed = 100 * H - 60, game = { date = "2026-12-06", won = true } }) == "pleased")
check("fed 3h ago wears off", mood_of({ fullness = 3, last_fed = 97 * H }) == "curious")
check("peckish = restless", mood_of{ fullness = 2 } == "restless")
check("full = pleased", mood_of{ fullness = 4 } == "pleased")
check("otherwise curious", mood_of{ fullness = 3 } == "curious")
for _, m in ipairs({ "asleep", "gloomy", "grumpy", "drowsy", "pleased", "delighted", "restless", "curious" }) do
    check("mood has a label: " .. m, type(Nest.mood_label(m)) == "string")
end
check("hunger labels 0..5", Nest.hunger_label({ fullness = 0 }) == "Starving" and Nest.hunger_label({ fullness = 5 }) == "Stuffed")
check("energy says Asleep when asleep", Nest.energy_label({ asleep = true, energy = 2 }) == "Asleep")

---------------------------------------------------------------- Field Notes
local f = Nest.new_state(0, DAY)
check("first daily note", Nest.ensure_daily_note(f, DAY) and #f.notes == 1)
check("only one daily note per day", not Nest.ensure_daily_note(f, DAY) and #f.notes == 1)
Nest.ensure_daily_note(f, "2026-12-08")
check("new day, new note, newest first", #f.notes == 2 and f.notes[1].day == 2)
check("name filled in", f.notes[1].text:find("Mote") and not f.notes[1].text:find("{name}"))
f.name = "Bean"
Nest.ensure_daily_note(f, "2026-12-09")
check("renaming works in notes", f.notes[1].text:find("Bean"))
check("older note shows Day N", Nest.note_label(f.notes[2], "2026-12-09") == "Day 2")
Nest.feed(f, 0, "2026-12-09", "09:15") -- (jar empty, so this is refused...)
f.stars = 1; f.fullness = 3
Nest.feed(f, 0, "2026-12-09", "09:15")
check("today's action note shows its time", Nest.note_label(f.notes[1], "2026-12-09") == "09:15")
check("next day it shows Day N", Nest.note_label(f.notes[1], "2026-12-10") == "Day 3")
check("age: day 1 on hatch day", Nest.age_days(f, DAY) == 1 and Nest.age_days(f, "2027-01-06") == 31)

---------------------------------------------------------------- the edition file
do
    local words = function(n) return (string.rep("word ", n)):gsub(" $", "") end
    local ed, err = Edition.normalize({
        number = "7", date = "2026-12-07",
        stories = {
            { section = "planner", headline = "Homes", source = "The Guardian", published = "2026-12-06",
              body = { words(390), "## Why", "" } },
            { section = "breaking", headline = "Big news", body = { "Short." } },
            { section = "sport", headline = "Not a section", body = { "x" } },
            { section = "gavel", headline = "   ", body = { "no headline" } },
            { section = "oyster", headline = "No body", body = {} },
            { section = "oyster", headline = "Body not a list", body = "text" },
            { section = "goodnews", headline = "First good", body = { "a" } },
            { section = "goodnews", headline = "Second good", body = { "b" } },
            "not a story",
        },
        parola = { word = "sfumatura", meaning = "nuance", note = "" },
    })
    check("edition reads", ed ~= nil and err == nil)
    check("number becomes a number", ed.number == 7)
    check("bad stories dropped, good ones kept", #ed.stories == 4)
    local order = {}
    for _, st in ipairs(ed.stories) do table.insert(order, st.headline) end
    check("sections in the brief's order, writer's order kept within one",
        same(order, { "Big news", "Homes", "First good", "Second good" }))
    check("empty paragraphs dropped", #ed.stories[2].body == 2)
    check("reading time ~2 min for ~400 words", ed.stories[2].minutes == 2)
    check("short story still counts as 1 min", ed.stories[1].minutes == 1)
    check("total minutes adds up", ed.total_minutes == 5)
    check("missing optional fields are nil", ed.stories[1].source == nil and ed.stories[1].dek == nil)
    check("parola kept, empty note dropped", ed.parola.word == "sfumatura" and ed.parola.note == nil)

    check("no date is rejected", Edition.normalize({ stories = {} }) == nil)
    check("bad date is rejected", Edition.normalize({ date = "7 Dec", stories = {} }) == nil)
    check("empty paper is rejected", select(2, Edition.normalize({ date = "2026-12-07", stories = {} })) == "edition is empty")
    check("parola alone is a paper", Edition.normalize({ date = "2026-12-07", parola = { word = "a", meaning = "b" } }) ~= nil)
    check("not a table is rejected", Edition.normalize("hello") == nil)

    check("long date", Edition.long_date("2026-12-07") == "Monday, 7 December 2026")
    check("short date", Edition.short_date("2026-12-06") == "6 Dec" and Edition.short_date("2027-01-01") == "1 Jan")
    check("odd dates pass through", Edition.short_date("soon") == "soon")
    check("section names", Edition.section_name("oyster") == "The Oyster" and Edition.section_name("goodnews") == "Good News")

    local parts = Edition.split_sentences("One thing. Two things! \"Three?\" Four")
    check("sentences split", #parts == 4 and parts[1] == "One thing." and parts[3] == "\"Three?\"" and parts[4] == "Four")
    check("no full stop keeps the paragraph", #Edition.split_sentences("just words") == 1)

    local function b(h, heading) return { h = h, heading = heading or false } end
    local pages = Edition.paginate({ b(40), b(40), b(40) }, 100, 100, 0)
    check("blocks fill pages in order", #pages == 2 and pages[1].last == 2 and pages[2].first == 3)
    pages = Edition.paginate({ b(30), b(30), b(30) }, 50, 100, 5)
    check("first page can be shorter (title on it)", pages[1].last == 1 and pages[2].first == 2 and pages[2].last == 3)
    pages = Edition.paginate({ b(40), b(10, true), b(40) }, 60, 100, 0)
    check("a subheading never ends a page", pages[1].last == 1 and pages[2].first == 2)
    pages = Edition.paginate({ b(500) }, 100, 100, 0)
    check("a block taller than a page still gets its own page", #pages == 1 and pages[1].first == 1)
    local covered = 0
    for _, pg in ipairs(Edition.paginate({ b(30), b(10, true), b(30), b(30), b(10, true), b(60) }, 40, 70, 5)) do
        covered = covered + (pg.last - pg.first + 1)
        check("every page has at least one block", pg.last >= pg.first)
    end
    check("every block appears exactly once", covered == 6)
end

print(string.format("%d passed, %d failed", passed, failed))
os.exit(failed == 0 and 0 or 1)
