-- C-Rex, a pet for a Rex pane. Run it with: rex do pet.lua --all
local TERMINAL = "com.superlogical.terminal"

local SPRITES = require("sprites")
local DANCE = { "left", "stand", "right", "stand" }

-- Listed from least to most urgent. The most urgent state in any terminal wins.
local MOODS = {
  { state = "idle", pose = "sleep", caption = "all quiet" },
  { state = "working", pose = "stand", caption = "%d working" },
  { state = "done", pose = "stand", caption = "%d done, go look!" },
  { state = "error", pose = "oops", caption = "%d hit an error" },
  { state = "blocked", pose = "stand", caption = "%d waiting on you" },
}
local RANK = {}
for rank, mood in ipairs(MOODS) do RANK[mood.state] = rank end

local function must(result, err)
  if result == nil then error(err, 0) end
  return result
end

-- Returns the most urgent mood, how many terminals share it, one of their messages, and how many are working.
local function sniff()
  local top, count, note, working = 1, 0, nil, 0
  for _, session in ipairs(must(rex.call("session.list")).sessions) do
    -- A session or block can close mid-scan, so a failed lookup counts as empty.
    local list = rex.session.list_blocks{ session_id = session.session_id }
    for _, block in ipairs(list and list.blocks or {}) do
      local status = block.creator_name == TERMINAL and rex.block.call(TERMINAL, "program_status", {
        session_id = session.session_id, block_id = block.block_id,
      })
      local rank, msg, busy = 0, nil, false
      for _, record in ipairs(status and status.records or {}) do
        local r = RANK[record.state] or 0
        if r > rank then rank, msg = r, record.msg or record.title end
        busy = busy or record.state == "working"
      end
      if busy then working = working + 1 end
      if rank > top then top, count, note = rank, 0, nil end
      if rank == top then
        count = count + 1
        note = note or (session.label .. (msg and ": " .. msg or ""))
      end
    end
  end
  return MOODS[top], count, note, working
end

-- Draws two pixel rows per text row with half blocks.
local function draw(mood, count, note, working, frame)
  -- Finished work stays "done" until someone looks, so he dances whenever anything is running.
  local sprite = SPRITES[working > 0 and DANCE[frame % #DANCE + 1] or mood.pose]
  local function pixel(row, col) return SPRITES.color[sprite[row]:sub(col, col)] end

  local out = { "\27[?7l\27[H" }
  for row = 1, #sprite, 2 do
    for col = 1, #sprite[row] do
      local top, bottom = pixel(row, col), pixel(row + 1, col)
      if top and bottom then
        out[#out + 1] = "\27[38;2;" .. top .. ";48;2;" .. bottom .. "m▀\27[0m"
      elseif top or bottom then
        out[#out + 1] = "\27[38;2;" .. (top or bottom) .. "m" .. (top and "▀" or "▄") .. "\27[0m"
      else
        out[#out + 1] = " "
      end
    end
    if mood.state == "idle" and row == 5 then out[#out + 1] = (" z"):rep(frame % 4) end
    if mood.state == "blocked" and row == 5 and frame % 2 == 0 then out[#out + 1] = " !" end
    out[#out + 1] = "\27[K\r\n"
  end
  local others = mood.state ~= "working" and working > 0 and (" · %d working"):format(working) or ""
  out[#out + 1] = "\27[1m " .. mood.caption:format(count) .. others .. "\27[0m\27[K\r\n"
  if mood.state ~= "idle" then out[#out + 1] = " " .. note end
  out[#out + 1] = "\27[K\27[J\27[?7h"
  io.write(table.concat(out))
  io.flush()
end

local stale, frame = true, 0
local mood, count, note, working
for _, event in ipairs{ "terminal.program_status_changed", "terminal.child_exited", "block_closed", "session_destroyed" } do
  rex.on(event, function() stale = true end)
end
rex.every(0.5, function()
  if stale then
    mood, count, note, working = sniff()
    stale = false
  end
  frame = frame + 1
  draw(mood, count, note, working, frame)
end)
