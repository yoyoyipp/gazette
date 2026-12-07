--[[
Reading a day's edition: checking the file, ordering sections, reading times,
and splitting a story into Kindle-sized pages. No screen code here (see tests/).

The edition file (edition.json) looks like this - full spec in paper/edition-format.md:
{
  "number": 7,
  "date": "2026-12-07",
  "stories": [
    { "section": "planner", "headline": "...", "dek": "...", "source": "The Guardian",
      "published": "2026-12-06", "body": ["Paragraph.", "## A subheading", "Paragraph."] }
  ],
  "parola": { "word": "...", "pronunciation": "...", "part": "...", "meaning": "...",
              "example_it": "...", "example_en": "...", "note": "..." }
}
]]

local M = {}

M.SECTIONS = {
    { key = "breaking",  name = "Breaking" },
    { key = "discovery", name = "Discovery" },
    { key = "oyster",    name = "The Oyster" },
    { key = "gavel",     name = "The Gavel" },
    { key = "planner",   name = "The Planner" },
    { key = "goodnews",  name = "Good News" },
}
M.WORDS_PER_MINUTE = 200

local ORDER, NAMES = {}, {}
for i, s in ipairs(M.SECTIONS) do ORDER[s.key] = i; NAMES[s.key] = s.name end

function M.section_name(key) return NAMES[key] or key end

local function is_text(v) return type(v) == "string" and v:match("%S") ~= nil end

local function word_count(str)
    local n = 0
    for _ in str:gmatch("%S+") do n = n + 1 end
    return n
end

function M.minutes(story)
    local words = word_count(story.headline or "") + word_count(story.dek or "")
    for _, p in ipairs(story.body or {}) do words = words + word_count(p) end
    return math.max(1, math.floor(words / M.WORDS_PER_MINUTE + 0.5))
end

-- Check a decoded edition and tidy it up. Returns edition, or nil + reason.
-- Bad stories are dropped rather than rejecting the whole paper.
function M.normalize(raw)
    if type(raw) ~= "table" then return nil, "not an edition" end
    if type(raw.date) ~= "string" or not raw.date:match("^%d%d%d%d%-%d%d%-%d%d$") then
        return nil, "edition has no valid date"
    end
    local ed = {
        number = tonumber(raw.number) or 0,
        date = raw.date,
        stories = {},
        parola = nil,
        total_minutes = 0,
    }
    for _, s in ipairs(type(raw.stories) == "table" and raw.stories or {}) do
        if type(s) == "table" and ORDER[s.section] and is_text(s.headline) and type(s.body) == "table" then
            local body = {}
            for _, p in ipairs(s.body) do if is_text(p) then table.insert(body, p) end end
            if #body > 0 then
                local story = {
                    section = s.section,
                    headline = s.headline,
                    dek = is_text(s.dek) and s.dek or nil,
                    source = is_text(s.source) and s.source or nil,
                    published = is_text(s.published) and s.published or nil,
                    byline = is_text(s.byline) and s.byline or nil,
                    body = body,
                }
                story.minutes = M.minutes(story)
                table.insert(ed.stories, story)
            end
        end
    end
    -- Section order from the editorial brief; keep the writer's order within a section.
    for i, s in ipairs(ed.stories) do s._i = i end
    table.sort(ed.stories, function(a, b)
        if ORDER[a.section] ~= ORDER[b.section] then return ORDER[a.section] < ORDER[b.section] end
        return a._i < b._i
    end)
    for _, s in ipairs(ed.stories) do s._i = nil; ed.total_minutes = ed.total_minutes + s.minutes end

    local p = raw.parola
    if type(p) == "table" and is_text(p.word) and is_text(p.meaning) then
        ed.parola = {
            word = p.word, meaning = p.meaning,
            pronunciation = is_text(p.pronunciation) and p.pronunciation or nil,
            part = is_text(p.part) and p.part or nil,
            example_it = is_text(p.example_it) and p.example_it or nil,
            example_en = is_text(p.example_en) and p.example_en or nil,
            note = is_text(p.note) and p.note or nil,
        }
    end
    if #ed.stories == 0 and not ed.parola then return nil, "edition is empty" end
    return ed
end

-- "2026-12-07" -> "Monday, 7 December 2026"
local MONTHS = { "January", "February", "March", "April", "May", "June", "July",
    "August", "September", "October", "November", "December" }
local DAYS = { "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" }
function M.long_date(date_str)
    local y, m, d = date_str:match("^(%d+)-(%d+)-(%d+)$")
    if not y then return date_str end
    local t = os.time{ year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 12 }
    return string.format("%s, %d %s %s", DAYS[tonumber(os.date("%w", t)) + 1], tonumber(d), MONTHS[tonumber(m)], y)
end

-- "2026-12-06" -> "6 Dec"
function M.short_date(date_str)
    local _, m, d = (date_str or ""):match("^(%d+)-(%d+)-(%d+)$")
    if not m then return date_str end
    return string.format("%d %s", tonumber(d), MONTHS[tonumber(m)]:sub(1, 3))
end

-- Split a paragraph that's too long for one page into roughly sentence-sized pieces.
function M.split_sentences(paragraph)
    local parts = {}
    for sentence in paragraph:gmatch("[^%.!?]+[%.!?]*[\"']?%s*") do
        local s = sentence:gsub("%s+$", "")
        if s:match("%S") then table.insert(parts, s) end
    end
    if #parts == 0 then parts = { paragraph } end
    return parts
end

-- Given the height of each block and the space on a page, group blocks into pages.
-- A subheading is never left alone at the bottom of a page.
-- blocks: list of { h = height, heading = true/false }
-- Returns a list of pages, each { first = i, last = j }.
function M.paginate(blocks, first_page_space, page_space, gap)
    local pages, i, space = {}, 1, first_page_space
    gap = gap or 0
    while i <= #blocks do
        local first, used, j = i, 0, i
        while j <= #blocks do
            local need = blocks[j].h + (j > first and gap or 0)
            if used + need > space and j > first then break end
            used = used + need
            j = j + 1
        end
        local last = j - 1
        if last > first and blocks[last].heading and last < #blocks then last = last - 1 end
        table.insert(pages, { first = first, last = last })
        i = last + 1
        space = page_space
    end
    return pages
end

return M
