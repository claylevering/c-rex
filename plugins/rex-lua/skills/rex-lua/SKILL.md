---
name: rex-lua
description: Write, test and debug Lua for the Rex terminal. Use when creating or changing a Rex init.lua, a palette action (rex.action), a key binding (rex.bind), a rex do script, a Rex event handler (rex.on), or when Rex Lua fails or silently does nothing.
---

# Writing Lua for Rex

## Before writing anything

1. Check that Rex doesn't already do it. Search the built-in actions and the docs:

   ```sh
   curl -s https://www.superlogical.com/rex/docs/reference/mac-actions.md | grep -i KEYWORD
   curl -s 'https://www.superlogical.com/rex/docs/search.json?q=KEYWORD'
   ```

2. Read the current API instead of guessing names. `rex api describe METHOD` gives a method's exact arguments and result on the installed version. The Lua reference is at `https://www.superlogical.com/rex/docs/reference/lua.md`.

## Pick where the code runs

| You want | Write | Run it with |
| --- | --- | --- |
| A palette entry or a key binding | A module that `init.lua` loads with `require` | `rex config reload` |
| A one-off task | A script | `rex do file.lua key=value` |
| Something that reacts to events | A script that calls `rex.on` | `rex do file.lua`, with `--all` for every session |

- `init.lua` never receives events. `rex.on` there is only a warning, and the handler never runs.
- `rex.ui.pick` and `rex.ui.input` work only inside an action. In a script they return `nil, "unsupported"`.
- `rex.sleep`, `rex.wait`, `rex.after`, `rex.every` and `rex.args` exist only in scripts.
- Rex for Mac runs actions from the Mac's own `init.lua`, even when the session is on a remote host. Rex for iOS uses the `init.lua` on the session's server.

## Failures that look like nothing happened

- API calls return `nil, message` instead of raising. Check the second value, and raise it with `error(err, 0)` when the result matters.
- `rex.session.*` calls fail while `init.lua` is loading. Put them inside an action's `run`.
- Rex doesn't check event names. A misspelled one registers and never fires.
- Prompts return `nil, "failed"` inside `pcall`, inside an action run by `rex.invoke`, and in a function bound straight to a key. Bind the key to an action's name instead.
- `io.popen` and `os.execute` raise an error. Use `rex.exec{ "cmd", "arg" }`.
- An action has 30 seconds to finish, not counting time a prompt is open. Use `rex.exec.start` with `detach = true` for longer work.
- `rex do --all` can't be combined with `-s`.
- Action names allow lowercase letters, digits and underscores. Dots belong to built-in actions.

Rex runs Lua 5.1 with a few later additions, such as `utf8` and `table.move`. There is no `//` operator, and `unpack` is a global.

## Test without touching the user's sessions

Check a config file without loading it into the server:

```sh
rex config check ./draft.lua
```

Run one action from a file without installing it. It really runs, against the current session:

```sh
rex do ./draft.lua --action my_action key=value
```

For anything that creates, closes or types into panes, start a throwaway server. Unset the inherited variables first, or commands reach the user's real server:

```sh
unset REX_BLOCK REX_CLIENT REX_SERVER REX_SESSION
dir=$(mktemp -d /tmp/rex-test.XXXXXX)
rex server run --listen "unix://$dir/rex.sock" --config ./draft.lua \
  --state-dir "$dir/state" --restore=false >"$dir/log" 2>&1 &
rex --autostart=false --server="unix://$dir/rex.sock" ls
```

Kill that server and delete the directory when you finish.

## Install a module

Put the file beside `init.lua` and add `require("name")`. For a module kept in a repository, extend the search path instead of copying it:

```lua
package.path = "/absolute/path/to/repo/?.lua;" .. package.path
require("name")
```

Then run `rex config check && rex config reload`. Show the user the change before editing an `init.lua` that already has content.
