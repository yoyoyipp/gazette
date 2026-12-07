-- Loads the real screen code with stand-in KOReader parts, then "taps"
-- through every page. Catches crashes and wiring mistakes, NOT how it looks.
-- Don't run directly: use tests/run_tests.sh, which sets up a pretend
-- KOReader folder (fonts/ + plugins/gazette.koplugin) and runs this inside it.
package.path = "plugins/gazette.koplugin/?.lua;" .. package.path

local function class()
    local C = {}
    C.__index = C
    function C:extend(o) o = o or {}; o.__index = o; return setmetatable(o, self) end
    function C:new(o) o = o or {}; setmetatable(o, self); self.__index = self; if o.init then o:init() end; return o end
    function C:getSize() return self.dimen or { w = 10, h = 10 } end
    return C
end
for _, m in ipairs({ "ui/widget/container/centercontainer", "ui/widget/container/framecontainer",
    "ui/widget/horizontalgroup", "ui/widget/horizontalspan", "ui/widget/container/inputcontainer",
    "ui/widget/container/leftcontainer", "ui/widget/linewidget", "ui/widget/overlapgroup",
    "ui/widget/textwidget", "ui/widget/verticalgroup", "ui/widget/verticalspan",
    "ui/widget/widget", "ui/widget/container/widgetcontainer", "ui/gesturerange", "ui/widget/infomessage" }) do
    package.preload[m] = function() return class() end
