# Contributing

<img src="assets/builder.png" alt="C-Rex in a hard hat, straining to hold a wrench" width="180" align="right">

Fork the repository, make a branch from `main` and open a pull request. Include the commands you ran. Use fictional sessions in examples and screenshots.

## Website and guides

All you need is [Bun](https://bun.sh) 1.4.2. No account or credentials are required.

```sh
bun run site
bun test ./test/site.test.ts
```

Open the local URL printed by the first command. Run the tests in a second terminal. Edit the Markdown in `docs/` or a plugin README to change its guide. See [the website notes](site/README.md) for the build and deployment.

## Full checks

Install [Rex](https://www.superlogical.com/rex/docs/installation.md) with Rex Server 1.1 and the [Claude Code CLI](https://code.claude.com/docs/en/setup). See [CI](.github/workflows/ci.yml) for the tested versions.

```sh
bun install --frozen-lockfile --ignore-scripts
bun run check
```

`check` type-checks, runs the tests, validates the marketplace and plugins, and tests the image hooks. CI runs it on Linux with both the preview and snapshot channels. The tests start their own Rex servers. Review unfamiliar changes before running them locally, especially hooks and install scripts.

## Layout

| Path | What goes there |
| --- | --- |
| `rex/lua/crex/` | The Rex plugin, laid out for [Amber](https://github.com/rawnly/amber/blob/main/docs/plugin-authoring.md). `init.lua` is its entry point. |
| `plugins/<name>/` | Claude Code plugins: skills, hooks, commands, MCP servers. |
| `.claude-plugin/marketplace.json` | The list of Claude Code plugins people can install. |
| `docs/` | Installation and a page for each part of the Rex plugin. |
| `site/` | The website, plugin listings and animated C-Rex. |
| `test/` | Tests for the Rex plugin, marketplace and site. |
| `assets/` | C-Rex himself. Read the [art brief](assets/BRIEF.md) before drawing more of him. |

## Add to the Rex plugin

1. Add a module in `rex/lua/crex/` and a palette action for it in `init.lua`. Start action names with `crex_` and titles with `C-Rex:`.
2. Add a page in `docs/` that says what it does, how to use it, and what it can see or change.
3. Add a test that runs it on a throwaway server from [`test/server.ts`](test/server.ts).
4. Add a listing in [the site catalog](site/catalog.ts) with the action name minus `crex_` as its slug. Link to the guide in the main README.

Custom blocks aren't in Rex's docs yet. Read the [changelog](https://www.superlogical.com/rex/changelog), and expect them to change.

## Add a Claude Code plugin

1. Create `plugins/<name>/.claude-plugin/plugin.json` with a `name`, `version` and `description`, plus a README.
2. Add skills under `skills/`, or an MCP server in `.mcp.json`. Read secrets from the environment as `${VAR:-}` and never commit them.
3. List it in `.claude-plugin/marketplace.json`. Leave the version out there, so `plugin.json` is the only place it lives.
4. Add a listing in [the site catalog](site/catalog.ts) with the plugin name as its slug. Link to the plugin in the main README.

Try it before pushing with `claude --plugin-dir plugins/<name>`.

## Release

The Rex plugin and each Claude Code plugin have their own versions. Maintainers tag a reviewed commit on `main` in the upstream repository. New tags run both checks before publishing a GitHub release. A Claude Code tag must match the plugin's name and manifest version.

```sh
# The Rex plugin. Amber users get it with `amber update`.
git tag v0.1.0 && git push origin v0.1.0

# A Claude Code plugin: bump version in plugin.json, commit, then
claude plugin tag plugins/rex-lua --push
```
