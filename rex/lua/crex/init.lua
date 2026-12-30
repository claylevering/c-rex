-- C-Rex for Rex. Amber calls setup for you. Without Amber, call require("crex").setup() in init.lua.
local M = {}

-- Finds a file of this plugin the way require finds modules.
local function find(name)
  for template in package.path:gmatch("[^;]+") do
    local path = template:gsub("%?", "crex/" .. name, 1)
    local file = io.open(path, "r")
    if file then
      file:close()
      return path
    end
  end
  error("c-rex: can't find " .. name, 0)
end

local function open_beside(ctx, split)
  local result, err = rex.session.new_split{
    anchor_id = ctx.block_id,
    direction = split.direction,
    side = split.side,
    ratio = split.ratio,
    focus = split.focus,
    layout = split.layout,
  }
  if not result then error(err, 0) end
end

function M.setup()
  local pet = find("pet")
  rex.action{
    name = "crex_pet",
    title = "C-Rex: Let the Dinosaur Out",
    description = "Opens the pet in a pane below. He watches every session.",
    category = "C-Rex",
    run = function(ctx)
      open_beside(ctx, {
        direction = "vertical", side = "after", ratio = 0.6, focus = false,
        layout = rex.layout.block{
          flavor = "com.superlogical.terminal.shell",
          options = { command = { "rex", "do", pet, "--all" } },
        },
      })
    end,
  }

  if not rex.plugin then return end -- Custom blocks need Rex Server 1.1.

  local state = os.getenv("XDG_STATE_HOME") or (os.getenv("HOME") .. "/.local/state")
  rex.plugin{ name = "claxx.crex", module = "crex.den", settings = { folder = state .. "/rex/crex" } }
  rex.action{
    name = "crex_den",
    title = "C-Rex: Open the Den",
    description = "Shows every session in named, colored groups.",
    category = "C-Rex",
    keywords = "sidebar sessions groups",
    run = function(ctx)
      open_beside(ctx, {
        direction = "horizontal", side = "before", ratio = 0.25, focus = true,
        layout = rex.layout.block{ flavor = "claxx.crex.den" },
      })
    end,
  }

  rex.plugin{ name = "claxx.crex-control", module = "crex.control", settings = { folder = state .. "/rex/crex" } }
  rex.action{
    name = "crex_control",
    title = "C-Rex: Open the Control Room",
    description = "Shows an initiative: its intent, what needs you, and how each agent is doing.",
    category = "C-Rex",
    keywords = "initiative manager orchestrator workers release tracker",
    run = function(ctx)
      open_beside(ctx, {
        direction = "horizontal", side = "after", ratio = 0.6, focus = false,
        layout = rex.layout.block{ flavor = "claxx.crex-control.room" },
      })
    end,
  }
end

return M
