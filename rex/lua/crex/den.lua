-- C-Rex Den: every session in named, colored groups, with live status. Rex runs this file in its own process.
local app = require("crex.app")

local TERMINAL = "com.superlogical.terminal"
local FILE = rex.settings.folder .. "/den.json"
local COLORS = { "#2fd6b5", "#5b9dff", "#f2c14e", "#ff6b5e", "#a78bfa", "#7bd88f", "#ff9f5a", "#f472b6" }

local style = rex.tui.style
local dim, bold, mint, coral = style{ dim = true }, style{ bold = true }, style{ fg = COLORS[1], bold = true }, style{ fg = "#ff6b5e", bold = true }

-- Listed from least to most urgent. A session shows its most urgent terminal.
local STATES = {
  { name = "idle", glyph = "·", style = dim },
  { name = "working", glyph = "◐", style = mint },
  { name = "done", glyph = "●", style = style{ fg = "#f2c14e", bold = true } },
  { name = "error", glyph = "✕", style = coral },
  { name = "blocked", glyph = "!", style = coral },
}
local RANK = {}
for rank, state in ipairs(STATES) do RANK[state.name] = rank end

-- { name, badge, color, shut, sessions = { [session_id] = true } }, shared by every open den.
-- shortcut: IDs of closed sessions stay in the file, drop them if it ever grows large.
local groups = {}
local sessions = {} -- { id, label, rank, msg, window_id, block_id }, in Rex's order
local repos = {} -- { name, changed } for each session ID whose terminal is in a Git repository
local machine -- { cpu, used, total, disk_used, disk_total }, shares and bytes
local dens = setmetatable({}, { __mode = "k" }) -- each open den's { note, answer }, see attend

local function redraw()
  for den in pairs(dens) do pcall(den.redraw, den) end -- A den can close at any time.
end

