--[[
The Gazette for KOReader. For now, two pages:
  The Nest   - Mote, his moods, feeding, bedtime, Field Notes
  Puzzle     - Starword, a five-letter puzzle with an on-screen keyboard
Open from the top menu: Tools (wrench) -> Gazette. Hold anywhere to close.

Rules live in nest.lua and puzzle.lua; pixel art in creature.lua.
This file only draws.
]]

local Blitbuffer = require("ffi/blitbuffer")
local CenterContainer = require("ui/widget/container/centercontainer")
local DataStorage = require("datastorage")
local Dispatcher = require("dispatcher")
local Device = require("device")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local InputContainer = require("ui/widget/container/inputcontainer")
local LeftContainer = require("ui/widget/container/leftcontainer")
local LineWidget = require("ui/widget/linewidget")
local LuaSettings = require("luasettings")
local OverlapGroup = require("ui/widget/overlapgroup")
local TextBoxWidget = require("ui/widget/textboxwidget")
local TextWidget = require("ui/widget/textwidget")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local Widget = require("ui/widget/widget")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local _ = require("gettext")
local Screen = Device.screen

local JSON = require("json")
local NetworkMgr = require("ui/network/manager")
local http = require("socket.http")
local lfs = require("libs/libkoreader-lfs")
local socket = require("socket")
local socketutil = require("socketutil")
local InfoMessage = require("ui/widget/infomessage")

local Creature = require("creature")
local Edition = require("edition")
local Nest = require("nest")
local Puzzle = require("puzzle")
local WORDS = require("puzzlewords")

---------------------------------------------------------------- look & feel

-- Fonts. KOReader's font loader (at least v2026.07 on the Kindle) always looks
-- inside its own "fonts" folder, whatever address it's given. So we hand it a
-- path that steps back out of there into ours ("../plugins/..."), and try a
-- couple of other spellings for other KOReader versions. Whichever loads first
-- is remembered. If none do, we use a built-in font rather than crash.
local logger = require("logger")
local PLUGIN_DIR = (debug.getinfo(1, "S").source:match("^@(.*)/[^/]*$")) or "plugins/gazette.koplugin"
PLUGIN_DIR = PLUGIN_DIR:gsub("^%./", "")

local FONT = {
    title    = "InstrumentSerif-Regular.ttf", -- big names: Mote, Starword, masthead
    text     = "LibreCaslonText-Regular.ttf", -- everything else in serif
    italic   = "LibreCaslonText-Italic.ttf",  -- messages
    label    = "DMMono-Regular.ttf",          -- small capital labels
    labelmed = "DMMono-Medium.ttf",           -- button captions
}
local BUNDLED = {
    [FONT.title]    = "NotoSerif-Regular.ttf", -- value = built-in stand-in
    [FONT.text]     = "NotoSerif-Regular.ttf",
    [FONT.italic]   = "NotoSerif-Italic.ttf",
    [FONT.label]    = "DroidSansMono.ttf",
    [FONT.labelmed] = "DroidSansMono.ttf",
}

local resolved = {} -- font file -> the address that worked
local function candidates(file)
    local list = {}
    if PLUGIN_DIR:match("^/") then
        table.insert(list, PLUGIN_DIR .. "/fonts/" .. file)            -- newer KOReader, full address
    else
        table.insert(list, "../" .. PLUGIN_DIR .. "/fonts/" .. file)   -- v2026.07: from inside ./fonts
        table.insert(list, "./" .. PLUGIN_DIR .. "/fonts/" .. file)    -- newer KOReader, short address
    end
    return list
end

local function face(font, size)
    if not BUNDLED[font] then
        return Font:getFace(font, size) or Font:getFace("cfont", size)
    end
    if resolved[font] then
        local f = Font:getFace(resolved[font], size)
        if f then return f end
    end
    for _, addr in ipairs(candidates(font)) do
        local f = Font:getFace(addr, size)
        if f then
            resolved[font] = addr
            return f
        end
    end
    logger.warn("Gazette: couldn't load", font, "- using", BUNDLED[font], "instead")
    resolved[font] = BUNDLED[font]
    return Font:getFace(BUNDLED[font], size) or Font:getFace("cfont", size)
end

local INK   = Blitbuffer.COLOR_BLACK
-- E-ink shows greys much lighter than a monitor does, so these lean dark.
local DARK  = Blitbuffer.COLOR_GRAY_3     -- solved tiles, filled buttons
local MID   = Blitbuffer.COLOR_GRAY_3     -- secondary text
local SOFT  = Blitbuffer.COLOR_GRAY_5     -- labels
local FAINT = Blitbuffer.COLOR_GRAY_7     -- borders, ruled-out letters
local HAIR  = Blitbuffer.COLOR_GRAY_9     -- hairlines
local TINT  = Blitbuffer.COLOR_GRAY_B     -- "near" tiles
local PAPER = Blitbuffer.COLOR_WHITE

local function S(n) return Screen:scaleBySize(n) end

local function text(str, font, size, color, bold)
    if font == FONT.italic then
        -- Libre Caslon's italic curls "st" into one fancy letter; an invisible
        -- zero-width non-joiner between them keeps them as two normal letters.
        str = str:gsub("([sS])t", "%1\u{200C}t")
    end
    return TextWidget:new{ text = str, face = face(font, size), fgcolor = color or INK, bold = bold or nil }
