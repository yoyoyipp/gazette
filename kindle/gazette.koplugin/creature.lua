--[[
The creature's pixel art: a little star-eater with a big pale moon of a
head, a black cloak of a body, and wispy legs. The bulbs on its two antennas
(one long, one short) are where the stars it eats end up.

20 x 26 pixels. "#" = ink, "o" = paper-white (inside the head),
"g" = grey, "." = see-through.

Each mood swaps a few face rows (rows are numbered from 1) on top of BASE.
]]

local BASE = {
    "......##............", --  1 long antenna
    "......##............", --  2
    ".......#....##......", --  3 short antenna
    ".......#....#.......", --  4
    "......########......", --  5 top of head
    "....##oooooooo##....", --  6
    "...#oooooooooooo#...", --  7
    "..#oooooooooooooo#..", --  8
    "..#oooooooooooooo#..", --  9
    ".#oooo##oooo##oooo#.", -- 10 eyes
    ".#oooo##oooo##oooo#.", -- 11 eyes
    ".#oooooooooooooooo#.", -- 12
    ".#oooooooooooooooo#.", -- 13 mouth row
    "..#oooooooooooooo#..", -- 14 mouth row
    "..#oooooooooooooo#..", -- 15
    "...#oooooooooooo#...", -- 16
    "....##oooooooo##....", -- 17
    "......########......", -- 18 chin
    ".....##########.....", -- 19 cloak
    "....############....", -- 20
    "....############....", -- 21
    "...##############...", -- 22
    "...##############...", -- 23
    "...#.##.####.##.#...", -- 24 wisps
    "...#.#..#..#..#.#...", -- 25
    "..#..#..#..#..#..#..", -- 26
}

local FACES = {
    -- wide dot eyes, no mouth: watching you
    curious = {},

    -- ^ ^ eyes, bulb glowing
    pleased = {
        [1]  = ".....g##g...........",
        [2]  = ".....g##g...........",
        [3]  = ".......#...g##g.....",
        [10] = ".#ooooo#ooooo#oooo#.",
        [11] = ".#oooo#o#ooo#o#ooo#.",
    },

    -- ^ ^ eyes, open smile, bulb blazing
    delighted = {
        [1]  = "....g.##.g..........",
        [2]  = ".....g##g...........",
        [3]  = ".....g.#..g##g......",
        [4]  = ".......#...g#.g.....",
        [10] = ".#ooooo#ooooo#oooo#.",
        [11] = ".#oooo#o#ooo#o#ooo#.",
        [13] = ".#oooooo#oo#oooooo#.",
        [14] = "..#oooooo##oooooo#..",
    },

    -- dot eyes, little open mouth: waiting for a star
    restless = {
        [13] = ".#ooooooo##ooooooo#.",
        [14] = "..#oooooo##oooooo#..",
    },

    -- low brows, squint, flat mouth
    grumpy = {
        [8]  = "..#oo#oooooooo#oo#..",
        [9]  = "..#ooo##oooo##ooo#..",
        [10] = ".#oooooooooooooooo#.",
        [14] = "..#ooooo####ooooo#..",
    },

    -- eyes sunk low, frown, bulb dark
    gloomy = {
        [1]  = "......gg............",
        [2]  = "......gg............",
        [3]  = ".......#....gg......",
        [10] = ".#oooooooooooooooo#.",
        [12] = ".#oooo##oooo##oooo#.",
        [13] = ".#ooooooo##ooooooo#.",
        [14] = "..#ooooo#oo#ooooo#..",
    },

    -- heavy lids, eyes peeking out underneath
    drowsy = {
        [10] = ".#ooo###oooo###ooo#.",
        [11] = ".#oooo##oooo##oooo#.",
    },

    -- eyes shut, a little z floating off
    asleep = {
        [1]  = "......gg.......####.",
        [2]  = "......gg.........#..",
        [3]  = ".......#....gg..#...",
        [4]  = ".......#....#..####.",
        [10] = ".#oooooooooooooooo#.",
        [11] = ".#ooo###oooo###ooo#.",
    },
}

local M = {}
M.WIDTH, M.HEIGHT = #BASE[1], #BASE

function M.sprite(mood)
    local face = FACES[mood] or FACES.curious
    local rows = {}
    for i, line in ipairs(BASE) do rows[i] = face[i] or line end
    return rows
end

function M.moods()
    local list = {}
    for k in pairs(FACES) do table.insert(list, k) end
    table.sort(list)
    return list
end

return M