local function load()
  local file = io.open(FILE, "r")
  if not file then return end
  local saved = rex.json.decode(file:read("*a"))
  file:close()
  -- Keep a file we can't read, because the next change would write over it.
  if not saved then os.rename(FILE, FILE .. ".broken") end
  for _, group in ipairs(saved and saved.groups or {}) do
    local members = {}
    for _, id in ipairs(group.sessions or {}) do members[id] = true end
    groups[#groups + 1] = { name = group.name, badge = group.badge, color = group.color, shut = group.shut, sessions = members }
  end
end

local function save()
  local saved = {}
  for i, group in ipairs(groups) do
    local members = {}
    for id in pairs(group.sessions) do members[#members + 1] = id end
    table.sort(members)
    saved[i] = { name = group.name, badge = group.badge, color = group.color, shut = group.shut, sessions = rex.json.array(members) }
  end
  rex.exec{ "mkdir", "-p", rex.settings.folder }
  -- Written beside the old file and swapped in, so a crash can't leave half a file.
  local file, err = io.open(FILE .. ".new", "w")
  if not file then error("Couldn't save your groups: " .. err, 0) end
  file:write(rex.json.encode({ groups = rex.json.array(saved) }, { indent = true }))
  file:close()
  os.rename(FILE .. ".new", FILE)
  redraw()
end

local function scan()
  if not next(dens) then return end
  local list = rex.call("session.list")
  if not list then return end -- The server is busy or restarting. Keep what we had.
  local found = {}
  for _, session in ipairs(list.sessions) do
    local entry = { id = session.session_id, label = session.label, rank = 1 }
    local blocks = rex.call("session.list_blocks", { session_id = entry.id })
    for _, block in ipairs(blocks and blocks.blocks or {}) do
      if block.creator_name == TERMINAL then
        entry.block_id = entry.block_id or block.block_id
        local status = rex.block.call(TERMINAL, "program_status", { session_id = entry.id, block_id = block.block_id })
        for _, record in ipairs(status and status.records or {}) do
          local rank = RANK[record.state] or 1
          if rank > entry.rank then
            entry.rank, entry.msg = rank, record.msg or record.title
            entry.window_id, entry.block_id = block.window_id, block.block_id
          end
        end
      end
    end
    found[#found + 1] = entry
  end
  sessions = found
  redraw()
end

-- Prints the Git folder that all worktrees of a repository share, then a line for each changed file.
-- It takes no locks, so it can't get in the way of an agent's own Git commands.
local STATUS = [[
cd "$1" || exit
git rev-parse --path-format=absolute --git-common-dir && git --no-optional-locks -c core.fsmonitor=false status --porcelain]]

local function inspect(folder)
  local result = rex.exec({ "sh", "-c", STATUS, "sh", folder }, { timeout = 5 })
  if not (result and result.ok) then return end
  local lines = {}
  for line in result.stdout:gmatch("[^\n]+") do lines[#lines + 1] = line end
  return { name = lines[1]:gsub("/%.git$", ""):match("[^/]+$"), changed = #lines - 1 }
end

local function survey()
  if not next(dens) then return end
  local found, seen = {}, {}
  for _, session in ipairs(sessions) do
    local process = session.block_id
      and rex.block.call(TERMINAL, "process", { session_id = session.id, block_id = session.block_id })
    local program = process and (process.foreground or process.child)
    local folder = program and program.cwd
    if folder then
      if seen[folder] == nil then seen[folder] = inspect(folder) or false end
      found[session.id] = seen[folder] or nil
    end
  end
  repos = found
  redraw()
end

-- Prints CPU share, memory used and total, and disk used and total, one per line.
local METER = [[
if [ "$(uname)" = Darwin ]; then
  ps -A -o %cpu | awk -v n="$(sysctl -n hw.ncpu)" '{ s += $1 } END { print s / n / 100 }'
  vm_stat | awk -v p="$(sysctl -n hw.pagesize)" '/Pages active|wired down|occupied by compressor/ { s += $NF } END { print s * p }'
  sysctl -n hw.memsize
  df -k /System/Volumes/Data
else
  awk -v n="$(nproc)" '{ print $1 / n }' /proc/loadavg
  awk '/MemTotal/ { t = $2 } /MemAvailable/ { a = $2 } END { print (t - a) * 1024; print t * 1024 }' /proc/meminfo
  df -k /
fi | awk '$1 ~ /^\// { print $3 * 1024; print $2 * 1024; next } NF == 1']]

local function measure()
  if not next(dens) then return end
  local result = rex.exec({ "sh", "-c", METER }, { timeout = 5 })
  local n = {}
  for line in (result and result.ok and result.stdout or ""):gmatch("[^\n]+") do n[#n + 1] = tonumber(line) end
  machine = #n == 5 and { cpu = n[1], used = n[2], total = n[3], disk_used = n[4], disk_total = n[5] } or nil
  redraw()
end

local function group_of(id)
  for i, group in ipairs(groups) do
    if group.sessions[id] then return group, i end
  end
end

-- "Atlas / Harbor" becomes AH, and "security" becomes SE.
local function initials(name)
  local words = {}
  for word in name:gmatch("[%w\128-\255]+") do words[#words + 1] = word end
  if #words > 1 then return (words[1]:sub(1, 1) .. words[2]:sub(1, 1)):upper() end
  return (words[1] or "?"):sub(1, 2):upper()
end

local function group_named(name)
  for _, group in ipairs(groups) do
    if group.name:lower() == name:lower() then return group end
  end
end

-- Moves a session into the named group, made if it's new. An empty name takes it out of its group.
local function place(id, name)
  name = name:match("^%s*(.-)%s*$")
  local target = group_named(name)
  for _, group in ipairs(groups) do group.sessions[id] = nil end
  if name ~= "" then
    if not target then
      target = { name = name, badge = initials(name), color = COLORS[#groups % #COLORS + 1], sessions = {} }
      groups[#groups + 1] = target
    end
    target.sessions[id] = true
  end
end

local function move(id, name)
  place(id, name)
  save()
end

-- Groups the loose sessions that share a repository, or whose repository already has a group. Returns how many moved.
-- shortcut: repositories with the same folder name share a group, compare whole paths if that mixes up real ones.
local function sort_by_repo()
  local loose, count, moved = {}, {}, 0
  for _, session in ipairs(sessions) do
    local repo = repos[session.id]
    if repo and not group_of(session.id) then
      loose[#loose + 1] = { id = session.id, name = repo.name }
      count[repo.name] = (count[repo.name] or 0) + 1
    end
  end
  for _, session in ipairs(loose) do
    if count[session.name] > 1 or group_named(session.name) then
      place(session.id, session.name)
      moved = moved + 1
    end
  end
  if moved > 0 then save() end
  return moved
end

-- What each key types into a terminal that is waiting for an answer. No other key gets there.
local REPLIES = { enter = "\r", y = "y", n = "n", up = "\27[A", down = "\27[B", tab = "\t", space = " " }
for digit = 1, 9 do REPLIES[tostring(digit)] = tostring(digit) end
local MOVES = { up = true, down = true, tab = true, space = true } -- These choose. The rest answer.

-- The end of a terminal's text, which is where a question is.
-- shortcut: Rex can't return only the end, so this reads all the scrollback, and fails on more than 960 KB.
local function read_screen(at)
  local screen = rex.block.call(TERMINAL, "format", {
    session_id = at.session_id, block_id = at.block_id, trim = true, unwrap = true,
  })
  if not screen then return end
  local lines = {}
  for line in (screen.content:match("^(.-)%s*$") .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = line end
  return table.concat(lines, "\n", math.max(1, #lines - 59))
end

local function is_waiting(at)
  local status = rex.block.call(TERMINAL, "program_status", { session_id = at.session_id, block_id = at.block_id })
  for _, record in ipairs(status and status.records or {}) do
    if record.state == "blocked" then return true end
  end
end

-- Shows a waiting terminal in a den, and types the key you pressed.
-- The key is dropped if the text isn't what you were looking at, and one answer closes the view,
-- so a fast or held key can't answer a question you haven't seen.
local function attend(view)
  local answer = view.answer
  local key = answer.key
  answer.key = nil
  local waiting = is_waiting(answer)
  local text = waiting and read_screen(answer)
  if view.answer ~= answer then return end -- You went back while Rex was reading.

  if not waiting then
    view.answer, view.note = nil, answer.label .. " isn't waiting anymore."
  elseif not text then
    view.answer, view.note = nil, "Its screen is too long to show. Press enter."
  elseif key and text ~= answer.text then
    view.note = "The screen changed. Look again."
  elseif key then
    local sent = rex.block.call(TERMINAL, "write", {
      session_id = answer.session_id, block_id = answer.block_id, data = REPLIES[key],
    })
    if not sent then
      view.note = "Rex couldn't send that."
    elseif not MOVES[key] then
      view.answer, view.note = nil, "Sent " .. key .. " to " .. answer.label .. "."
    end
  end
  answer.text = text
end

local function attend_all()
  local waiting = {} -- Collected first, because a den can open or close during the calls.
  for den, view in pairs(dens) do
    if view.answer then waiting[den] = view end
  end
  for den, view in pairs(waiting) do
    attend(view)
    pcall(den.redraw, den)
  end
end

-- The rows on screen: groups with their sessions, then the sessions without a group.
local function rows()
  local out, loose = {}, {}
  for _, group in ipairs(groups) do
    local members, top = {}, 1
    for _, session in ipairs(sessions) do
      if group.sessions[session.id] then
        members[#members + 1] = { key = session.id, session = session, group = group }
        top = math.max(top, session.rank)
      end
    end
    out[#out + 1] = { key = "group " .. group.name, group = group, count = #members, rank = top }
    if not group.shut then
      for _, member in ipairs(members) do out[#out + 1] = member end
    end
  end
  for _, session in ipairs(sessions) do
    if not group_of(session.id) then loose[#loose + 1] = { key = session.id, session = session } end
  end
  for _, row in ipairs(loose) do out[#out + 1] = row end
  return out
end

local function selected(self)
  local list = rows()
  for i, row in ipairs(list) do
    if row.key == self.state.selected then return row, i, list end
  end
  return list[1], 1, list
end

local function step(self, by)
  local _, i, list = selected(self)
  local row = list[math.max(1, math.min(#list, i + by))]
  self.state.selected = row and row.key
end

local function activate(self, row, ctx)
  if not row then return end
  if not row.session then
    row.group.shut = not row.group.shut
    save()
    return
  end
  local err = app.show(ctx, row.session.id, row.session.window_id)
  if err then dens[self].note = "Couldn't go there: " .. err end
end

-- Asks for one line of text about the selected group and hands it to change.
local function edit(self, title, field, change)
  local row = selected(self)
  if not (row and row.group) then return end
  local text = self:input{ title = title .. " " .. row.group.name, value = row.group[field] }
  if text and text:match("%S") then
    change(row.group, text:match("^%s*(.-)%s*$"))
    save()
  end
end

local keys = {
  j = function(self) step(self, 1) end,
  k = function(self) step(self, -1) end,
  enter = function(self, ctx) activate(self, (selected(self)), ctx) end,
  g = function(self)
    local row = selected(self)
    if not (row and row.session) then return end
    local name = self:input{ title = "Group (empty for none)", value = row.group and row.group.name }
    if name then move(row.session.id, name) end
  end,
  a = function(self)
    local row = selected(self)
    local session = row and row.session
    if not session then return end
    if STATES[session.rank].name ~= "blocked" then
      dens[self].note = session.label .. " isn't waiting for an answer."
      return
    end
    dens[self].answer = { session_id = session.id, block_id = session.block_id, label = session.label }
  end,
  r = function(self)
    if sort_by_repo() == 0 then dens[self].note = "No loose sessions share a repository." end
  end,
  e = function(self)
    edit(self, "Rename", "name", function(group, text)
      group.name = text
      self.state.selected = "group " .. text
    end)
  end,
  b = function(self)
    edit(self, "Letters or emoji for", "badge", function(group, text) group.badge = rex.text.truncate(text, 2, "") end)
  end,
  c = function(self)
    local row = selected(self)
    if not (row and row.group) then return end
    local at = 0
    for i, color in ipairs(COLORS) do if color == row.group.color then at = i end end
    row.group.color = COLORS[at % #COLORS + 1]
    save()
  end,
  x = function(self)
    local row = selected(self)
    if not row or row.session then return end
    for i, group in ipairs(groups) do if group == row.group then table.remove(groups, i) break end end
    save()
  end,
}
keys.down, keys.up = keys.j, keys.k

local function press(self, key, ctx)
  local view = dens[self]
  view.note = nil
  if not view.answer then
    if keys[key] then keys[key](self, ctx) end
  elseif key == "esc" then
    view.answer = nil
  elseif REPLIES[key] and view.answer.text then
    view.answer.key = key
  end
end

local function gigabytes(used, total) return ("%.0f of %.0f GB"):format(used / 2 ^ 30, total / 2 ^ 30) end

local function draw_machine(frame)
  local meters = {
    { "CPU", machine.cpu, ("%.0f%%"):format(machine.cpu * 100) },
    { "Memory", machine.used / machine.total, gigabytes(machine.used, machine.total) },
    { "Disk", machine.disk_used / machine.disk_total, gigabytes(machine.disk_used, machine.disk_total) },
  }
  for y, meter in ipairs(meters) do
    local share = math.max(0, math.min(1, meter[2]))
    local filled = math.floor(share * 8 + 0.5)
    frame:print(2, y, meter[1])
    frame:print(9, y, (share > 0.9 and coral or mint)(("━"):rep(filled)), dim(("━"):rep(8 - filled)), " ", dim(meter[3]))
  end
end

local function draw_row(frame, y, row, is_selected)
  local width = frame.width
  local mark = is_selected and mint("›") or " "
  if not row.session then
    local group = row.group
    local badge = style{ fg = "#14213d", bg = group.color, bold = true }
    frame:print(1, y, mark, dim(group.shut and "▸ " or "▾ "), badge(" " .. rex.text.pad(group.badge, 2) .. " "), " ",
      bold(rex.text.truncate(group.name, math.max(1, width - 13))))
    -- A closed group still shows when something inside needs you.
    local state = STATES[row.rank]
    frame:print_right(y, group.shut and row.rank > 1 and state.style(state.glyph .. " ") or "", dim(row.count .. " "))
    return
  end
  local state = STATES[row.session.rank]
  local indent = row.group and "   " or " "
  local repo = repos[row.session.id]
  local changed = repo and repo.changed > 0 and "±" .. repo.changed .. " " or ""
  local label = rex.text.truncate(row.session.label, math.max(1, width - #indent - 5 - rex.text.width(changed)))
  frame:print(1, y, mark, indent, state.style(state.glyph), " ", is_selected and bold(label) or label)
  frame:print_right(y, dim(changed))
end

-- Cuts text into lines that fit, because half a command isn't enough to approve it.
local function wrap(text, width)
  local out = {}
  for line in (text .. "\n"):gmatch("(.-)\n") do
    local is_border = line:gsub("[─╌]+", ""):match("^%s*$")
    local rest = line
    repeat
      local head = rex.text.truncate(rest, width, "")
      out[#out + 1] = head
      rest = rest:sub(#head + 1)
    until rest == "" or head == "" or is_border
  end
  return out
end

local function draw_answer(frame, view)
  local answer = view.answer
  frame:print(2, 1, coral("! "), bold(rex.text.truncate(answer.label, math.max(1, frame.width - 4))))
  local lines = wrap(answer.text or "", math.max(1, frame.width - 2))
  local room = frame.height - 2
  local skipped = math.max(0, #lines - room)
  frame:print(2, 2, dim(view.note or skipped > 0 and "↑ more above" or ""))
  for i = skipped + 1, #lines do frame:print(2, i - skipped + 2, lines[i]) end
end

load()
-- Rex Server 1.1.0-preview.2 lets a plugin's timers reach other sessions only if it also listens for an event.
rex.on("session_destroyed", function() end)
rex.every(2, scan)
rex.every(5, measure)
rex.every(10, survey)
rex.every(0.5, attend_all)

local Den = rex.block_type{
  name = "claxx.crex.den",
  title = "C-Rex Den",
  description = "Every session in named, colored groups, with live status.",
  key = function(self, event)
    if event.key ~= "enter" then press(self, event.key) end
  end,
  create = function(self)
    dens[self] = {}
    rex.after(0, function()
      scan()
      survey()
    end)
    rex.after(0, measure)
  end,
  close = function(self) dens[self] = nil end,
  on = {
    mouse = function(self, event)
      local row = event.kind == "press" and event.button == "left" and (self.cache.hits or {})[event.y]
      if not row then return end
      self.state.selected = row.key
      if not row.session then activate(self, row) end -- Rex doesn't say which app was clicked, so a click can't go there.
    end,
  },
  methods = {
    open = {
      title = "Open", description = "Go to the selected session, or open or close the selected group.",
      keys = "enter",
      run = function(self, _, ctx) press(self, "enter", ctx) end,
    },
    -- The rest are for scripts and agents, such as one that sorts your sessions for you.
    tree = {
      description = "List the groups and sessions, with each session's state, repository and number of changed files.",
      run = function()
        local out = {}
        for i, session in ipairs(sessions) do
          local group, repo = group_of(session.id), repos[session.id]
          out[i] = {
            session_id = session.id, label = session.label, state = STATES[session.rank].name, group = group and group.name,
            repo = repo and repo.name, changed = repo and repo.changed,
          }
        end
        return { sessions = rex.json.array(out) }
      end,
    },
    group = {
      description = "Move a session into a group, which is made if it's new. Leave name out to take it out of its group.",
      args = { session_id = "string", name = "string?" },
      run = function(_, args) move(args.session_id, args.name or "") end,
    },
  },
  draw = function(self, frame)
    local body, footer = frame:cut_bottom(1)
    local view = dens[self]
    self.cache.hits = {}
    if view.answer then
      footer:hints{ { key = "1-9", label = "answer" }, { key = "enter", label = "accept" }, { key = "esc", label = "back" } }
      draw_answer(body, view)
      return
    end
    footer:hints{ { key = "enter", label = "open" }, { key = "a", label = "answer" }, { key = "g", label = "group" }, { key = "r", label = "by repo" }, { key = "e", label = "name" }, { key = "b", label = "badge" }, { key = "c", label = "color" } }
    if machine and body.height > 14 then
      local strip
      body, strip = body:cut_bottom(4)
      draw_machine(strip)
    end

    body:print(2, 1, mint("C-Rex Den"))
    if view.note then body:print(2, 2, dim(view.note)) end

    local _, at, list = selected(self)
    local room = body.height - 2
    -- Every row can take two lines: its name, and what it is saying.
    local lines, first = {}, 1
    for i, row in ipairs(list) do
      lines[#lines + 1] = { row = row, i = i }
      if row.session and row.session.msg and row.session.rank > 1 then lines[#lines + 1] = { row = row, i = i, msg = row.session.msg } end
    end
    for n, line in ipairs(lines) do if line.i == at and n > room then first = n - room + 1 end end
    for n = first, math.min(#lines, first + room - 1) do
      local line, y = lines[n], n - first + 3
      self.cache.hits[y] = line.row
      if line.msg then
        body:print(line.row.group and 7 or 5, y, dim(rex.text.truncate(line.msg, math.max(1, body.width - 8))))
      else
        draw_row(body, y, line.row, line.i == at)
      end
    end
  end,
}

-- Rex Server 1.1.0-preview.4 and older ignore key and have a function for each key.
if not Den.key then
  for _, set in ipairs{ keys, REPLIES, { esc = true } } do
    for name in pairs(set) do
      if name ~= "enter" then Den.keys[name] = function(self) press(self, name) end end
    end
  end
end