end

-- Small uppercase typewriter label, like a newspaper kicker. (No extra
-- letter-spacing: in a monospace font every gap would be a full letter wide.)
local function label(str, size, color, font, bold)
    return text(str:upper(), font or FONT.label, (size or 10) + 1, color or SOFT, bold)
end

local function rule(w, thick, color)
    return LineWidget:new{ dimen = Geom:new{ w = w, h = thick or S(1) }, background = color or HAIR }
end

local function vspace(n) return VerticalSpan:new{ width = S(n) } end

local function centred(w, widget)
    return CenterContainer:new{ dimen = Geom:new{ w = w, h = widget:getSize().h }, widget }
end

-- Wraps any widget so tapping it runs a callback.
local Tap = InputContainer:extend{ callback = nil }
function Tap:init()
    local size = self[1]:getSize()
    self.dimen = Geom:new{ x = 0, y = 0, w = size.w, h = size.h }
    self.ges_events = {
        TapSelect = { GestureRange:new{ ges = "tap", range = function() return self.dimen end } },
    }
end
function Tap:onTapSelect()
    if self.callback then self.callback() end
    return true
end

-- A fixed-size box (border included) with something centred inside.
local function box(w, h, child, opts)
    opts = opts or {}
    local b = opts.border or 0
    return FrameContainer:new{
        bordersize = b, color = opts.border_color or INK, background = opts.bg or PAPER,
        padding = 0, margin = 0,
        CenterContainer:new{ dimen = Geom:new{ w = w - 2 * b, h = h - 2 * b }, child },
    }
end

---------------------------------------------------------------- pixel art

