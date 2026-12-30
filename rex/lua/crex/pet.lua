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

-- Tokens as dinosaur food. The biggest dish that fits is served, and each new dish earns a burp.
local MENU = {
  { tokens = 1e3, one = "nugget", many = "nuggets" },
  { tokens = 1e5, one = "goat", many = "goats" },
  { tokens = 1e6, one = "lawyer", many = "lawyers" },
  { tokens = 1e7, one = "triceratops", many = "triceratops" },
  { tokens = 1e8, one = "theme park", many = "theme parks" },
  { tokens = 1e9, one = "asteroid", many = "asteroids" },
}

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

local eaten = 0 -- today's tokens, as of the last finished meal

-- Returns an id and the new tokens of one log line. Raises an error on a line it can't read.
local function taste(line, file, midnight)
  local entry = rex.json.decode(line)
  if entry.timestamp < midnight then return end
  if entry.type == "assistant" then
    local usage = entry.message.usage
    return entry.message.id, usage.input_tokens + (usage.cache_creation_input_tokens or 0) + usage.output_tokens
  elseif entry.payload.type == "token_count" then
    -- Codex reports have no id, but the running total only moves when tokens are used.
    local info = entry.payload.info
    local usage = info.last_token_usage
    return file .. info.total_token_usage.total_tokens,
      usage.input_tokens - usage.cached_input_tokens + usage.output_tokens
  end
end

-- Steps back from the end in doubling strides, so a huge old log isn't read from the top.
local function find_today(log, size, midnight)
  local back = 2 ^ 20
  while back < size do
    log:seek("set", size - back)
    log:read("*l") -- The stride can land mid-line.
    for line in log:lines() do
      local entry = rex.json.decode(line)
      local time = type(entry) == "table" and entry.timestamp
      if type(time) == "string" then
        if time < midnight then return size - back end
        break
      end
    end
    back = back * 2
  end
  return 0
end

-- Reads what is new in one log until the time is up. Returns where it stopped, the tokens it found, and whether it finished.
local function nibble(file, offset, midnight, seen, full)
  local log = io.open(file, "rb")
  if not log then return offset, 0, true end
  local size, found, done = log:seek("end"), 0, true
  offset = offset or find_today(log, size, midnight)
  log:seek("set", offset)
  for line in log:lines() do
    local after = offset + #line + 1
    if after > size then break end -- Still being written, so read it next time.
    offset = after
    if line:find('"output_tokens"', 1, true) then
      local ok, id, tokens = pcall(taste, line, file, midnight)
      if ok and id then
        -- Logs repeat a reply once per part, and forked sessions copy it.
        found = found + tokens - (seen[id] or 0)
        seen[id] = tokens
      end
    end
    if os.clock() > full then
      done = false
      break
    end
  end
  log:close()
  return offset, found, done
end

local offsets, seen, total = {}, {}, 0
local today, midnight
local plate, hungry = {}, 0 -- the logs left to read, and when to look for more

-- Spends a moment counting today's tokens, and looks for new ones every 30 seconds.
-- Its place is kept in the variables above, because Rex Server 1.0 ends a coroutine between ticks.
local function graze()
  if #plate == 0 then
    if os.time() < hungry then return end
    hungry = os.time() + 30
    local now = os.date("*t")
    local start = os.time{ year = now.year, month = now.month, day = now.day, hour = 0 }
    if start ~= today then today, total, seen = start, 0, {} end
    midnight = os.date("!%Y-%m-%dT%H:%M:%S", today) -- Logs use UTC.

    local home = os.getenv("HOME")
    local changed = rex.exec{
      "find", home .. "/.claude/projects", home .. "/.codex/sessions",
      "-type", "f", "-name", "*.jsonl", "-mmin", "-" .. math.ceil((os.time() - today) / 60) + 1,
    }
    for file in (changed and changed.stdout or ""):gmatch("[^\n]+") do plate[#plate + 1] = file end
  end

  local full = os.clock() + 0.05
  while #plate > 0 and os.clock() < full do
    local file = plate[#plate]
    local found, done
    offsets[file], found, done = nibble(file, offsets[file], midnight, seen, full)
    total = total + found
    if done then plate[#plate] = nil end
  end
  if #plate == 0 then eaten = total end
end

-- Returns the food line and the dish's place on the menu, or nil and 0 before the first nugget.
local function serve(tokens)
  for rank = #MENU, 1, -1 do
    local dish = MENU[rank]
    if tokens >= dish.tokens then
      local n = math.floor(tokens / dish.tokens)
      local amount = tokens < 1e6 and ("%dK"):format(math.floor(tokens / 1e3)) or ("%.1fM"):format(tokens / 1e6)
      return ("ate %d %s, %s tokens"):format(n, n == 1 and dish.one or dish.many, amount), rank
    end
  end
  return nil, 0
end

-- Draws two pixel rows per text row with half blocks.
local function draw(mood, count, note, working, frame, food, burp)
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
  out[#out + 1] = "\27[1m " .. mood.caption:format(count) .. others .. "\27[0m"
  if mood.state ~= "idle" then out[#out + 1] = "\27[K\r\n " .. note end
  if food then out[#out + 1] = "\27[K\r\n " .. food end
  out[#out + 1] = "\27[K\27[J"
  -- Row 9, column 18 is just under his mouth, where every pose leaves room.
  if burp then out[#out + 1] = "\27[9;18HB" .. ("U"):rep(burp) .. "RP!" end
  out[#out + 1] = "\27[?7h"
  io.write(table.concat(out))
  io.flush()
end

local stale, frame = true, 0
local mood, count, note, working
local fed, burp_end = 0, 0
for _, event in ipairs{ "terminal.program_status_changed", "terminal.child_exited", "block_closed", "session_destroyed" } do
  rex.on(event, function() stale = true end)
end
rex.every(0.5, function()
  -- Rex sometimes drops the event from a new session, so he also looks every 2 seconds.
  if stale or frame % 4 == 0 then
    mood, count, note, working = sniff()
    stale = false
  end
  frame = frame + 1
  local food, rank = serve(eaten)
  if rank > fed then burp_end = frame + 6 end
  fed = rank
  draw(mood, count, note, working, frame, food, frame < burp_end and rank)
  pcall(graze) -- Without a count, he is still a good pet.
end)
