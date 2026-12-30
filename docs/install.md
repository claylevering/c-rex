# Install C-Rex

The Den, the Control Room and the Pet come together in one [Rex](https://www.superlogical.com/rex) plugin. If you use Claude Code inside Rex, you can also install either Claude Code plugin on its own.

## Install with Amber

[Amber](https://github.com/rawnly/amber) manages Lua plugins for Rex. Add this entry to the plugin list in your Rex configuration.

```lua
{ "claylevering/c-rex", main = "crex", version = "^0.3.0" },
```

Install the plugin from your terminal.

```sh
amber install claylevering/c-rex
```

Open the Rex command palette and type **C-Rex**.

- **C-Rex: Open the Den** groups your sessions. It needs Rex Server 1.1, currently in preview.
- **C-Rex: Open the Control Room** shows the work a team of agents is doing for you. It needs Rex Server 1.1 too.
- **C-Rex: Let the Dinosaur Out** opens the Pet. He works on older versions too.

Use `amber update` to pick up new releases.

## Install without Amber

Clone the plugin and keep the path that the second command prints.

```sh
git clone https://github.com/claylevering/c-rex.git
cd c-rex && pwd
```

In your Rex `init.lua`, replace `/path/to/c-rex` with that path.

```lua
local root = "/path/to/c-rex/rex/lua/"
package.path = root .. "?.lua;" .. root .. "?/init.lua;" .. package.path
require("crex").setup()
```

Run `rex config reload`, then open the command palette and look for **C-Rex**. If you see only the Pet, check your server version with `rex version`.

## Claude Code plugins

Add the marketplace once, then choose the plugins you want. These are independent of Amber.

```sh
claude plugin marketplace add claylevering/c-rex
```

For image previews in Claude Code, install **rex-images**. Start Claude Code in Rex, restart it once, then use `/tui fullscreen` on Rex for Mac 1.0 or later.

```sh
claude plugin install rex-images@c-rex
```

For help writing Rex actions, key bindings and scripts, install **rex-lua**. Try asking Claude to write a palette action that opens your usual panes.

```sh
claude plugin install rex-lua@c-rex
```