local PixelArt = Widget:extend{ rows = nil, px = 10 }
function PixelArt:init()
    self.dimen = Geom:new{ w = #self.rows[1] * self.px, h = #self.rows * self.px }
end
function PixelArt:paintTo(bb, x, y)
    self.dimen.x, self.dimen.y = x, y
    local colors = { ["#"] = INK, o = PAPER, g = FAINT }
    for r, line in ipairs(self.rows) do
        for c = 1, #line do
            local col = colors[line:sub(c, c)]
            if col then
                bb:paintRect(x + (c - 1) * self.px, y + (r - 1) * self.px, self.px, self.px, col)
            end
        end
    end
end

-- A little jar that fills with grey checks as stars pile up (full at 5).
local function jar_rows(stars)
    local rows = {
        "...##########...",
        "...#........#...",
        "..############..",
        "..#..........#..",
        ".#............#.",
        ".#............#.",
        ".#............#.",
        ".#............#.",
        "..#..........#..",
        "...##########...",
    }
    local inside = { 8, 7, 6, 5, 4 } -- fill from the bottom up
    for i = 1, math.min(stars or 0, 5) do
        local r = inside[i]
        local line = rows[r]
        local first = line:find("#")
        local last = #line - line:reverse():find("#") + 1
        local out = {}
        for c = 1, #line do
            local ch = line:sub(c, c)
            if c > first and c < last and ch == "." and (r + c) % 2 == 0 then ch = "g" end
            out[c] = ch
        end
        rows[r] = table.concat(out)
    end
    return rows
end

---------------------------------------------------------------- saving

local function open_settings()
    return LuaSettings:open(DataStorage:getSettingsDir() .. "/gazette.lua")
end
local function load_state()
    local state = open_settings():readSetting("mote")
    return state or Nest.new_state(os.time(), os.date("%Y-%m-%d"))
end
local function save_state(state)
    local s = open_settings()
    s:saveSetting("mote", state)
    s:flush()
end

---------------------------------------------------------------- the edition on the Kindle

-- Where each morning's paper is downloaded from (set once the public repo exists).
local EDITION_URL = "https://raw.githubusercontent.com/yoyoyipp/gazette/main/edition.json"
local MASTHEAD = "Mote's Gazette"
local TAGLINE = "A slow morning paper"

local function edition_dir() return DataStorage:getDataDir() .. "/gazette" end
local function edition_path() return edition_dir() .. "/edition.json" end

local function read_file(path)
    local fh = io.open(path, "rb")
    if not fh then return nil end
    local data = fh:read("*a")
    fh:close()
    return data
end

local function decode_edition(data)
    if not data or data == "" then return nil, "no edition saved yet" end
    local ok, raw = pcall(JSON.decode, data)
    if not ok then return nil, "the edition file couldn't be read" end
    return Edition.normalize(raw)
end

local function load_edition()
    return decode_edition(read_file(edition_path()))
end

-- Download today's paper. The saved copy is only replaced if the new one is valid.
local function download_edition()
    if not EDITION_URL then return nil, "Daily editions aren't switched on yet." end
    local body = {}
    socketutil:set_timeout(socketutil.LARGE_BLOCK_TIMEOUT, socketutil.LARGE_TOTAL_TIMEOUT)
    local ok, code, _, status = pcall(function()
        return socket.skip(1, http.request{
            url = EDITION_URL .. "?t=" .. os.time(), -- skip stale caches
            sink = socketutil.table_sink(body),
        })
    end)
    socketutil:reset_timeout()
    if not ok then return nil, "Couldn't reach the internet." end
    if code == 404 then return nil, "Today's edition isn't out yet." end
    if code ~= 200 then return nil, "Download failed (" .. tostring(status or code) .. ")." end
    local data = table.concat(body)
    local ed, err = decode_edition(data)
    if not ed then return nil, "Today's edition looked broken (" .. tostring(err) .. ")." end
    -- Third value says whether this differs from the copy already saved.
    if data == read_file(edition_path()) then return ed, nil, false end
    lfs.mkdir(edition_dir())
    local fh = io.open(edition_path(), "wb")
    if fh then fh:write(data); fh:close() end
    return ed, nil, true
end

---------------------------------------------------------------- the screen

local GazetteScreen = InputContainer:extend{
    covers_fullscreen = true,
    page = "front",
}

function GazetteScreen:init()
    self.dimen = Geom:new{ x = 0, y = 0, w = Screen:getWidth(), h = Screen:getHeight() }
    self.ges_events = {
        HoldClose = { GestureRange:new{ ges = "hold", range = function() return self.dimen end } },
        SwipePage = { GestureRange:new{ ges = "swipe", range = function() return self.dimen end } },
        -- Taps that no link or button took: on a story, left third = back, right third = forward.
        TapZone = { GestureRange:new{ ges = "tap", range = function() return self.dimen end } },
    }
    self.state = load_state()
    self.message = nil
    self.edition = load_edition()
    self:catchUp()
    self:build()
    -- WiFi already on: fetch today's paper if it isn't here, or quietly check
    -- for a newer copy of it if it is (the writer can be re-run on the same day).
    if EDITION_URL and NetworkMgr:isOnline() then
        if not self:hasToday() then
            UIManager:nextTick(function() self:fetchToday() end)
        else
            UIManager:nextTick(function() self:checkForNewer() end)
        end
    end
end

-- No message, no fuss: only redraws if a different copy of today's paper is online.
function GazetteScreen:checkForNewer()
    local ed, _, changed = download_edition()
    if ed and changed and ed.date == self.today then
        self.edition, self.notice = ed, nil
        self:redraw("full")
    end
end

-- Bring everything up to the present moment before drawing.
function GazetteScreen:catchUp()
    self.today = os.date("%Y-%m-%d")
    self.now = os.time()
    Nest.tick(self.state, self.now)
    Puzzle.ensure_game(self.state, WORDS, self.today)
    Nest.ensure_daily_note(self.state, self.today)
    save_state(self.state)
end

function GazetteScreen:hasToday()
    -- Edition No. 0 is the hand-written sample: never counts as today's real paper.
    return self.edition ~= nil and self.edition.date == self.today and self.edition.number > 0
end

function GazetteScreen:fetchToday()
    local note = InfoMessage:new{ text = _("Fetching today's edition…") }
    UIManager:show(note)
    UIManager:forceRePaint()
    local ed, err = download_edition()
    UIManager:close(note)
    if ed then
        self.edition, self.notice = ed, nil
        if ed.date ~= self.today then self.notice = "The newest edition online is from " .. Edition.short_date(ed.date) .. "." end
    else
        self.notice = err
    end
    self:redraw("full")
end

function GazetteScreen:getToday()
    if not EDITION_URL then
        self.notice = "Daily editions aren't switched on yet."
        return self:redraw()
    end
    NetworkMgr:runWhenOnline(function() self:fetchToday() end)
end

function GazetteScreen:build()
    local W, H = self.dimen.w, self.dimen.h
    self.pad_v = S(28)
    self.margin = math.floor(W * 0.07)
    self.cw = W - 2 * self.margin
    self.body_h = H - 2 * self.pad_v -- room between top and bottom margins

    -- Some pages shrink themselves (fewer notes, shorter rows) if they don't fit.
    local top, footer, gap
    -- Front page order of sacrifice: row padding (1), masthead size (2),
    -- headlines to one line (3), and only then source/date captions (4).
    for squeeze = 0, 4 do
        self.squeeze = squeeze
        self.max_notes = math.max(1, 3 - squeeze)
        if self.page == "front" then top = self:frontPage()
        elseif self.page == "story" then top = self:storyPage()
        elseif self.page == "parola" then top = self:parolaPage()
        elseif self.page == "puzzle" then top = self:puzzlePage()
        else top = self:nestPage() end
        footer = self:pageFooter()
        gap = self.body_h - top:getSize().h - footer:getSize().h
        logger.info("gazette layout", self.page, "squeeze", squeeze, "content", top:getSize().h,
            "footer", footer:getSize().h, "room", self.body_h, "gap", gap)
        if gap >= 0 or self.page == "puzzle" or self.page == "story" then break end
    end

    self[1] = FrameContainer:new{
        width = W, height = H, background = PAPER, bordersize = 0,
        padding = 0, padding_left = self.margin, padding_right = self.margin,
        padding_top = self.pad_v, padding_bottom = self.pad_v,
        VerticalGroup:new{ align = "left",
            top,
            VerticalSpan:new{ width = math.max(0, gap) },
            footer,
        },
    }
end

-- An underlined tappable word or phrase (DM Mono has no arrows, so links are words).
function GazetteScreen:link(str, cb, size)
    local t = label(str, size or 10, MID)
    return Tap:new{ callback = cb, VerticalGroup:new{ align = "left", t, rule(t:getSize().w, S(1), MID) } }
end

-- LEFT ............ CENTRE ............ RIGHT, then a rule.
-- left defaults to a "Front page" link, right to the weekday.
function GazetteScreen:header(center, right, left)
    left = left or self:link("Front page", function() self:goTo("front") end)
    if type(left) == "string" then left = label(left, 10, SOFT) end
    local h = math.max(left:getSize().h, label("X", 10):getSize().h)
    local right_w = label(right or os.date("%A"), 10, SOFT)
    right_w.overlap_align = "right"
    local row = OverlapGroup:new{
        dimen = Geom:new{ w = self.cw, h = h },
        CenterContainer:new{ dimen = Geom:new{ w = self.cw, h = h }, label(center, 10, SOFT) },
        right_w,
        left,
    }
    return VerticalGroup:new{ align = "left", row, vspace(8), rule(self.cw, S(2), MID) }
end

-- Footer: a rule, then something on the left and something on the right.
-- Each side is a hint string or an already-built widget (e.g. a link).
function GazetteScreen:footer(left, right)
    if type(left) == "string" then left = label(left, 9, FAINT) end
    if type(right) == "string" then right = label(right, 9, FAINT) end
    right = right or label("Hold anywhere to close", 9, FAINT)
    right.overlap_align = "right"
    local h = math.max(left and left:getSize().h or 0, right:getSize().h)
    local row = OverlapGroup:new{ dimen = Geom:new{ w = self.cw, h = h }, right }
    if left then table.insert(row, left) end
    return VerticalGroup:new{ align = "left", rule(self.cw, S(1), HAIR), vspace(8), row }
end

function GazetteScreen:pageFooter()
    if self.page == "front" then return self:footer("Tap a story to read") end
    if self.page == "story" then return self:storyFooter() end
    if self.page == "parola" then return self:footer("Hold anywhere to close", " ") end
    if self.page == "puzzle" then return self:footer("Tap the keys \u{00B7} Enter to guess") end
    return self:footer(self.state.asleep and "Tap Goodnight to wake" or "Tap to feed or tuck in")
end

-- A text box cut off after `lines` lines with an ellipsis (front-page headlines, notes).
local function capped_box(str, fc, width, lines, color)
    local box = TextBoxWidget:new{ text = str, face = fc, width = width, fgcolor = color }
    if box:getAllLineCount() <= lines then return box end
    local lh = box:getLineHeight()
    if box.free then box:free() end
    return TextBoxWidget:new{ text = str, face = fc, width = width, fgcolor = color,
        height = lh * lines, height_adjust = true, height_overflow_show_ellipsis = true }
end

---------------------------------------------------------------- Front page

function GazetteScreen:frontPage()
    local cw, ed, state = self.cw, self.edition, self.state
    local mood = Nest.mood(state, self.now, self.today)
    local name = state.name or Nest.DEFAULT_NAME
    local squeeze = self.squeeze

    local number = ed and string.format("No. %03d", ed.number) or "No. ---"
    local page = VerticalGroup:new{ align = "left",
        self:header(Edition.long_date(self.today), "Morning", label(number, 10, SOFT)),
        vspace(squeeze >= 2 and 8 or 14),
        centred(cw, text(MASTHEAD, FONT.title, squeeze >= 2 and 46 or 54, INK)),
        centred(cw, text(TAGLINE, FONT.italic, 14, MID)),
        vspace(10),
        rule(cw, S(2), MID), vspace(3), rule(cw, S(1), MID),
        vspace(12),
    }

    -- Top strip: Mote's corner on the left, La Parola on the right.
    local px = math.max(2, math.floor(S(4)))
    local mini = PixelArt:new{ rows = Creature.sprite(mood), px = px }
    local gap = S(18)
    local parola = ed and ed.parola
    local rest = cw - mini:getSize().w - gap
    local notes_w = parola and math.floor(rest * 0.56) or rest
    local note = state.notes and state.notes[1]
    local notes = VerticalGroup:new{ align = "left",
        label("Field notes \u{00B7} day " .. Nest.age_days(state, self.today), 9, SOFT), vspace(4),
        capped_box(note and note.text or (name .. " is settling in."),
            face(FONT.text, 13), notes_w, 3, INK),
        vspace(6),
        label(Nest.mood_label(mood) .. " \u{00B7} " .. Nest.hunger_label(state)
            .. " \u{00B7} " .. state.stars .. (state.stars == 1 and " star" or " stars"), 8, SOFT),
        vspace(10),
        self:link("Visit the nest", function() self:goTo("nest") end, 9),
    }
    local strip = HorizontalGroup:new{ align = "top",
        Tap:new{ callback = function() self:goTo("nest") end, mini },
        HorizontalSpan:new{ width = gap },
        notes,
    }
    if parola then
        local parola_w = rest - notes_w - 2 * gap - S(1)
        local word = parola.word
        local col = VerticalGroup:new{ align = "left",
            label("La Parola \u{00B7} Italian", 9, SOFT), vspace(2),
            TextWidget:new{ text = word, face = face(FONT.title, squeeze >= 2 and 26 or 30), fgcolor = INK,
                max_width = parola_w },
            vspace(2),
            capped_box(parola.meaning, face(FONT.text, 11), parola_w, 3, MID),
            vspace(10),
            self:link("See the word", function() self:goTo("parola") end, 9),
        }
        local h = math.max(mini:getSize().h, notes:getSize().h, col:getSize().h)
        table.insert(strip, HorizontalSpan:new{ width = gap })
        table.insert(strip, rule(S(1), h, HAIR))
        table.insert(strip, HorizontalSpan:new{ width = gap })
        table.insert(strip, Tap:new{ callback = function() self:goTo("parola") end, col })
    end
    table.insert(page, strip)
    table.insert(page, vspace(squeeze >= 2 and 14 or 22))

    -- Today's edition.
    local mins = ed and ed.total_minutes or 0
    local head = OverlapGroup:new{ dimen = Geom:new{ w = cw, h = label("X", 9):getSize().h },
        label(self:hasToday() and "Today's edition" or "Latest edition", 9, SOFT) }
    if ed and mins > 0 then
        local r = label("About " .. mins .. (mins == 1 and " minute" or " minutes"), 9, SOFT)
        r.overlap_align = "right"
        table.insert(head, r)
    end
    table.insert(page, head)
    table.insert(page, vspace(6))

    -- Not today's paper? Say so, and offer to fetch it.
    if not self:hasToday() then
        local why = self.notice
            or (ed and ("This is the edition from " .. Edition.short_date(ed.date) .. "."))
            or "No edition on this Kindle yet."
        table.insert(page, rule(cw, S(1), HAIR))
        table.insert(page, vspace(8))
        local get = self:link("Get today's edition", function() self:getToday() end, 9)
        local why_w = text(why, FONT.italic, 13, MID)
        if why_w:getSize().w + get:getSize().w + S(16) <= cw then
            -- one line: notice on the left, link on the right
            get.overlap_align = "right"
            table.insert(page, OverlapGroup:new{
                dimen = Geom:new{ w = cw, h = math.max(why_w:getSize().h, get:getSize().h) }, why_w, get })
        else
            table.insert(page, TextBoxWidget:new{ text = why:gsub("([sS])t", "%1\u{200C}t"),
                face = face(FONT.italic, 13), width = cw, fgcolor = MID })
            table.insert(page, vspace(6))
            table.insert(page, get)
        end
        table.insert(page, vspace(8))
    end

    local left_w = math.floor(cw * 0.25)
    local right_w = cw - left_w
    local function row(kick, sub, title, small, cb)
        local right = VerticalGroup:new{ align = "left",
            capped_box(title, face(FONT.text, 15), right_w, squeeze >= 3 and 1 or 2, INK),
        }
        if small and squeeze < 4 then -- source/date lines are the last thing to go
            table.insert(right, vspace(2))
            table.insert(right, TextWidget:new{ text = small, face = face(FONT.text, 11), fgcolor = SOFT,
                max_width = right_w })
        end
        local left = VerticalGroup:new{ align = "left", label(kick, 8, INK, nil, true) }
        if sub then table.insert(left, label(sub, 7, FAINT)) end
        return VerticalGroup:new{ align = "left",
            rule(cw, S(1), HAIR), vspace(squeeze >= 1 and 8 or 12),
            Tap:new{ callback = cb, HorizontalGroup:new{ align = "top",
                LeftContainer:new{ dimen = Geom:new{ w = left_w, h = left:getSize().h }, left },
                right } },
            vspace(squeeze >= 1 and 8 or 12),
        }
    end

    for i, s in ipairs(ed and ed.stories or {}) do
        local src = s.source and (s.source .. (s.published and (" \u{00B7} " .. Edition.short_date(s.published)) or "")) or nil
        table.insert(page, row(Edition.section_name(s.section), s.minutes .. " min", s.headline, src,
            function() self:openStory(i) end))
    end
    local game = state.game
    local status = game.won and "Solved. A star is in the jar."
        or game.done and ("The word was " .. game.answer:upper() .. ".")
        or (#game.guesses > 0 and (#game.guesses .. " of 6 tries used.") or "Five letters, six tries. Solve it for a star.")
    table.insert(page, row("Puzzle", os.date("%A"), Puzzle.TITLE, status, function() self:goTo("puzzle") end))
    return page
end

---------------------------------------------------------------- Story pages

function GazetteScreen:openStory(i)
    self.story_index, self.story_page = i, 1
    self:goTo("story")
end

-- Measure a story into blocks and split them into pages for this screen.
function GazetteScreen:layoutStory(story)
    local cw = self.cw
    local blocks = {}
    local function para_widget(str)
        return TextBoxWidget:new{ text = str, face = face(FONT.text, 13), width = cw, fgcolor = INK }
    end
    local function head_widget(str)
        return TextWidget:new{ text = str, face = face(FONT.text, 16), fgcolor = MID, max_width = cw }
    end

    -- Title block: only on the first page.
    local by = {}
    if story.byline then table.insert(by, "By " .. story.byline) end
    if story.source then table.insert(by, story.source) end
    if story.published then table.insert(by, Edition.short_date(story.published)) end
    table.insert(by, story.minutes .. " min")
    local title = VerticalGroup:new{ align = "left",
        TextBoxWidget:new{ text = story.headline, face = face(FONT.title, 30), width = cw, fgcolor = INK },
        vspace(8),
    }
    if story.dek then
        table.insert(title, TextBoxWidget:new{ text = story.dek:gsub("([sS])t", "%1\u{200C}t"),
            face = face(FONT.italic, 14), width = cw, fgcolor = MID })
        table.insert(title, vspace(8))
    end
    table.insert(title, label(table.concat(by, " \u{00B7} "), 8, SOFT))
    table.insert(title, vspace(10))
    table.insert(title, rule(cw, S(1), HAIR))
    table.insert(title, vspace(12))

    local header_h = self:header("X", "1 of 1"):getSize().h + S(16)
    local footer_h = self:footer("X", "X"):getSize().h + S(8)
    local page_space = self.body_h - header_h - footer_h
    local first_space = page_space - title:getSize().h

    for _, p in ipairs(story.body) do
        local heading = p:match("^##%s*(.+)$")
        if heading then
            table.insert(blocks, { h = head_widget(heading):getSize().h, heading = true, text = heading })
        else
            local w = para_widget(p)
            if w:getSize().h > page_space then
                for _, piece in ipairs(Edition.split_sentences(p)) do
                    table.insert(blocks, { h = para_widget(piece):getSize().h, text = piece })
                end
            else
                table.insert(blocks, { h = w:getSize().h, text = p })
            end
        end
    end
    local gap = S(10)
    return {
        title = title, blocks = blocks, gap = gap,
        pages = Edition.paginate(blocks, first_space, page_space, gap),
        para_widget = para_widget, head_widget = head_widget,
    }
end

function GazetteScreen:storyPage()
    local story = self.edition.stories[self.story_index]
    local layout = self:layoutStory(story)
    self.story_pages = #layout.pages
    self.story_page = math.max(1, math.min(self.story_page or 1, #layout.pages))
    local pg = layout.pages[self.story_page]

    local page = VerticalGroup:new{ align = "left",
        self:header(Edition.section_name(story.section), self.story_page .. " of " .. #layout.pages),
        vspace(16),
    }
    if self.story_page == 1 then table.insert(page, layout.title) end
    for i = pg.first, pg.last do
        local b = layout.blocks[i]
        if i > pg.first then table.insert(page, VerticalSpan:new{ width = layout.gap }) end
        table.insert(page, b.heading and layout.head_widget(b.text) or layout.para_widget(b.text))
    end
    return page
end

function GazetteScreen:storyFooter()
    local stories = self.edition and self.edition.stories or {}
    local left = self.story_page > 1
        and self:link("Previous page", function() self:turnPage(-1) end, 9)
        or self:link("Front page", function() self:goTo("front") end, 9)
    local right
    if self.story_page < (self.story_pages or 1) then
        right = self:link("Next page", function() self:turnPage(1) end, 9)
    elseif self.story_index < #stories then
        right = self:link("Next story", function() self:openStory(self.story_index + 1) end, 9)
    else
        right = self:link("Front page", function() self:goTo("front") end, 9)
    end
    return self:footer(left, right)
end

function GazetteScreen:turnPage(dir)
    local stories = self.edition and self.edition.stories or {}
    local target = (self.story_page or 1) + dir
    if target < 1 then
        return self:goTo("front")
    elseif target > (self.story_pages or 1) then
        if self.story_index < #stories then return self:openStory(self.story_index + 1) end
        return self:goTo("front")
    end
    self.story_page = target
    self:redraw("ui")
end

function GazetteScreen:onTapZone(_, ges)
    if self.page ~= "story" or not (ges and ges.pos) then return false end
    local w = self.dimen.w
    if ges.pos.x < w * 0.3 then self:turnPage(-1) return true end
    if ges.pos.x > w * 0.7 then self:turnPage(1) return true end
    return false
end

function GazetteScreen:onSwipePage(_, ges)
    if self.page ~= "story" or not ges then return false end
    if ges.direction == "west" then self:turnPage(1) return true end
    if ges.direction == "east" then self:turnPage(-1) return true end
    return false
end

---------------------------------------------------------------- La Parola

function GazetteScreen:parolaPage()
    local cw, p = self.cw, self.edition and self.edition.parola
    local page = VerticalGroup:new{ align = "left", self:header("La Parola"), vspace(40) }
    if not p then
        table.insert(page, centred(cw, text("No word today.", FONT.italic, 16, MID)))
        return page
    end
    table.insert(page, centred(cw, label("Italian word of the day", 9, SOFT)))
    table.insert(page, vspace(6))
    table.insert(page, centred(cw, text(p.word, FONT.title, 64, INK)))
    if p.pronunciation then table.insert(page, centred(cw, label(p.pronunciation, 10, MID))) end
    if p.part then
        table.insert(page, vspace(4))
        table.insert(page, centred(cw, text(p.part, FONT.italic, 14, SOFT)))
    end
    table.insert(page, vspace(20))
    table.insert(page, centred(cw, rule(math.floor(cw * 0.3), S(1), MID)))
    table.insert(page, vspace(20))
    local function para(str, font, size, color)
        if font == FONT.italic then str = str:gsub("([sS])t", "%1\u{200C}t") end
        return TextBoxWidget:new{ text = str, face = face(font, size), width = cw, fgcolor = color,
            alignment = "center" }
    end
    table.insert(page, para(p.meaning, FONT.text, 18, INK))
    if p.example_it then
        table.insert(page, vspace(28))
        table.insert(page, centred(cw, label("Example", 8, SOFT)))
        table.insert(page, vspace(6))
        table.insert(page, para("\u{201C}" .. p.example_it .. "\u{201D}", FONT.italic, 17, INK))
        if p.example_en then
            table.insert(page, vspace(6))
            table.insert(page, para(p.example_en, FONT.text, 14, MID))
        end
    end
    if p.note then
        table.insert(page, vspace(28))
        table.insert(page, para(p.note, FONT.text, 12, SOFT))
    end
    return page
end

---------------------------------------------------------------- The Nest

function GazetteScreen:nestPage()
    local state, cw = self.state, self.cw
    local mood = Nest.mood(state, self.now, self.today)
    local name = state.name or Nest.DEFAULT_NAME

    local px = math.max(2, math.floor(Screen:getHeight() * 0.16 / Creature.HEIGHT))
    local portrait = PixelArt:new{ rows = Creature.sprite(mood), px = px }

    -- Three readouts with hairlines between them.
    local col_w = math.floor((cw - 2 * S(1)) / 3)
    local stat_h = S(62)
    local function stat(title, value)
        return box(col_w, stat_h, VerticalGroup:new{ align = "center",
            label(title, 8, SOFT), vspace(2), text(value, FONT.text, 19, INK) })
    end
    local function divider() return LineWidget:new{ dimen = Geom:new{ w = S(1), h = stat_h }, background = HAIR } end
    local stats = HorizontalGroup:new{
        stat("Hunger", Nest.hunger_label(state)), divider(),
        stat("Mood", Nest.mood_label(mood)), divider(),
        stat("Energy", Nest.energy_label(state)),
    }

    -- Outlined buttons; filled in once they've "happened".
    local recently_fed = state.last_fed and (self.now - state.last_fed) < Nest.PLEASED_HOURS * 3600
    local function button(caption, filled, cb)
        return Tap:new{ callback = cb,
            box(math.floor(cw * 0.3), S(38), label(caption, 9, filled and PAPER or INK, FONT.labelmed),
                { border = S(1), border_color = filled and DARK or INK, bg = filled and DARK or PAPER }),
        }
    end
    local buttons = HorizontalGroup:new{
        button(recently_fed and "Fed" or "Feed a star", recently_fed, function() self:nestAction(Nest.feed) end),
        HorizontalSpan:new{ width = S(14) },
        state.asleep
            and button("Goodnight", true, function() self:nestAction(Nest.wake) end)
            or  button("Tuck in", false, function() self:nestAction(Nest.sleep) end),
    }

    -- Star jar.
    local jar = PixelArt:new{ rows = jar_rows(state.stars), px = math.max(2, math.floor(px * 0.6)) }
    local jar_block = HorizontalGroup:new{ align = "center",
        jar, HorizontalSpan:new{ width = S(18) },
        VerticalGroup:new{ align = "left",
            label("Stars in the jar", 8, SOFT),
            text(tostring(state.stars), FONT.text, 24, INK),
            label("Solve " .. Puzzle.TITLE .. " for a star", 8, SOFT),
        },
    }

    -- Field Notes, newest first.
    local notes = VerticalGroup:new{ align = "left" }
    local when_w = math.floor(cw * 0.17)
    for i, note in ipairs(state.notes or {}) do
        if i > self.max_notes then break end
        table.insert(notes, rule(cw, S(1), HAIR))
        table.insert(notes, vspace(8))
        table.insert(notes, HorizontalGroup:new{ align = "top",
            LeftContainer:new{ dimen = Geom:new{ w = when_w, h = S(18) }, label(Nest.note_label(note, self.today), 8, SOFT) },
            TextBoxWidget:new{ text = note.text, face = face(FONT.text, 12), width = cw - when_w, fgcolor = INK },
        })
        table.insert(notes, vspace(8))
    end

    local page = VerticalGroup:new{ align = "left",
        self:header("The Nest"),
        vspace(20),
        centred(cw, portrait),
        vspace(10),
        centred(cw, rule(math.floor(cw * 0.45), S(1), MID)),
        vspace(6),
        centred(cw, text(name, FONT.title, 44, INK)),
        centred(cw, label("Species unknown \u{00B7} Day " .. Nest.age_days(state, self.today) .. " together", 8, SOFT)),
        vspace(14),
        rule(cw, S(1), HAIR),
        stats,
        rule(cw, S(1), HAIR),
        vspace(14),
        centred(cw, buttons),
    }
    if self.message then
        table.insert(page, vspace(8))
        table.insert(page, centred(cw, text(self.message, FONT.italic, 15, MID)))
    end
    table.insert(page, vspace(14))
    table.insert(page, centred(cw, jar_block))
    if self.max_notes > 0 then
        table.insert(page, vspace(16))
        table.insert(page, label("Field Notes", 8, SOFT))
        table.insert(page, vspace(6))
        table.insert(page, notes)
    end
    return page
end

function GazetteScreen:nestAction(fn)
    self.now = os.time()
    Nest.tick(self.state, self.now)
    local _ok, msg = fn(self.state, self.now, self.today, os.date("%H:%M"))
    self.message = msg
    save_state(self.state)
    self:redraw()
end

---------------------------------------------------------------- Puzzle

local TILE_STYLE = {
    hit   = { bg = DARK,  fg = PAPER, border = DARK },
    near  = { bg = TINT,  fg = INK,   border = TINT },
    miss  = { bg = PAPER, fg = FAINT, border = HAIR },
    typed = { bg = PAPER, fg = INK,   border = INK },
    empty = { bg = PAPER, fg = INK,   border = HAIR },
}

function GazetteScreen:puzzlePage()
    local state, cw = self.state, self.cw
    local game = state.game
    local px_per_pt = S(100) / 100 -- font sizes get scaled by screen density; undo that for tile text

    -- The grid.
    local cell = math.floor(cw * 0.1)
    local gap = S(5)
    local grid = VerticalGroup:new{ align = "center" }
    for r = 1, Puzzle.MAX_GUESSES do
        local word, marks, typing = game.guesses[r], nil, false
        if word then
            marks = Puzzle.score(word, game.answer)
        elseif r == #game.guesses + 1 and not game.done then
            word, typing = game.typing, true
        end
        local row = HorizontalGroup:new{}
        for c = 1, Puzzle.WORD_LENGTH do
            local ch = word and word:sub(c, c) or ""
            local style = TILE_STYLE.empty
            if marks then style = TILE_STYLE[marks[c]]
            elseif typing and c <= #word + 1 then style = TILE_STYLE.typed end
            table.insert(row, box(cell, cell,
                text(ch:upper(), FONT.text, math.floor(cell / px_per_pt * 0.42), style.fg),
                { border = S(1), border_color = style.border, bg = style.bg }))
            if c < Puzzle.WORD_LENGTH then table.insert(row, HorizontalSpan:new{ width = gap }) end
        end
        table.insert(grid, row)
        table.insert(grid, VerticalSpan:new{ width = gap })
    end

    -- The keyboard: keys fade as letters are ruled out.
    local known = Puzzle.letter_states(game)
    local key_gap = S(4)
    local key_w = math.floor((cw - 9 * key_gap) / 10)
    local key_h = math.floor(key_w * 1.15)
    local function key(caption, w, cb, mark)
        local st = mark and TILE_STYLE[mark] or { bg = PAPER, fg = INK, border = FAINT }
        local cap = #caption > 1 and label(caption, 7, st.fg, FONT.labelmed)
            or text(caption:upper(), FONT.text, math.floor(key_h / px_per_pt * 0.34), st.fg)
        return Tap:new{ callback = cb, box(w, key_h, cap, { border = S(1), border_color = st.border, bg = st.bg }) }
    end
    local function key_row(letters, with_ends)
        local row = HorizontalGroup:new{}
        if with_ends then
            table.insert(row, key("Enter", math.floor(key_w * 1.5), function() self:puzzleAction(Puzzle.submit) end))
            table.insert(row, HorizontalSpan:new{ width = key_gap })
        end
        for i = 1, #letters do
            local ch = letters:sub(i, i)
            table.insert(row, key(ch, key_w, function() self:puzzleAction(Puzzle.type_letter, ch) end, known[ch]))
            if i < #letters then table.insert(row, HorizontalSpan:new{ width = key_gap }) end
        end
        if with_ends then
            table.insert(row, HorizontalSpan:new{ width = key_gap })
            table.insert(row, key("Del", math.floor(key_w * 1.5), function() self:puzzleAction(Puzzle.delete_letter) end))
        end
        return centred(cw, row)
    end
    local keyboard = VerticalGroup:new{ align = "center",
        key_row("qwertyuiop"), vspace(5), key_row("asdfghjkl"), vspace(5), key_row("zxcvbnm", true),
    }

    local note = self.message
    if not note and game.done then
        note = game.won and "Solved. A star is in the jar." or ("The word was " .. game.answer:upper() .. ".")
    end

    return VerticalGroup:new{ align = "left",
        self:header("Puzzle"),
        vspace(20),
        centred(cw, label(string.format("No. %03d \u{00B7} five letters, six tries", Nest.age_days(state, self.today)), 8, SOFT)),
        vspace(2),
        centred(cw, text(Puzzle.TITLE, FONT.title, 40, INK)),
        vspace(14),
        centred(cw, grid),
        vspace(4),
        centred(cw, text(note or " ", FONT.italic, 15, MID)),
        vspace(12),
        keyboard,
    }
end

function GazetteScreen:puzzleAction(fn, arg)
    local _ok, msg = fn(self.state, arg)
    self.message = msg
    save_state(self.state)
    self:redraw("ui")
end

---------------------------------------------------------------- plumbing

function GazetteScreen:goTo(page)
    self.page = page
    self.message = nil
    self:catchUp()
    self:redraw("full")
end

function GazetteScreen:redraw(refresh)
    self:build()
    UIManager:setDirty(self, refresh or "ui")
end

function GazetteScreen:onHoldClose()
    UIManager:close(self, "full")
    return true
end

function GazetteScreen:onClose()
    UIManager:close(self, "full")
    return true
end

---------------------------------------------------------------- plugin hook

local Gazette = WidgetContainer:extend{
    name = "gazette",
    is_doc_only = false,
}

function Gazette:init()
    self:onDispatcherRegisterActions()
    self.ui.menu:registerToMainMenu(self)
end

-- Makes "Gazette" an action you can put on a gesture (e.g. a corner tap) in
-- KOReader's Settings -> Taps and gestures -> Gesture manager.
function Gazette:onDispatcherRegisterActions()
    Dispatcher:registerAction("gazette_open", { category = "none", event = "ShowGazette",
        title = _("Open Gazette"), general = true })
end

function Gazette:onShowGazette()
    UIManager:show(GazetteScreen:new{})
    return true
end

function Gazette:addToMainMenu(menu_items)
    menu_items.gazette = {
        text = _("Gazette"),
        sorting_hint = "tools",
        callback = function() self:onShowGazette() end,
    }
end

return Gazette
