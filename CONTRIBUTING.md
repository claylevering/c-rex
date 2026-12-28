# Contributing

<img src="assets/builder.png" alt="C-Rex in a hard hat, straining to hold a wrench" width="180" align="right">

You need [Bun](https://bun.sh) and [Rex](https://www.superlogical.com/rex/docs/installation.md) with Rex Server 1.1, which is in preview.

```sh
bun install
bun run check
```

`check` type-checks, runs the tests, and validates and tests the Claude Code plugins. CI runs the same command on Linux. Tests start their own Rex server, so they never touch your sessions.

## Layout

| Path | What goes there |
| --- | --- |
| `rex/lua/crex/` | The Rex plugin, laid out for [Amber](https://github.com/rawnly/amber/blob/main/docs/plugin-authoring.md). `init.lua` is its entry point. |
| `plugins/<name>/` | Claude Code plugins: skills, hooks, commands, MCP servers. |
| `.claude-plugin/marketplace.json` | The list of Claude Code plugins people can install. |
| `docs/` | A page for each part of the Rex plugin. |
| `test/` | Tests for the Rex plugin and the marketplace. |
| `assets/` | C-Rex himself. Read the [art brief](assets/BRIEF.md) before drawing more of him. |

## Add to the Rex plugin

1. Add a module in `rex/lua/crex/` and a palette action for it in `init.lua`. Start action names with `crex_` and titles with `C-Rex:`.
2. Add a page in `docs/` that says what it does, how to use it, and what it can see or change.
3. Add a test that runs it on a throwaway server from [`test/server.ts`](test/server.ts).
4. Add it to the list in the main README.

Custom blocks aren't in Rex's docs yet. Read the [changelog](https://www.superlogical.com/rex/changelog), and expect them to change.

## Add a Claude Code plugin

1. Create `plugins/<name>/.claude-plugin/plugin.json` with a `name`, `version` and `description`, plus a README.
2. Add skills under `skills/`, or an MCP server in `.mcp.json`. Read secrets from the environment as `${VAR:-}` and never commit them.
3. List it in `.claude-plugin/marketplace.json`. Leave the version out there, so `plugin.json` is the only place it lives.
4. Add it to the list in the main README.

Try it before pushing with `claude --plugin-dir plugins/<name>`.

## Release

The Rex plugin and each Claude Code plugin have their own versions. Pushing a tag runs the checks and publishes a GitHub release.

```sh
# The Rex plugin. Amber users get it with `amber update`.
git tag v0.1.0 && git push origin v0.1.0

# A Claude Code plugin: bump version in plugin.json, commit, then
claude plugin tag plugins/rex-lua --push
```
