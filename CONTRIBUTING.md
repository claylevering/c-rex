# Contributing

<img src="assets/builder.png" alt="C-Rex in a hard hat, straining to hold a wrench" width="180" align="right">

You need [Bun](https://bun.sh) and [Rex](https://www.superlogical.com/rex/docs/installation.md).

```sh
bun install
bun run check
```

`check` type-checks, runs the tests and validates the plugin marketplace. CI runs the same command on Linux. Tests start their own Rex server, so they never touch your sessions.

## Layout

| Path | What goes there |
| --- | --- |
| `rex/<name>/` | Tools that run in Rex: Lua modules, `rex do` scripts, themes. |
| `plugins/<name>/` | Claude Code plugins: skills, hooks, commands, MCP servers. |
| `.claude-plugin/marketplace.json` | The list of Claude Code plugins people can install. |
| `test/` | Tests for all of the above. |
| `assets/` | C-Rex himself. Read the [art brief](assets/BRIEF.md) before drawing more of him. |

## Add a Rex tool

1. Create `rex/<name>/` with the Lua and a README that says what it does, how to run it, and what it can see or change.
2. Add a test that runs it on a throwaway server. Copy the setup in [`test/pet.test.ts`](test/pet.test.ts).
3. Add a row to the table in the main README.

## Add a Claude Code plugin

1. Create `plugins/<name>/.claude-plugin/plugin.json` with a `name`, `version` and `description`, plus a README.
2. Add skills under `skills/`, or an MCP server in `.mcp.json`. Read secrets from the environment as `${VAR:-}` and never commit them.
3. List it in `.claude-plugin/marketplace.json`. Leave the version out there, so `plugin.json` is the only place it lives.
4. Add a row to the table in the main README.

Try it before pushing with `claude --plugin-dir plugins/<name>`.

## Release

Each tool has its own version. Pushing a tag named `<name>--v<version>` runs the checks and publishes a GitHub release with a zip of that folder.

```sh
# A Claude Code plugin: bump version in plugin.json, commit, then
claude plugin tag plugins/rex-lua --push

# A Rex tool
git tag pet--v0.1.0 && git push origin pet--v0.1.0
```
