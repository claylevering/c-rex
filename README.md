![C-Rex, a mint baby dinosaur curled into the letter C, pointing at a terminal](assets/banner.png)

# C-Rex

Plugins and small useful creatures for the [Rex](https://www.superlogical.com/rex) terminal and the coding agents that live in it. The C is for Claxx.

[Meet C-Rex](https://c-rex.claxx.gg/) · [Installation guide](https://c-rex.claxx.gg/docs/) · [Contribute](CONTRIBUTING.md)

## What's in the nest

**For Rex**, in one plugin:

- **[The den](docs/den.md)** puts all your sessions in named, colored groups, with live status and changed files. Answer a waiting agent from there, or jump to it.
- **[The control room](docs/control.md)** leads a team of agents from one pane: what the work is for, what needs your answer, and how each worker feels.
- **[The pet](docs/pet.md)** naps, dances and hollers along with your agents, and eats their tokens.

**For Claude Code in Rex:**

- **[rex-images](plugins/rex-images)** shows pasted images as pictures, not `[Image #1]`.
- **[rex-lua](plugins/rex-lua)** teaches Claude to write and test Rex actions, key bindings and scripts.

<img src="assets/den.png" alt="The den, with two groups of sessions" width="300"> <img src="assets/pet.png" alt="The pet's five moods" width="520">

## Install

The [setup guide](docs/install.md) covers Amber, manual installation and Claude Code.

### The Rex plugin

With [Amber](https://github.com/rawnly/amber), add this to the plugins in your Rex config, then run `amber install claylevering/c-rex`:

```lua
{ "claylevering/c-rex", main = "crex", version = "^0.3.0" },
```

Without Amber, clone this repository and add this to your Rex config, with the path to your clone. Then run `rex config reload`:

```lua
package.path = "/path/to/c-rex/rex/lua/?.lua;/path/to/c-rex/rex/lua/?/init.lua;" .. package.path
require("crex").setup()
```

Then open the command palette and type **C-Rex**. The den and the control room need Rex Server 1.1, which is in preview. The pet works on any version.

### The Claude Code plugins

```sh
claude plugin marketplace add claylevering/c-rex
claude plugin install rex-images@c-rex
claude plugin install rex-lua@c-rex
```

## Hatch something new

<img src="assets/egg.png" alt="C-Rex hatching from a speckled egg" width="160" align="right">

[CONTRIBUTING.md](CONTRIBUTING.md) covers the layout, the checks and how releases work. Before you build, search Rex's [built-in actions](https://www.superlogical.com/rex/docs/reference/mac-actions.md) and [changelog](https://www.superlogical.com/rex/changelog), because it already does a lot. For reading Markdown in Rex, use [mddog](https://github.com/qu8n/mddog).

## Fine print

C-Rex is a fan project. It isn't made or endorsed by Superlogical, who make Rex and own its name and logo. C-Rex is his own dinosaur.

[MIT licensed](LICENSE).
