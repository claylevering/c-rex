-- C-Rex Control Room: an initiative on one screen, from what it is for down to how each worker is doing. Rex runs this file in its own process.
local app = require("crex.app")

local TERMINAL = "com.superlogical.terminal"
local FILE = rex.settings.folder .. "/run.json"
local WORD = rex.settings.folder .. "/owner.jsonl" -- One line for each thing the owner said, for an agent to follow.
local COLLECTIONS = { "meta", "tasks", "questions", "notes", "log" }

local unpack = table.unpack or unpack -- Rex runs Lua 5.1.
local style = rex.tui.style
local dim, bold = style{ dim = true }, style{ bold = true }
local mint, coral = style{ fg = "#2fd6b5", bold = true }, style{ fg = "#ff6b5e", bold = true }
local blue, yellow = style{ fg = "#5b9dff", bold = true }, style{ fg = "#f2c14e", bold = true }

local STATUSES = {
  todo = { glyph = "·", style = dim },
  ready = { glyph = "○", style = blue },
  doing = { glyph = "◐", style = mint },
  review = { glyph = "◆", style = blue },
  done = { glyph = "✓", style = mint },
  blocked = { glyph = "✕", style = coral },
  waiting = { glyph = "…", style = yellow },
  skipped = { glyph = "-", style = dim },
}

-- How a worker says it feels. The uneasy ones stand out, because they are often the first sign of trouble.
local FEELINGS = {
  happy = { face = "^_^" },
  proud = { face = "^o^" },
  curious = { face = "o_o" },
  tired = { face = "-_-" },
  unsure = { face = "?_?", uneasy = true },
  worried = { face = ">_<", uneasy = true },
  stuck = { face = "x_x", uneasy = true },
}
local CALM = "u_u" -- Orchestrators are always calm. It's the job.

-- What a pane's program reports, from least to most urgent, and how that looks on a worker who hasn't said how it feels.
local PANE_STATES = {
  idle = { rank = 1, feeling = "tired" },
  working = { rank = 2, feeling = "curious" },
  done = { rank = 3, feeling = "happy" },
  error = { rank = 4, feeling = "stuck" },
  blocked = { rank = 5, feeling = "unsure" },
}

local run -- { meta, tasks, questions, notes, log }, each a table of documents by ID
local panes = {} -- { session_id, window_id, state } for each block ID that a task or an orchestrator names
local rooms = setmetatable({}, { __mode = "k" }) -- each open room's { note, choice }

local function redraw()
  for room in pairs(rooms) do pcall(room.redraw, room) end -- A room can close at any time.
end

local function empty_run()
  local new = {}
  for _, name in ipairs(COLLECTIONS) do new[name] = {} end
  return new
end

local function now() return os.date("!%Y-%m-%dT%H:%M:%SZ") end

local function state() return run.meta.state or {} end

local function decode(path)
  local file = io.open(path, "r")
  if not file then return end
  local value = rex.json.decode(file:read("*a"))
  file:close()
  return value
end

local function load()
  local saved = decode(FILE)
  -- Keep a file we can't read, because the next change would write over it.
  if not saved then os.rename(FILE, FILE .. ".broken") end
  run = empty_run()
  for _, name in ipairs(COLLECTIONS) do run[name] = saved and saved[name] or {} end
end

-- Marks lists as lists, because an empty one would be saved as {}.
local function mark_lists(doc, fields)
  for _, field in ipairs(fields) do
    if doc[field] then doc[field] = rex.json.array(doc[field]) end
  end
end

local function save()
  mark_lists(state(), { "results", "rules", "orchestrators" })
  for _, task in pairs(run.tasks) do mark_lists(task, { "deps" }) end
  for _, question in pairs(run.questions) do mark_lists(question, { "options" }) end
  rex.exec{ "mkdir", "-p", rex.settings.folder }
  -- Written beside the old file and swapped in, so a crash can't leave half a file.
  local file, err = io.open(FILE .. ".new", "w")
  if not file then error("Couldn't save the initiative: " .. err, 0) end
  file:write(rex.json.encode(run, { indent = true }))
  file:close()
  os.rename(FILE .. ".new", FILE)
  redraw()
end

