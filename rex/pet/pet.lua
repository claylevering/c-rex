-- C-Rex, a pet for a Rex pane. Run it with: rex do pet.lua --all
local TERMINAL = "com.superlogical.terminal"

-- Digits change with mood: 1-6 are the eye, 7 the mouth, 8 and 9 the feet.
local SPRITE = {
  "......cc.mmmmmmm....",
  "...cc..mmmmmmmmmmm..",
  "...cc.mmmmm123mmmmm.",
  ".cc..mmmmmm456mmmmm.",
  ".cc.mmmmmmmmmmrrrrr.",
  "....mmmmmmcmm77777..",
  "cc.mmmmmmmmmrrrr....",
  "cc.mmmmmrr..........",
  "...mmmmmrrmm........",
  "cc.mmmmmrr..........",
  "cc.mmmmmrrr.......m.",
  "...mmmmmmrrr.....mm.",
  ".cc.mmmmmmrrrrrmmmm.",
  ".cc..mmmmmmmmmmmmm..",
  "......mmmmmmmmmm....",
  "......888...999.....",
}

local COLOR = {
  m = "47;214;181", d = "18;165;148", r = "255;243;214",
  c = "255;107;94", n = "20;33;61",
}

-- Listed from least to most urgent. The most urgent state in any terminal wins.
-- Each face gives the colors of digits 1 to 7.
local MOODS = {
  { state = "idle", face = "mmmnnnd", caption = "all quiet" },
  { state = "working", face = "mnmmnmd", caption = "%d working" },
  { state = "done", face = "nnnnmnc", caption = "%d done, go look!" },
  { state = "error", face = "mcmmcmn", caption = "%d hit an error" },
  { state = "blocked", face = "nrnnnnc", caption = "%d waiting on you" },
}
local RANK = {}
for rank, mood in ipairs(MOODS) do RANK[mood.state] = rank end

local function must(result, err)
  if result == nil then error(err, 0) end
  return result
end

-- Returns the most urgent mood, how many terminals share it, and one of their messages.
local function sniff()
  local top, count, note = 1, 0, nil
  for _, session in ipairs(must(rex.call("session.list")).sessions) do
    -- A session or block can close mid-scan, so a failed lookup counts as empty.
    local list = rex.session.list_blocks{ session_id = session.session_id }
    for _, block in ipairs(list and list.blocks or {}) do
      local status = block.creator_name == TERMINAL and rex.block.call(TERMINAL, "program_status", {
        session_id = session.session_id, block_id = block.block_id,
      })
      local rank, msg = 0, nil
      for _, record in ipairs(status and status.records or {}) do
        local r = RANK[record.state] or 0
        if r > rank then rank, msg = r, record.msg or record.title end
      end
      if rank > top then top, count, note = rank, 0, nil end
      if rank == top then
        count = count + 1
        note = note or (session.label .. (msg and ": " .. msg or ""))
      end
    end
  end
  return MOODS[top], count, note
end

-- Draws two pixel rows per text row with half blocks.
local function draw(mood, count, note, frame)
  local step = mood.state == "working" and frame % 2 or nil
  local function pixel(row, col)
    local key = SPRITE[row]:sub(col, col)
    if key == "8" then key = step == 0 and "." or "d" end
    if key == "9" then key = step == 1 and "." or "d" end
    if key:match("[1-7]") then key = mood.face:sub(key, key) end
    return COLOR[key]
  end

  local out = { "\27[?7l\27[H" }
  for row = 1, #SPRITE, 2 do
    out[#out + 1] = step == 1 and "  " or " "
    for col = 1, #SPRITE[row] do
      local top, bottom = pixel(row, col), pixel(row + 1, col)
      if top and bottom then
        out[#out + 1] = "\27[38;2;" .. top .. ";48;2;" .. bottom .. "m▀\27[0m"
      elseif top or bottom then
        out[#out + 1] = "\27[38;2;" .. (top or bottom) .. "m" .. (top and "▀" or "▄") .. "\27[0m"
      else
        out[#out + 1] = " "
      end
    end
    if mood.state == "idle" and row == 3 then out[#out + 1] = (" z"):rep(frame % 4) end
    if mood.state == "blocked" and row == 3 and frame % 2 == 0 then out[#out + 1] = " !" end
    out[#out + 1] = "\27[K\r\n"
  end
  out[#out + 1] = "\27[1m " .. mood.caption:format(count) .. "\27[0m\27[K\r\n"
  if mood.state ~= "idle" then out[#out + 1] = " " .. note end
  out[#out + 1] = "\27[K\27[J\27[?7h"
  io.write(table.concat(out))
  io.flush()
end

local stale, frame = true, 0
local mood, count, note
for _, event in ipairs{ "terminal.program_status_changed", "terminal.child_exited", "block_closed", "session_destroyed" } do
  rex.on(event, function() stale = true end)
end
rex.every(0.5, function()
  if stale then
    mood, count, note = sniff()
    stale = false
  end
  frame = frame + 1
  draw(mood, count, note, frame)
end)
