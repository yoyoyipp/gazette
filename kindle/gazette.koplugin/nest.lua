--[[
Mote's rules: hunger, energy, mood, stars and the Field Notes diary.
No screen code here, so it can be tested on a computer (see tests/).
Written for Lua 5.1 / LuaJIT, which is what KOReader runs.
]]

local M = {}

M.DEFAULT_NAME = "Mote"
M.MAX = 5                    -- hunger and energy both run 0..5
M.HOURS_PER_HUNGER_AWAKE = 8 -- one notch hungrier every 8 hours awake
M.HOURS_PER_HUNGER_ASLEEP = 16
M.HOURS_PER_TIRE = 4         -- one notch less energy every 4 hours awake
M.HOURS_PER_REST = 1.5       -- one notch back every 1.5 hours asleep
M.PLEASED_HOURS = 2          -- how long a meal keeps him pleased
M.NOTES_KEPT = 4

function M.day_number(date_str)
    local y, m, d = date_str:match("^(%d+)-(%d+)-(%d+)$")
    assert(y, "date must look like YYYY-MM-DD")
    local t = os.time{ year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 12 }
    return math.floor(t / 86400)
end

function M.new_state(now, date_str)
    return {
        name = M.DEFAULT_NAME,
        stars = 0,
        fullness = 3,
        energy = 4,
        asleep = false,
        last_tick = now,
        hunger_clock = 0,
        energy_clock = 0,
        last_fed = nil,
        born = date_str,
        total_wins = 0,
        notes = {},
        last_note_day = nil,
        game = nil,
    }
end

function M.age_days(state, date_str)
    return M.day_number(date_str) - M.day_number(state.born) + 1
end

local function say(state, text)
    return (text:gsub("{name}", state.name or M.DEFAULT_NAME))
end