local logged = 0
local function add_log(by, kind, text)
  logged = logged + 1
  run.log[("c-%d-%d"):format(os.time(), logged)] = { at = now(), by = by, kind = kind, text = text }
end

local function add_note(task, by, text)
  local line = ("— %s %s: %s"):format(by, os.date("%b %d %H:%M"), text)
  task.notes = (task.notes or "") == "" and line or task.notes .. "\n" .. line
end

-- Changes one task the way the skill asks: times are filled in, notes are added to, and changes are logged.
local function change_task(id, doc, fields, by)
  local is_new = next(doc) == nil
  local old_status, was_clear = doc.status, doc.gateCleared
  -- A feeling is about the work at hand, so it ends when the work moves on.
  if fields.status and fields.status ~= old_status then doc.feeling, doc.because = nil, nil end
  for key, value in pairs(fields) do
    if key == "notes" and (doc.notes or "") ~= "" then
      add_note(doc, by, value)
    else
      doc[key] = value
    end
  end
  if is_new then return end -- A new task is part of the plan, not news.
  if doc.status ~= old_status then
    local started = doc.status == "doing" or doc.status == "review" or doc.status == "done"
    if started and (doc.started or "") == "" then doc.started = now() end
    if doc.status == "done" then doc.ended = now() end
    add_log(by, "task", ("%s %s: %s"):format(id, doc.status, doc.title or ""))
  end
  if doc.gateCleared and not was_clear then add_log(by, "gate", ("%s cleared, recorded by %s"):format(id, by)) end
end

-- Raises an error for the first mistake, so that a merge changes everything or nothing.
local function check(name, docs)
  if not run[name] then error("Unknown collection " .. name .. ". Use " .. table.concat(COLLECTIONS, ", ") .. ".", 0) end
  if type(docs) ~= "table" then error(name .. " must be an object of documents by ID.", 0) end
  for id, fields in pairs(docs) do
    if type(fields) ~= "table" then error(name .. "/" .. id .. " must be an object.", 0) end
    if name == "tasks" then
      if fields.status and not STATUSES[fields.status] then error("Unknown status " .. tostring(fields.status) .. " for " .. id, 0) end
      if fields.feeling and not FEELINGS[fields.feeling] then error("Unknown feeling " .. tostring(fields.feeling) .. " for " .. id, 0) end
    end
  end
end

-- Merges a file shaped like the initiative, so one format both starts it and updates it.
local function merge(path, by)
  local changes = decode(path)
  if type(changes) ~= "table" then error("Couldn't read JSON from " .. path, 0) end
  changes._about = nil -- A comment in the example seed.
  for name, docs in pairs(changes) do check(name, docs) end
  for _, name in ipairs(COLLECTIONS) do
    for id, fields in pairs(changes[name] or {}) do
      local doc = run[name][id] or {}
      if name == "tasks" then
        change_task(id, doc, fields, by)
      else
        for key, value in pairs(fields) do doc[key] = value end
      end
      if name ~= "meta" then doc.by, doc.at = fields.by or by, fields.at or now() end
      run[name][id] = doc
    end
  end
  save()
end

-- Saves what the owner said, and adds it to the file an agent follows, so it hears right away.
local function owner_said(kind, id, doc, text)
  local entry = { at = now(), by = state().ownerName or "the owner", kind = kind, id = id, text = text, via = "Control Room" }
  doc.by, doc.at = entry.by, entry.at
  add_log(entry.by, kind, ("%s: %s (owner, Control Room)"):format(id, text))
  save()
  local file, err = io.open(WORD, "a")
  if not file then error("Saved, but couldn't tell the initiative manager: " .. err, 0) end
  file:write(rex.json.encode(entry), "\n")
  file:close()
end

local function is_settled(task) return task.status == "done" or task.status == "skipped" end