end
-- Text boxes: about 20 characters a line, 30px a line, so long stories need several pages.
package.preload["ui/widget/textboxwidget"] = function()
    local C = class()
    local function lines(self)
        local n = math.max(1, math.ceil(#(self.text or "") / 20))
        if self.height then n = math.min(n, math.floor(self.height / 30)) end
        return n
    end
    function C:getAllLineCount() return math.max(1, math.ceil(#(self.text or "") / 20)) end
    function C:getLineHeight() return 30 end
    function C:getSize() return { w = self.width or 10, h = lines(self) * 30 } end
    return C
end
package.preload["ui/geometry"] = function() local G = class(); G.init = nil; return G end
local colors = {}
package.preload["ffi/blitbuffer"] = function()
    return setmetatable({}, { __index = function(_, k) colors[k] = true; return k end })
end
package.preload["datastorage"] = function() return {
    getSettingsDir = function() return "/x" end, getDataDir = function() return "./data" end } end
-- The real JSON reader isn't available on the Mac; run_tests.sh turns the sample
-- edition into edition_fixture.lua, and this stand-in returns it.
package.preload["json"] = function() return { decode = function(data)
    if not data:find('"stories"') then error("not json") end
    return dofile("edition_fixture.lua")
end } end
local online = false
package.preload["ui/network/manager"] = function() return {
    isOnline = function() return online end, runWhenOnline = function(_, cb) cb() end } end
-- Pretend internet: `serve` is nil (404, no paper yet) or the text of edition.json.
local serve, requests = nil, {}
package.preload["socket.http"] = function() return { request = function(req)
    table.insert(requests, req.url)
    if not serve then return 1, 404, {}, "HTTP/1.1 404 Not Found" end
    req.sink(serve); req.sink(nil)
    return 1, 200, {}, "HTTP/1.1 200 OK"
end } end
package.preload["socket"] = function() return { skip = function(_, ...) return select(2, ...) end } end
package.preload["socketutil"] = function() return { set_timeout = function() end, reset_timeout = function() end,
    table_sink = function(t) return function(chunk) if chunk then table.insert(t, chunk) end return 1 end end } end
package.preload["libs/libkoreader-lfs"] = function() return { mkdir = function() end } end
package.preload["device"] = function() return { screen = {
    getWidth = function() return 1236 end, getHeight = function() return 1648 end,
    scaleBySize = function(_, n) return math.floor(n * 1.9) end } } end
-- Behaves exactly like the font loader in KOReader v2026.07 (the Kindle's):
-- whatever name it's given, it looks for "./fonts/<name>". Returns nil when
-- the file isn't there (which is what crashed/fell back in earlier versions).
local fonts_asked, fonts_failed = {}, {}
package.preload["ui/font"] = function() return { getFace = function(_, f)
    fonts_asked[f] = true
    if f == "cfont" then return {} end
    local fh = io.open("./fonts/" .. f, "rb")
    if fh then fh:close(); return {} end
    fonts_failed[f] = true
    return nil
end } end
package.preload["logger"] = function() return { warn = function() end, info = function() end } end
package.preload["gettext"] = function() return function(s) return s end end
local store = {}
package.preload["luasettings"] = function() return { open = function() return {
    readSetting = function(_, k) return store[k] end, saveSetting = function(_, k, v) store[k] = v end,
    flush = function() end } end } end
local shown, closed, last_closed = {}, 0, nil
package.preload["ui/uimanager"] = function() return {
    show = function(_, w) table.insert(shown, w) end, close = function(_, w) closed = closed + 1; last_closed = w end,
    setDirty = function() end, nextTick = function(_, f) f() end, forceRePaint = function() end,
    scheduleIn = function() end } end

local actions = {}
package.preload["dispatcher"] = function() return { registerAction = function(_, name, v) actions[name] = v end } end
local Gazette = require("main")
local Puzzle = require("puzzle")

-- Find every tappable thing on screen and what it says.
local function first_text(node, depth)
    depth = depth or 0
    if type(node) ~= "table" or depth > 12 then return nil end
    if type(node.text) == "string" then return node.text end
    for _, child in ipairs(node) do
        local t = first_text(child, depth + 1); if t then return t end
    end
end
local function taps(node, out, depth)
    out = out or {}; depth = depth or 0
    if type(node) ~= "table" or depth > 40 then return out end
    if type(node.callback) == "function" then
        local t = first_text(node) or "?"
        out[(t:gsub("\u{2009}", ""))] = node.callback
    end
    for _, child in ipairs(node) do taps(child, out, depth + 1) end
    return out
end

local passed, failed = 0, 0
local function check(name, cond)
    if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. name) end
end

local items = {}
Gazette:new{ ui = { menu = { registerToMainMenu = function() end } } }:addToMainMenu(items)
check("menu entry is called Gazette", items.gazette and items.gazette.text == "Gazette")
local plugin = Gazette:new{ ui = { menu = { registerToMainMenu = function() end } } }
check("'Open Gazette' is offered as a gesture action", actions.gazette_open and actions.gazette_open.event == "ShowGazette" and actions.gazette_open.general)
check("plugin answers the gesture's event", type(plugin.onShowGazette) == "function")

-- No edition on the Kindle yet: front page still opens and says so.
os.remove("data/gazette/edition.json")
items.gazette.callback()
local screen = shown[1]
check("screen opens on the Front Page", screen and screen.page == "front" and screen[1])
check("state saved with a game and a diary note", store.mote and store.mote.game and #store.mote.notes == 1)
local function all_text(node, out, depth)
    out = out or {}; depth = depth or 0
    if type(node) ~= "table" or depth > 40 then return out end
    if type(node.text) == "string" then table.insert(out, node.text) end
    for _, child in ipairs(node) do all_text(child, out, depth + 1) end
    return out
end
local function on_screen(str) return table.concat(all_text(screen), "\n"):find(str, 1, true) ~= nil end
check("empty paper says there's no edition", on_screen("No edition on this Kindle yet."))
local t = taps(screen)
check("front page has nest, puzzle and get-edition links",
    t["VISIT THE NEST"] and t["PUZZLE"] and t["GET TODAY'S EDITION"])
t["GET TODAY'S EDITION"]()
check("asks the repo for edition.json", requests[1] and requests[1]:find("/gazette/main/edition.json?t=", 1, true))
check("no paper online yet says so", on_screen("Today's edition isn't out yet."))
check("nothing saved when the download failed", io.open("data/gazette/edition.json") == nil)
serve = "{ broken"
taps(screen)["GET TODAY'S EDITION"]()
check("a broken download is reported", on_screen("looked broken"))
check("and isn't saved", io.open("data/gazette/edition.json") == nil)
screen:onHoldClose()

-- WiFi already on when the Gazette opens: today's paper downloads by itself.
local src = io.open("data/gazette/sample.json", "rb"); serve = src:read("*a"); src:close()
online = true
shown = {}
items.gazette.callback()
for _, w in ipairs(shown) do if w.page then screen = w end end
online = false
check("a 'Fetching' message was shown while downloading", #shown == 2)
check("downloaded paper saved on the Kindle", io.open("data/gazette/edition.json") ~= nil)
check("today's paper loaded", screen.edition and screen.edition.date == os.date("%Y-%m-%d"))
check("masthead and date on the front", on_screen("Mote's Gazette") and on_screen(os.date("%Y")))
t = taps(screen)
for _, sec in ipairs({ "BREAKING", "DISCOVERY", "THE OYSTER", "THE GAVEL", "THE PLANNER", "GOOD NEWS", "PUZZLE" }) do
    check("front page row for " .. sec, t[sec] ~= nil)
end
check("no 'get today's edition' link when it's today's", t["GET TODAY'S EDITION"] == nil)
check("source and date shown under headlines", on_screen("Sample edition, not real news \u{00B7} 6 Dec"))
check("caption under Starword", on_screen("Five letters, six tries."))
local bold_kickers = 0
local function find_bold(node, depth)
    if type(node) ~= "table" or (depth or 0) > 40 then return end
    if node.bold and node.text == "THE PLANNER" then bold_kickers = bold_kickers + 1 end
    for _, c in ipairs(node) do find_bold(c, (depth or 0) + 1) end
end
find_bold(screen)
check("section names are bold", bold_kickers == 1)

-- Read The Oyster (long): turn pages by tapping and by swiping.
t["THE OYSTER"]()
check("story opens", screen.page == "story" and screen.edition.stories[screen.story_index].section == "oyster")
check("long story has more than one page", (screen.story_pages or 1) > 1)
check("headline on page 1", on_screen("a longer think piece"))
taps(screen)["NEXT PAGE"]()
check("Next page turns", screen.story_page == 2)
screen:onSwipePage(nil, { direction = "east" })
check("swipe right goes back", screen.story_page == 1)
screen:onTapZone(nil, { pos = { x = 1100, y = 800 } })
check("tapping the right side turns forward", screen.story_page == 2)
screen:onTapZone(nil, { pos = { x = 100, y = 800 } })
check("tapping the left side turns back", screen.story_page == 1)
check("tapping the middle does nothing", screen:onTapZone(nil, { pos = { x = 618, y = 800 } }) == false and screen.story_page == 1)
screen:onSwipePage(nil, { direction = "west" })
check("swipe left goes forward", screen.story_page == 2)
for _ = 1, 20 do
    local tt = taps(screen)
    if not tt["NEXT PAGE"] then break end
    tt["NEXT PAGE"]()
end
check("last page offers the next story", taps(screen)["NEXT STORY"] ~= nil)
taps(screen)["NEXT STORY"]()
check("next story is The Gavel", screen.edition.stories[screen.story_index].section == "gavel" and screen.story_page == 1)
screen:onSwipePage(nil, { direction = "east" })
check("swiping back from a first page returns to the front", screen.page == "front")
check("side taps do nothing on the front page", screen:onTapZone(nil, { pos = { x = 1100, y = 800 } }) == false and screen.page == "front")

-- Every story opens without crashing, and every page fits the text in.
for i = 1, #screen.edition.stories do
    screen:openStory(i)
    for _ = 1, 20 do
        local tt = taps(screen)
        if not tt["NEXT PAGE"] then break end
        tt["NEXT PAGE"]()
    end
    check("story " .. i .. " pages through to the end", screen.story_page == screen.story_pages)
end
taps(screen)["FRONT PAGE"]()

check("La Parola sits beside Mote", t["SEE THE WORD"] ~= nil and t["LA PAROLA \u{00B7} ITALIAN"] ~= nil and on_screen("sfumatura"))
taps(screen)["SEE THE WORD"]()
check("La Parola page shows the word", screen.page == "parola" and on_screen("sfumatura") and on_screen("ITALIAN WORD OF THE DAY"))
taps(screen)["FRONT PAGE"]()
check("back to the front", screen.page == "front")

taps(screen)["VISIT THE NEST"]()
check("nest opens from the front page", screen.page == "nest")
t = taps(screen)
check("nest has Feed, Tuck in and the Front page link", t["FEED A STAR"] and t["TUCK IN"] and t["FRONT PAGE"])
t["FEED A STAR"]()
check("feeding with no stars shows a message", screen.message and screen.message:find("jar"))
t["TUCK IN"]()
check("tuck in works", store.mote.asleep)
t = taps(screen)
check("button now says Goodnight", t["GOODNIGHT"] ~= nil)
t["GOODNIGHT"]()
check("goodnight wakes him", not store.mote.asleep)

taps(screen)["FRONT PAGE"]()
taps(screen)["PUZZLE"]()
check("puzzle page opens", screen.page == "puzzle")
t = taps(screen)
local keys = 0
for _, k in ipairs({ "Q","A","Z","P","L","M" }) do if t[k] then keys = keys + 1 end end
check("keyboard keys are tappable", keys == 6 and t["ENTER"] and t["DEL"] and t["FRONT PAGE"])

-- A wrong guess must leave all five letters on the grid (not just on the keyboard).
local function grid_letters(node, inside_tap, out, depth)
    out = out or {}; depth = depth or 0
    if type(node) ~= "table" or depth > 40 then return out end
    local tap = inside_tap or type(node.callback) == "function"
    if not tap and type(node.text) == "string" and node.text:match("^%a$") then table.insert(out, node.text) end
    for _, child in ipairs(node) do grid_letters(child, tap, out, depth + 1) end
    return out
end
do
    local guess = store.mote.game.answer == "zebra" and "tiger" or "zebra"
    for i = 1, 5 do taps(screen)[guess:sub(i, i):upper()]() end
    taps(screen)["ENTER"]()
    check("wrong guess recorded", #store.mote.game.guesses == 1 and store.mote.game.guesses[1] == guess)
    check("all five letters of the guess stay on the grid",
        table.concat(grid_letters(screen)) == guess:upper())
end
local answer = store.mote.game.answer
for i = 1, #answer do taps(screen)[answer:sub(i, i):upper()]() end
check("typing on the keys fills the row", store.mote.game.typing == answer)
taps(screen)["DEL"]()
check("Del removes a letter", store.mote.game.typing == answer:sub(1, 4))
taps(screen)[answer:sub(5, 5):upper()]()
taps(screen)["ENTER"]()
check("solving earns a star", store.mote.game.won and store.mote.stars == 1)
check("win message shown", screen.message and screen.message:find("Solved"))

taps(screen)["FRONT PAGE"]()
check("front page shows the puzzle solved", on_screen("Solved. A star is in the jar."))
taps(screen)["VISIT THE NEST"]()
check("back to the nest", screen.page == "nest")
taps(screen)["FEED A STAR"]()
check("feeding uses the star", store.mote.stars == 0 and store.mote.fullness == 4)
check("he's delighted (fed + solved today)", require("nest").mood(store.mote, os.time(), os.date("%Y-%m-%d")) == "delighted")
check("feed button now shows Fed", taps(screen)["FED"] ~= nil)

screen:onHoldClose()
check("hold closes the screen", last_closed == screen)

-- Today's paper already here, WiFi on: quietly checks for a newer copy of it.
online = true
local before_req = #requests
local function saved() local f = io.open("data/gazette/edition.json", "rb"); local d = f:read("*a"); f:close(); return d end
local same = saved()
shown = {}
items.gazette.callback()
check("re-opening online checks for a newer copy", #requests == before_req + 1)
check("no 'Fetching' message for the quiet check", #shown == 1)
check("unchanged paper isn't rewritten", saved() == same)
serve = same .. "\n" -- a re-run of the writer: same day, different file
shown = {}
items.gazette.callback()
check("a newer copy of today's paper is saved", saved() == serve)
check("and still no 'Fetching' message", #shown == 1)
serve = nil -- offline/404 during the quiet check: keep what we have
items.gazette.callback()
check("a failed quiet check keeps the saved paper", saved() == same .. "\n" and not on_screen("isn't out yet"))
online = false

for f in pairs(fonts_failed) do check("font loads first time: " .. f, false) end
check("no built-in stand-in fonts were needed",
    not fonts_asked["DroidSansMono.ttf"] and not fonts_asked["NotoSerif-Italic.ttf"] and not fonts_asked["NotoSerif-Regular.ttf"])
local bundled = 0
for f in pairs(fonts_asked) do if f:find("fonts/") then bundled = bundled + 1 end end
check("all 5 bundled fonts are used", bundled == 5)
local fontnames = {}
for f in pairs(fonts_asked) do fontnames[#fontnames + 1] = f:match("[^/]+$") end
table.sort(fontnames)
print("fonts used: " .. table.concat(fontnames, ", "))
print(string.format("%d passed, %d failed", passed, failed))
os.exit(failed == 0 and 0 or 1)