local function pick(list, n)
    return list[(n % #list) + 1]
end

---------------------------------------------------------------- time passing

-- Move a 0..5 meter by whole notches as time accumulates.
local function run_clock(state, clock_key, seconds, rate_hours)
    local rate = rate_hours * 3600
    state[clock_key] = (state[clock_key] or 0) + seconds
    local notches = math.floor(state[clock_key] / rate)
    state[clock_key] = state[clock_key] - notches * rate
    return notches
end

function M.tick(state, now)
    local elapsed = now - (state.last_tick or now)
    state.last_tick = now
    if elapsed <= 0 then return state end

    local hunger_rate = state.asleep and M.HOURS_PER_HUNGER_ASLEEP or M.HOURS_PER_HUNGER_AWAKE
    state.fullness = math.max(0, state.fullness - run_clock(state, "hunger_clock", elapsed, hunger_rate))

    if state.asleep then
        state.energy = math.min(M.MAX, state.energy + run_clock(state, "energy_clock", elapsed, M.HOURS_PER_REST))
    else
        state.energy = math.max(0, state.energy - run_clock(state, "energy_clock", elapsed, M.HOURS_PER_TIRE))
    end
    return state
end

---------------------------------------------------------------- readouts

local HUNGER_LABELS = { [0] = "Starving", "Hungry", "Peckish", "Satisfied", "Full", "Stuffed" }
local ENERGY_LABELS = { [0] = "Exhausted", "Sleepy", "Flagging", "Steady", "Bright", "Wide awake" }
local MOOD_LABELS = {
    asleep = "Dreaming", gloomy = "Gloomy", grumpy = "Grumpy", drowsy = "Drowsy",
    delighted = "Delighted", pleased = "Pleased", restless = "Restless", curious = "Curious",
}

function M.hunger_label(state) return HUNGER_LABELS[state.fullness] end
function M.energy_label(state) return state.asleep and "Asleep" or ENERGY_LABELS[state.energy] end

-- Which face to show. Order matters: the first rule that applies wins.
function M.mood(state, now, today)
    if state.asleep then return "asleep" end
    if state.fullness == 0 then return "gloomy" end
    if state.fullness == 1 then return "grumpy" end
    if state.energy <= 1 then return "drowsy" end
    local recently_fed = state.last_fed and (now - state.last_fed) < M.PLEASED_HOURS * 3600
    if recently_fed then
        local solved_today = state.game and state.game.date == today and state.game.won
        return solved_today and "delighted" or "pleased"
    end
    if state.fullness == 2 then return "restless" end
    if state.fullness >= 4 then return "pleased" end
    return "curious"
end

function M.mood_label(mood) return MOOD_LABELS[mood] end

-- One line under his portrait, e.g. "Waiting for a star".
function M.status_line(state, mood)
    if mood == "asleep" then return "Tucked in" end
    if state.fullness <= 2 then return "Would love a star" end
    if mood == "drowsy" then return "Ready for bed" end
    return "All is well in the nest"
end

---------------------------------------------------------------- Field Notes

local DAILY = {
    "{name} found a smooth grey pebble and kept it under one wisp all morning.",
    "{name} watched a moth circle the lamp for a long time, then nodded, as if agreeing with it.",
    "{name} tried to count the stars in the jar and lost track at four. Started again. Lost track at four.",
    "{name} discovered that the bulb glows a little brighter when humming. Hummed all afternoon.",
    "{name} spent the day rearranging three leaves into a slightly different three leaves.",
    "{name} sat very still by the window to see if the rain would notice. It did not.",
    "{name} found a thread and followed it to the end. The end was a different thread.",
    "{name} practised looking surprised. Got quite good at it.",
    "{name} tried to fold a page corner and was very proud of the result.",
    "{name} listened to the radiator tick and tried to answer it.",
    "{name} made a small pile of crumbs, then a smaller pile, then ate both.",
    "{name} stood on tiptoe at the edge of the shelf and looked at the room for a long while.",
    "{name} found an old ticket stub and wore it like a cape. It suited {name}.",
    "{name} decided today was a slow day and honoured it completely.",
    "{name} chased a dust mote, which felt a bit like chasing a cousin.",
    "{name} tidied the nest, then untidied it slightly so it felt lived in.",
    "{name} tried to whistle. Produced a sort of polite click.",
    "{name} spotted a spider in the corner. They have agreed to share the corner.",
    "{name} spent the morning learning the shape of the word 'ciao'.",
    "{name} pressed an ear to the page and swore it could hear the ink drying.",
    "{name} rolled a bead from one end of the nest to the other eleven times. Unclear why.",
    "{name} looked up at the ceiling and imagined it was sky. Felt very small, in a good way.",
    "{name} found a coin, examined both sides, and decided they were equally good.",
    "{name} napped in a patch of sun that moved, so moved with it.",
    "{name} wrote a very short poem. It went: 'star'.",
    "{name} kept one eye on the clock all day, in case it did anything interesting.",
    "{name} found the warm spot behind the lamp and refused to discuss leaving it.",
    "{name} tried a new walk: three wisps forward, one sideways. Not efficient, but stylish.",
}

local FED = {
    "{name} ate the star in three tiny bites and the bulb flickered on.",
    "{name} held the star for a moment before eating it, to make it last.",
    "{name} finished the star and checked carefully for crumbs of light.",
    "{name} ate the star and glowed quietly for a while afterwards.",
}
local TUCKED = {
    "{name} pulled a corner of the page over like a blanket and was asleep before settling.",
    "{name} turned around twice, curled up, and dimmed the bulb.",
    "{name} yawned an enormous yawn for something so small, then slept.",
}
local WOKEN = {
    "{name} woke up, stretched every wisp, and looked around as if for the first time.",
    "{name} blinked awake and the bulb came on slowly, like a kettle.",
    "{name} sat up, a little rumpled, ready for the day.",
}

local function add_note(state, today, now_hhmm, text)
    table.insert(state.notes, 1, { day = M.age_days(state, today), time = now_hhmm, date = today, text = text })
    while #state.notes > M.NOTES_KEPT do table.remove(state.notes) end
end

-- Once a day, Mote gets a new diary entry.
function M.ensure_daily_note(state, today)
    local day = M.day_number(today)
    if state.last_note_day == day then return false end
    state.last_note_day = day
    add_note(state, today, nil, say(state, pick(DAILY, day)))
    return true
end

-- How a note's date shows in the diary: a time if it's from today, else "Day N".
function M.note_label(note, today)
    if note.date == today and note.time then return note.time end
    return "Day " .. note.day
end

---------------------------------------------------------------- actions
-- Each returns ok, message.

function M.feed(state, now, today, hhmm)
    if state.asleep then return false, say(state, "Shh. {name} is asleep.") end
    if (state.stars or 0) < 1 then return false, "No stars in the jar. Solve the puzzle to earn one." end
    if state.fullness >= M.MAX then return false, say(state, "{name} is stuffed. Save the star for later.") end
    state.stars = state.stars - 1
    state.fullness = state.fullness + 1
    state.last_fed = now
    add_note(state, today, hhmm, say(state, pick(FED, now)))
    return true, nil
end

function M.sleep(state, now, today, hhmm)
    if state.asleep then return false, say(state, "{name} is already asleep.") end
    state.asleep = true
    state.energy_clock = 0
    add_note(state, today, hhmm, say(state, pick(TUCKED, now)))
    return true, nil
end

function M.wake(state, now, today, hhmm)
    if not state.asleep then return false, say(state, "{name} is already awake.") end
    state.asleep = false
    state.energy_clock = 0
    add_note(state, today, hhmm, say(state, pick(WOKEN, now)))
    return true, nil
end

return M
