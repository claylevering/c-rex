-- C-Rex Den: every session in named, colored groups, with live status. Rex runs this file in its own process.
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
local sessions = {} -- { id, label, rank, msg, window_id }, in Rex's order
local machine -- { cpu, used, total, disk_used, disk_total }, shares and bytes
local dens = setmetatable({}, { __mode = "k" })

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
  local list = rex.call("session.list")
  if not list then return end -- The server is busy or restarting. Keep what we had.
  local found = {}
  for _, session in ipairs(list.sessions) do
    local entry = { id = session.session_id, label = session.label, rank = 1 }
    local blocks = rex.call("session.list_blocks", { session_id = entry.id })
    for _, block in ipairs(blocks and blocks.blocks or {}) do
      local status = block.creator_name == TERMINAL and rex.block.call(TERMINAL, "program_status", {
        session_id = entry.id, block_id = block.block_id,
      })
      for _, record in ipairs(status and status.records or {}) do
        local rank = RANK[record.state] or 1
        if rank > entry.rank then
          entry.rank, entry.msg, entry.window_id = rank, record.msg or record.title, block.window_id
        end
      end
    end
    found[#found + 1] = entry
  end
  sessions = found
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

-- Moves a session into the named group, made if it's new. An empty name takes it out of its group.
local function move(id, name)
  name = name:match("^%s*(.-)%s*$")
  local target
  for _, group in ipairs(groups) do
    group.sessions[id] = nil
    if group.name:lower() == name:lower() then target = group end
  end
  if name ~= "" then
    if not target then
      target = { name = name, badge = initials(name), color = COLORS[#groups % #COLORS + 1], sessions = {} }
      groups[#groups + 1] = target
    end
    target.sessions[id] = true
  end
  save()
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

local function activate(self, row)
  if not row then return end
  if not row.session then
    row.group.shut = not row.group.shut
    save()
    return
  end
  -- Rex only allows this when a person pressed the key or clicked in the app.
  local ok = pcall(rex.client.queue, "session.select", { session_id = row.session.id, window_id = row.session.window_id })
  if not ok then self.cache.note = "Open the den in the Rex app to jump." end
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
  enter = function(self) activate(self, (selected(self))) end,
  g = function(self)
    local row = selected(self)
    if not (row and row.session) then return end
    local name = self:input{
      title = "Group for " .. row.session.label, placeholder = "A new or existing group. Empty for none.",
      value = row.group and row.group.name,
    }
    if name then move(row.session.id, name) end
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
  local label = rex.text.truncate(row.session.label, math.max(1, width - #indent - 5))
  frame:print(1, y, mark, indent, state.style(state.glyph), " ", is_selected and bold(label) or label)
end

load()
-- Rex Server 1.1.0-preview.2 lets a plugin's timers reach other sessions only if it also listens for an event.
rex.on("session_destroyed", function() end)
rex.every(2, scan)
rex.every(5, measure)
rex.after(0, scan)
rex.after(0, measure)

local Den = rex.block_type{
  name = "claxx.crex.den",
  title = "C-Rex Den",
  description = "Every session in named, colored groups, with live status.",
  key = function(self, event)
    if keys[event.key] then keys[event.key](self) end
  end,
  create = function(self) dens[self] = true end,
  on = {
    mouse = function(self, event)
      local row = event.kind == "press" and event.button == "left" and (self.cache.hits or {})[event.y]
      if not row then return end
      self.state.selected = row.key
      activate(self, row)
    end,
  },
  -- For scripts and agents, such as one that sorts your sessions for you.
  methods = {
    tree = {
      description = "List the groups and sessions, with each session's state.",
      run = function()
        local out = {}
        for i, session in ipairs(sessions) do
          local group = group_of(session.id)
          out[i] = { session_id = session.id, label = session.label, state = STATES[session.rank].name, group = group and group.name }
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
    footer:hints{ { key = "enter", label = "open" }, { key = "g", label = "group" }, { key = "e", label = "name" }, { key = "b", label = "badge" }, { key = "c", label = "color" } }
    if machine and body.height > 14 then
      local strip
      body, strip = body:cut_bottom(4)
      draw_machine(strip)
    end

    body:print(2, 1, mint("C-Rex Den"))
    if self.cache.note then body:print(2, 2, dim(self.cache.note)) end

    local _, at, list = selected(self)
    local room = body.height - 2
    -- Every row can take two lines: its name, and what it is saying.
    local lines, first = {}, 1
    for i, row in ipairs(list) do
      lines[#lines + 1] = { row = row, i = i }
      if row.session and row.session.msg and row.session.rank > 1 then lines[#lines + 1] = { row = row, i = i, msg = row.session.msg } end
    end
    for n, line in ipairs(lines) do if line.i == at and n > room then first = n - room + 1 end end
    self.cache.hits = {}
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
  for name, run in pairs(keys) do Den.keys[name] = run end
end
