![C-Rex, a mint baby dinosaur curled into the letter C, pointing at a terminal](assets/banner.png)

# C-Rex

Plugins, scripts and small useful creatures for the [Rex](https://www.superlogical.com/rex) terminal and the coding agents that live in it. The C is for Claxx.

## What's in the nest

| Tool | For | What it does |
| --- | --- | --- |
| [pet](rex/pet) | Rex | A tiny C-Rex in a pane that naps, works and hollers along with your agents. |
| [rex-lua](plugins/rex-lua) | Claude Code | Teaches Claude to write and test Rex actions, key bindings and scripts. |

![The pet's five moods](assets/pet.png)

## Install

**Claude Code plugins.** Add this repository as a marketplace once, then install what you want:

```sh
claude plugin marketplace add claylevering/c-rex
claude plugin install rex-lua@c-rex
```

**Rex tools.** Clone the repository and follow the README in the tool's folder:

```sh
git clone https://github.com/claylevering/c-rex.git
```

## Hatch something new

<img src="assets/egg.png" alt="C-Rex hatching from a speckled egg" width="160" align="right">

[CONTRIBUTING.md](CONTRIBUTING.md) covers the layout, the checks and how releases work. Before you build, search Rex's [built-in actions](https://www.superlogical.com/rex/docs/reference/mac-actions.md), because it already does a lot.

## Fine print

C-Rex is a fan project. It isn't made or endorsed by Superlogical, who make Rex and own its name and logo. C-Rex is his own dinosaur.

[MIT licensed](LICENSE).
