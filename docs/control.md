# The Control Room

A big piece of work by several agents, on one screen: what it is for, what needs you, how far it has come, and how each worker is doing.

Open it from the command palette with **C-Rex: Open the Control Room**. It needs Rex Server 1.1, which is in preview.

## Who's who

- **You** own it. You say what it is for, and nothing irreversible happens without your word.
- **The initiative manager** is the agent closest to you. It keeps the intent, the results and the rules, and brings you the decisions that are yours.
- **Orchestrators** each run one part of the work. They break it into tasks, hand those out and check what comes back. They are always calm.
- **Workers** each do one task. They have feelings.

Your agents keep the room up to date. You answer from it. It is made for Claude Code sessions, but anything that can write a JSON file can use it.

## What you see

The intent stays at the top. Under it come the questions and gates waiting for you, the results so far, the rules, and each orchestrator with its tasks.

| Key | What it does |
| --- | --- |
| `j` `k`, arrows | Move |
| `1`-`9` | Choose one of the listed answers to a question. `enter` sends it |
| `enter` | Type an answer, allow a gate, open or close a section, or go to the pane working on a task |
| `p` | Go to the pane of a worker or an orchestrator |

Moving away drops an answer you chose but didn't send. A gate opens only when you type `GO`.

To go to a pane, turn on **Remote Control** in the Rex app under **Settings → General → Client Info**. The room has to ask the app to switch for you.

A gate is due when all the tasks before it are done, or when an agent marks it ready or waiting. One with no tasks before it, such as a rollback, stays out of the way until an agent marks it.

## How workers feel

| Face | Feeling |
| --- | --- |
| `^_^` `^o^` | happy, proud |
| `o_o` `-_-` | curious, tired |
| `?_?` `>_<` `x_x` | unsure, worried, stuck |

A worker can say how it feels and why, such as "worried: the row counts moved while I was counting". That is often the first sign of trouble, so the last three are red and counted next to their orchestrator. A feeling ends when the task moves on.

If a worker hasn't said, its face comes from what its pane is doing. A pane that failed or is waiting for an answer always shows.

## For the agents

Find the room's block ID with `rex block ls -s SESSION --json`. Its flavor is `claxx.crex-control.room`.

Write a JSON file with only what changed, then merge it. The same format starts an initiative and updates it:

```json
{
  "meta": { "state": {
    "title": "Move the database",
    "intent": "The old host can be switched off and nobody has lost data. Slow is fine.",
    "headline": "Rehearsing the copy.",
    "results": [{ "text": "The app runs on the new host", "met": false }],
    "rules": [{ "title": "The old host is read-only.", "text": "No writes until the owner says so." }],
    "orchestrators": [{ "id": "data", "name": "Data", "goal": "Every row arrives.", "pane": "block:..." }]
  } },
  "tasks": { "data-1": { "orchestrator": "data", "ord": 10, "title": "Rehearse the copy", "status": "doing",
    "worker": "Juno", "pane": "block:...", "feeling": "worried", "because": "the row counts moved" } },
  "questions": { "q1": { "num": 1, "text": "How long may writes stop?", "rec": "90 minutes", "options": ["90 minutes", "60 minutes"], "status": "open" } }
}
```

```sh
rex block call -s SESSION -b ROOM merge '{"file":"/full/path/changes.json","by":"Data"}'
```

- **Tasks** have a status: `todo`, `ready`, `doing`, `review`, `done`, `blocked`, `waiting` or `skipped`. `deps` lists the tasks before it, `gate` marks one that needs the owner, and `result` says what came of it.
- **`pane`** is the block ID that `rex run --json` prints. The room shows what that pane is doing.
- **Notes** on a task are added to, never replaced. Start and end times and a log entry are filled in when its status changes.
- **Lists** in `state`, such as `results`, are replaced whole.
- A file with a mistake in it changes nothing.

To hear an answer right away, follow the file the room adds one line to each time the owner answers:

```sh
tail -n 0 -F ~/.local/state/rex/crex/owner.jsonl
```

When the work is over, `archive` puts it in its own file and clears the room.

## What it keeps

Everything is in `~/.local/state/rex/crex/run.json`, or under `$XDG_STATE_HOME` if you set it. There is one initiative at a time. The room reads the status that programs report, never what is on screen, and sends nothing anywhere.

Only the Rex app can answer. The room refuses keys and calls from the `rex` command, so an agent can't answer for you by accident. It is still a clear record of your decision, not a lock. Any program running as you can edit that file, or pretend to be the app.
