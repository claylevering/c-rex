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

local eaten = 0 -- today's tokens, as of the last finished meal
local full = 0 -- the os.clock() time to stop reading in this tick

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

-- Reads what is new in one log. Returns where it stopped and the tokens it found.
local function nibble(file, offset, midnight, seen)
  local log = io.open(file, "rb")
  if not log then return offset, 0 end
  local size, found = log:seek("end"), 0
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
    if os.clock() > full then coroutine.yield() end
  end
  log:close()
  return offset, found
end

-- Counts today's tokens every 30 seconds. It runs as a coroutine that pauses when a tick's time is up.
local function graze()
  local home = os.getenv("HOME")
  local offsets, today, total, seen = {}, nil, nil, nil
  while true do
    local now = os.date("*t")
    local start = os.time{ year = now.year, month = now.month, day = now.day, hour = 0 }
    if start ~= today then today, total, seen = start, 0, {} end
    local midnight = os.date("!%Y-%m-%dT%H:%M:%S", today) -- Logs use UTC.

    local changed = rex.exec{
      "find", home .. "/.claude/projects", home .. "/.codex/sessions",
      "-type", "f", "-name", "*.jsonl", "-mmin", "-" .. math.ceil((os.time() - today) / 60) + 1,
    }
    for file in (changed and changed.stdout or ""):gmatch("[^\n]+") do
      local found
      offsets[file], found = nibble(file, offsets[file], midnight, seen)
      total = total + found
    end
    eaten = total

    local hungry = os.time() + 30
    repeat coroutine.yield() until os.time() >= hungry
  end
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
local function draw(mood, count, note, frame, food, burp)
  local step = mood.state == "working" and frame % 2 or nil
  local function pixel(row, col)
    local key = SPRITE[row]:sub(col, col)
    if key == "8" then key = step == 0 and "." or "d" end
    if key == "9" then key = step == 1 and "." or "d" end
    if key == "7" and burp then key = "n" end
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
    if burp and row == 5 then out[#out + 1] = " B" .. ("U"):rep(burp) .. "RP!" end
    out[#out + 1] = "\27[K\r\n"
  end
  out[#out + 1] = "\27[1m " .. mood.caption:format(count) .. "\27[0m"
  if mood.state ~= "idle" then out[#out + 1] = "\27[K\r\n " .. note end
  if food then out[#out + 1] = "\27[K\r\n " .. food end
  out[#out + 1] = "\27[K\27[J\27[?7h"
  io.write(table.concat(out))
  io.flush()
end

local stale, frame = true, 0
local mood, count, note
local fed, burp_end = 0, 0
local grazing = coroutine.create(graze)
for _, event in ipairs{ "terminal.program_status_changed", "terminal.child_exited", "block_closed", "session_destroyed" } do
  rex.on(event, function() stale = true end)
end
rex.every(0.5, function()
  if stale then
    mood, count, note = sniff()
    stale = false
  end
  frame = frame + 1
  local food, rank = serve(eaten)
  if rank > fed then burp_end = frame + 6 end
  fed = rank
  draw(mood, count, note, frame, food, frame < burp_end and rank)
  full = os.clock() + 0.05
  -- An error ends the count, not the pet.
  coroutine.resume(grazing)
end)