-- The IDs of the tasks before this one that still have to finish.
local function unfinished(task)
  local out = {}
  for _, id in ipairs(task.deps or {}) do
    if not (run.tasks[id] and is_settled(run.tasks[id])) then out[#out + 1] = id end
  end
  return out
end

-- A gate is due once the tasks before it are settled, or when someone marks it ready or waiting.
-- One with no tasks before it, such as a rollback, stays out of the way until then.
local function is_due(task)
  if not task.gate or task.gateCleared or is_settled(task) then return false end
  if task.status == "ready" or task.status == "waiting" then return true end
  return #(task.deps or {}) > 0 and #unfinished(task) == 0
end

-- How a task's worker feels: what it said, or what its pane looks like. A pane that is stuck or waiting speaks for itself.
local function feeling_of(task)
  local pane = not is_settled(task) and panes[task.pane]
  if pane and PANE_STATES[pane.state].rank > PANE_STATES.done.rank then return PANE_STATES[pane.state].feeling end
  return task.feeling or (pane and PANE_STATES[pane.state].feeling)
end

local function is_uneasy(task)
  local feeling = feeling_of(task)
  return not is_settled(task) and feeling ~= nil and FEELINGS[feeling].uneasy == true
end

local function sorted(docs, field, keep)
  local out = {}
  for id, doc in pairs(docs) do
    if keep(doc) then out[#out + 1] = { id = id, doc = doc } end
  end
  table.sort(out, function(a, b)
    local x, y = tonumber(a.doc[field]) or math.huge, tonumber(b.doc[field]) or math.huge
    if x ~= y then return x < y end
    return a.id < b.id
  end)
  return out
end

-- The rows on screen: what needs the owner, the results, the rules, then each orchestrator with its tasks.
local function rows(self)
  local out = {}
  for _, item in ipairs(sorted(run.questions, "num", function(doc) return doc.status == "open" end)) do
    out[#out + 1] = { key = "ask " .. item.id, id = item.id, question = item.doc }
  end
  for _, item in ipairs(sorted(run.tasks, "ord", is_due)) do
    out[#out + 1] = { key = "ask " .. item.id, id = item.id, task = item.doc, gate = true }
  end
  local asks = #out

  local function add_section(section, members, starts_open)
    section.toggle = "open " .. section.key
    section.open = self.state[section.toggle]
    if section.open == nil then section.open = starts_open end
    out[#out + 1] = section
    for _, member in ipairs(section.open and members or {}) do out[#out + 1] = member end
  end

  local results, met = {}, 0
  for i, result in ipairs(state().results or {}) do
    results[i] = { key = "result " .. i, result = result }
    if result.met then met = met + 1 end
  end
  if #results > 0 then add_section({ key = "results", name = "Results", tally = met .. "/" .. #results }, results, true) end

  local rules = {}
  for i, rule in ipairs(state().rules or {}) do rules[i] = { key = "rule " .. i, rule = rule } end
  if #rules > 0 then add_section({ key = "rules", name = "Rules", tally = tostring(#rules) }, rules, false) end

  local orchestrators, known = {}, {}
  for _, orchestrator in ipairs(state().orchestrators or {}) do
    orchestrators[#orchestrators + 1], known[orchestrator.id] = orchestrator, true
  end
  orchestrators[#orchestrators + 1] = { id = "", name = "Nobody's yet" } -- So a task with a mistyped orchestrator still shows.
  for _, orchestrator in ipairs(orchestrators) do
    local members, settled, uneasy = {}, 0, 0
    for _, item in ipairs(sorted(run.tasks, "ord", function(doc)
      return doc.orchestrator == orchestrator.id or (orchestrator.id == "" and not known[doc.orchestrator])
    end)) do
      members[#members + 1] = { key = "task " .. item.id, id = item.id, task = item.doc }
      if is_settled(item.doc) then settled = settled + 1 end
      if is_uneasy(item.doc) then uneasy = uneasy + 1 end
    end
    if #members > 0 or orchestrator.id ~= "" then
      add_section({
        key = "orchestrator " .. orchestrator.id, name = orchestrator.name or orchestrator.id, orchestrator = orchestrator,
        tally = settled .. "/" .. #members, uneasy = uneasy,
      }, members, settled < #members)
    end
  end
  return out, asks
end

local function selected(self)
  local list, asks = rows(self)
  for i, row in ipairs(list) do
    if row.key == self.state.selected then return row, i, list, asks end
  end
  return list[1], 1, list, asks
end

local function step(self, by)
  local _, i, list = selected(self)
  local row = list[math.max(1, math.min(#list, i + by))]
  self.state.selected = row and row.key
end

-- Agents can press keys here too, with rex send-key. Only a person speaks for the owner.
local function check_person(ctx)
  if not app.is_person(ctx) then error("Only a person at the Rex app can answer.", 0) end
end

local function answer(self, row, ctx)
  check_person(ctx)
  local choice = rooms[self].choice
  local text = choice and choice.id == row.id and choice.text or self:input{ title = "Your answer" }
  text = text and text:match("^%s*(.-)%s*$")
  if not text or text == "" then return end
  if row.question.status ~= "open" then error("Someone already answered " .. row.id .. ".", 0) end
  row.question.answer, row.question.status = text, "answered"
  owner_said("answer", row.id, row.question, text)
  rooms[self].note = "Answered " .. row.id .. ": " .. text
end

local function clear_gate(self, row, ctx)
  check_person(ctx)
  local text = self:input{ title = "Type GO for " .. row.id }
  if not text then return end
  if text:match("^%s*(.-)%s*$"):upper() ~= "GO" then
    rooms[self].note = "Not cleared. Type GO to allow " .. row.id .. "."
    return
  end
  if row.task.gateCleared then return end
  row.task.gateCleared = true
  add_note(row.task, "the owner", "GO (Control Room)")
  owner_said("gate", row.id, row.task, "GO")
  rooms[self].note = "Cleared " .. row.id .. "."
end

local function jump(self, id, ctx)
  local pane = panes[id]
  if not pane then
    rooms[self].note = "There is no open pane for that."
    return
  end
  local err = app.show(ctx, pane.session_id, pane.window_id)
  if err then rooms[self].note = "Couldn't go there: " .. err end
end

local function activate(self, row, ctx)
  if row.toggle then
    self.state[row.toggle] = not row.open
  elseif row.question then
    answer(self, row, ctx)
  elseif row.gate then
    clear_gate(self, row, ctx)
  elseif row.task then
    jump(self, row.task.pane, ctx)
  end
end

local function press(self, key)
  rooms[self].note, rooms[self].choice = nil, nil -- An answer you chose and then left must not go out later.
  local row = selected(self)
  if not row then return end
  if key == "j" or key == "down" then
    step(self, 1)
  elseif key == "k" or key == "up" then
    step(self, -1)
  elseif row.question and tonumber(key) then
    local option = (row.question.options or {})[tonumber(key)]
    if not option then return end
    rooms[self].choice = { id = row.id, text = option }
    rooms[self].note = ("Enter sends answer %s: %s"):format(key, option)
  end
end

-- Finds the panes of the orchestrators and their workers, and what each one's program says it is doing.
local function watch()
  if not next(rooms) then return end
  local wanted = {}
  for _, orchestrator in ipairs(state().orchestrators or {}) do
    if orchestrator.pane then wanted[orchestrator.pane] = true end
  end
  for _, task in pairs(run.tasks) do
    if task.pane and not is_settled(task) then wanted[task.pane] = true end
  end
  local found = {}
  local list = next(wanted) and rex.call("session.list")
  for _, session in ipairs(list and list.sessions or {}) do
    local blocks = rex.call("session.list_blocks", { session_id = session.session_id })
    for _, block in ipairs(blocks and blocks.blocks or {}) do
      if wanted[block.block_id] then
        local status = block.creator_name == TERMINAL
          and rex.block.call(TERMINAL, "program_status", { session_id = session.session_id, block_id = block.block_id })
        local top = "idle"
        for _, record in ipairs(status and status.records or {}) do
          local known = PANE_STATES[record.state]
          if known and known.rank > PANE_STATES[top].rank then top = record.state end
        end
        found[block.block_id] = { session_id = session.session_id, window_id = block.window_id, state = top }
      end
    end
  end
  panes = found
  redraw()
end

local function wrap(text, width, out)
  for line in (text .. "\n"):gmatch("(.-)\n") do
    local current = ""
    for word in line:gmatch("%S+") do
      local longer = current == "" and word or current .. " " .. word
      if rex.text.width(longer) > width and current ~= "" then
        out[#out + 1] = current
        longer = word
      end
      current = longer
    end
    if current ~= "" then out[#out + 1] = current end
  end
end

-- What the selected row is about, as lines that fit.
local function describe(row, width)
  local out = {}
  local function add(label, text)
    if text and text ~= "" then wrap(label .. text, width, out) end
  end
  if row.question then
    add("", row.question.text)
    add("", row.question.context)
    add("Recommended: ", row.question.rec)
    for i, option in ipairs(row.question.options or {}) do add(i .. " ", option) end
  elseif row.task then
    local task = row.task
    local feeling = feeling_of(task)
    local because = task.feeling == feeling and task.because
    add("", task.title)
    add("", task.detail)
    add("After: ", table.concat(unfinished(task), ", "))
    if feeling then add((task.worker or "The worker") .. " feels ", feeling .. (because and ": " .. because or ".")) end
    if panes[task.pane] then add("Its pane is ", panes[task.pane].state .. ".") end
    add("Result: ", task.result)
    add("", task.notes)
  elseif row.result then
    add("", row.result.text)
    add("Evidence: ", row.result.evidence)
  elseif row.rule then
    add("", row.rule.title)
    add("", row.rule.text)
  elseif row.orchestrator then
    add("", row.orchestrator.goal)
    if panes[row.orchestrator.pane] then add("Its pane is ", panes[row.orchestrator.pane].state .. ".") end
  end
  return out
end

-- Prints text, and on the right the parts of who, each { style, text }.
local function draw_line(frame, y, is_selected, before, text, who)
  local right, used = {}, 0
  for _, part in ipairs(who) do
    right[#right + 1] = part[1](part[2] .. " ")
    used = used + rex.text.width(part[2]) + 1
  end
  frame:print(1, y, is_selected and mint("›") or " ")
  frame:print(2, y, unpack(before))
  text = rex.text.truncate(text, math.max(1, frame.width - before.width - used - 2))
  frame:print(2 + before.width, y, is_selected and bold(text) or text)
  frame:print_right(y, unpack(right))
end

local function draw_row(frame, y, row, is_selected)
  if row.question then
    draw_line(frame, y, is_selected, { " ", yellow("?"), " ", width = 3 }, row.question.text or row.id, {})
  elseif row.gate then
    draw_line(frame, y, is_selected, { " ", coral("!"), " ", width = 3 }, "GO? " .. (row.task.title or row.id), {})
  elseif row.toggle then
    local who = {}
    if row.uneasy and row.uneasy > 0 then who[#who + 1] = { coral, row.uneasy .. " uneasy" } end
    if row.orchestrator and row.orchestrator.id ~= "" then who[#who + 1] = { dim, CALM } end
    who[#who + 1] = { dim, row.tally }
    draw_line(frame, y, is_selected, { dim(row.open and "▾ " or "▸ "), width = 2 }, row.name, who)
  elseif row.result then
    local glyph = row.result.met and mint("✓") or dim("·")
    draw_line(frame, y, is_selected, { "   ", glyph, " ", width = 5 }, row.result.text or "", {})
  elseif row.rule then
    draw_line(frame, y, is_selected, { "   ", dim("-"), " ", width = 5 }, row.rule.title or row.rule.text or "", {})
  else
    local task = row.task
    local status = STATUSES[task.status] or STATUSES.todo
    local feeling = feeling_of(task)
    local who = {}
    if task.gate and not task.gateCleared and not is_settled(task) then who[#who + 1] = { yellow, "gate" } end
    if task.worker then who[#who + 1] = { dim, task.worker } end
    if feeling then who[#who + 1] = { is_uneasy(task) and coral or dim, FEELINGS[feeling].face } end
    draw_line(frame, y, is_selected, { "   ", status.style(status.glyph), " ", width = 5 }, task.title or row.id, who)
  end
end

local function draw_list(self, body, top, height, list, at, asks)
  local lines = {}
  if asks > 0 then lines[1] = { text = coral("Needs you") } end
  for i, row in ipairs(list) do
    if i == asks + 1 and asks > 0 then lines[#lines + 1] = { text = "" } end
    lines[#lines + 1] = { row = row, i = i }
  end
  local first = 1
  for n, line in ipairs(lines) do
    if line.i == at and n > height then first = n - height + 1 end
  end
  for n = first, math.min(#lines, first + height - 1) do
    local line, y = lines[n], top + n - first
    if line.row then
      self.cache.hits[y] = line.row
      draw_row(body, y, line.row, line.i == at)
    else
      body:print(2, y, line.text)
    end
  end
end

load()
-- Rex Server 1.1.0-preview.2 lets a plugin's timers reach other sessions only if it also listens for an event.
rex.on("session_destroyed", function() end)
rex.every(2, watch)

local Room = rex.block_type{
  name = "claxx.crex-control.room",
  title = "C-Rex Control Room",
  description = "An initiative: its intent, what needs you, its results, and how each orchestrator and worker is doing.",
  key = function(self, event)
    if event.key ~= "enter" and event.key ~= "p" then press(self, event.key) end -- Those two are methods, below.
  end,
  create = function(self) rooms[self] = {} end,
  close = function(self) rooms[self] = nil end,
  on = {
    mouse = function(self, event)
      local row = event.kind == "press" and event.button == "left" and (self.cache.hits or {})[event.y]
      if not row then return end
      self.state.selected, rooms[self].choice = row.key, nil
      -- A click only selects a question or a gate, so that opening one is always on purpose.
      if row.toggle then activate(self, row) end
    end,
  },
  methods = {
    open = {
      title = "Answer or Open", description = "Answer the selected question or gate, open or close a section, or go to a task's pane.",
      keys = "enter",
      run = function(self, _, ctx)
        rooms[self].note = nil
        local row = selected(self)
        if row then activate(self, row, ctx) end
      end,
    },
    go = {
      title = "Go to Pane", description = "Go to the pane of the selected worker or orchestrator.",
      keys = "p",
      run = function(self, _, ctx)
        rooms[self].note = nil
        local row = selected(self)
        if row then jump(self, (row.task or row.orchestrator or {}).pane, ctx) end
      end,
    },
    -- The rest are for the agents running the initiative.
    merge = {
      description = "Merge a JSON file shaped like the initiative into it. Give the file's full path and who is writing.",
      args = { file = "string", by = "string" },
      run = function(_, args) merge(args.file, args.by) end,
    },
    archive = {
      description = "Put the finished initiative in its own file and clear the room. Returns the file's path.",
      run = function()
        local path = ("%s/run-%d.json"):format(rex.settings.folder, os.time())
        if not os.rename(FILE, path) then error("There is no initiative to archive.", 0) end
        run, panes = empty_run(), {}
        redraw()
        return { file = path }
      end,
    },
  },
  draw = function(self, frame)
    self.cache.hits = {}
    local body, footer = frame:cut_bottom(1)
    footer:hints{ { key = "enter", label = "answer or open" }, { key = "1-9", label = "choose" }, { key = "p", label = "go to pane" } }

    local width = math.max(1, body.width - 2)
    body:print(2, 1, mint(rex.text.truncate(state().title or "C-Rex Control Room", width)))
    local intent = {}
    wrap(state().intent or "", width, intent)
    local shown = math.min(#intent, 4)
    for i = 1, shown do
      body:print(2, 1 + i, i == shown and #intent > shown and rex.text.truncate(intent[i], width - 2, "") .. " …" or intent[i])
    end
    body:print(2, 2 + shown, dim(rex.text.truncate(rooms[self].note or state().headline or "", width)))

    local top = 4 + shown
    local row, at, list, asks = selected(self)
    if not row then
      body:print(2, top, "Nothing here yet. Ask Claude to be the")
      body:print(2, top + 1, "initiative manager and use this room.")
      return
    end

    local lines = describe(row, width)
    local height = math.min(#lines, math.floor(body.height / 3))
    local last = body.height - height
    for i = 1, height do
      local is_cut = i == height and #lines > height
      body:print(2, last + i, dim(is_cut and rex.text.truncate(lines[i], width - 2, "") .. " …" or lines[i]))
    end
    draw_list(self, body, top, math.max(1, last - top), list, at, asks)
  end,
}

-- Rex Server 1.1.0-preview.4 and older ignore key and have a function for each key.
if not Room.key then
  for _, name in ipairs{ "j", "k", "up", "down", "1", "2", "3", "4", "5", "6", "7", "8", "9" } do
    Room.keys[name] = function(self) press(self, name) end
  end
end
