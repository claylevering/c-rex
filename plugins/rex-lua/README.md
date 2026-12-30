# rex-lua

A Claude Code skill for writing [Rex](https://www.superlogical.com/rex) Lua: palette actions, key bindings, `rex do` scripts and event handlers.

Rex ships a skill for driving the CLI (`rex skill setup`). The rex-lua skill helps Claude decide where Lua should run and catch calls that can fail quietly.

## Install the skill

```sh
claude plugin marketplace add claylevering/c-rex
claude plugin install rex-lua@c-rex
```

## Try it

Ask Claude to “add a Rex palette action that opens my dev layout with a shell beside the editor. Check it on a throwaway server.”

For an action or key binding, Claude can put the code in a module loaded by `init.lua`. For an event handler, it needs a running script. An event handler registered in `init.lua` never fires.

## Check a change

Run `rex config check ./draft.lua` to validate a config file without loading it. Test anything that creates, closes or types into panes on a separate server. The [Rex Lua reference](https://www.superlogical.com/rex/docs/reference/lua.md) lists the available calls.

The plugin supplies instructions to Claude. It has no startup hook and makes no changes to your Rex configuration when installed. Review the commands and files Claude proposes before applying them.
