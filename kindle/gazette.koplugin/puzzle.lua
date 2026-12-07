--[[
Starword: the daily five-letter puzzle. Solving it puts a star in Mote's jar.
No screen code here (see tests/).
]]

local Nest = require("nest")

local M = {}
M.MAX_GUESSES = 6
M.WORD_LENGTH = 5
M.TITLE = "Starword"

function M.pick_word(words, date_str)
    -- Multiply by a prime so consecutive days don't walk through the list in order.
    local idx = (Nest.day_number(date_str) * 7919) % #words + 1
    return words[idx]
end

-- "hit" = right letter, right place; "near" = in the word, wrong place; "miss".
-- Repeated letters are handled the way Wordle does.
function M.score(guess, answer)
    local result, left = {}, {}
    for i = 1, #answer do
        local a, g = answer:sub(i, i), guess:sub(i, i)
        if g == a then result[i] = "hit" else left[a] = (left[a] or 0) + 1 end
    end
    for i = 1, #answer do
        if not result[i] then
            local g = guess:sub(i, i)
            if (left[g] or 0) > 0 then
                result[i] = "near"
                left[g] = left[g] - 1
            else
                result[i] = "miss"
            end
        end
    end
    return result
end

function M.ensure_game(state, words, date_str)
    if not state.game or state.game.date ~= date_str then
        state.game = {
            date = date_str,
            answer = M.pick_word(words, date_str),
            guesses = {},
            typing = "",
            done = false,
            won = false,
        }
    end
    state.game.typing = state.game.typing or ""
    return state.game
end

-- Best thing we know about each letter, for shading the keyboard.
function M.letter_states(game)
    local rank = { miss = 1, near = 2, hit = 3 }
    local out = {}
    for _, word in ipairs(game.guesses) do
        local marks = M.score(word, game.answer)
        for i = 1, #word do
            local ch, mark = word:sub(i, i), marks[i]
            if not out[ch] or rank[mark] > rank[out[ch]] then out[ch] = mark end
        end
    end
    return out
end

-- On-screen keyboard presses. Each returns ok, message.
function M.type_letter(state, ch)
    local game = state.game
    if game.done then return false, nil end
    if #game.typing >= M.WORD_LENGTH then return false, nil end
    game.typing = game.typing .. ch:lower()
    return true, nil
end

function M.delete_letter(state)
    local game = state.game
    if game.done or #game.typing == 0 then return false, nil end
    game.typing = game.typing:sub(1, -2)
    return true, nil
end

function M.submit(state)
    local game = state.game
    if game.done then
        return false, game.won and "Solved. A new word tomorrow." or "Out of tries. A new word tomorrow."
    end
    local word = game.typing:lower()
    if #word ~= M.WORD_LENGTH or not word:match("^%a+$") then
        return false, "Five letters, please."
    end
    table.insert(game.guesses, word)
    game.typing = ""
    if word == game.answer then
        game.done, game.won = true, true
        state.stars = (state.stars or 0) + 1
        state.total_wins = (state.total_wins or 0) + 1
        return true, "Solved! A star for the jar."
    end
    if #game.guesses >= M.MAX_GUESSES then
        game.done = true
        return true, "The word was " .. game.answer:upper() .. ". A new one tomorrow."
    end
    return true, nil
end

return M
