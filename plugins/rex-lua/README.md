# rex-lua

A Claude Code skill for writing [Rex](https://www.superlogical.com/rex) Lua: palette actions, key bindings, `rex do` scripts and event handlers.

Rex ships its own skill for driving the CLI (`rex skill setup`). This one covers the part that skill leaves to the docs: where each kind of Lua runs, which calls fail quietly, and how to test on a throwaway server instead of your real sessions.

```sh
claude plugin marketplace add claylevering/c-rex
claude plugin install rex-lua@c-rex
```

Then ask for something like "add a Rex palette action that opens my dev layout".
