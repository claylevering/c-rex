# pet

A tiny C-Rex that lives in a Rex pane and watches every session on that Rex server for you.

![C-Rex asleep, working, done, upset and waiting](../../assets/pet.png)

It sleeps while things are quiet and marches while programs work. When something finishes, fails or needs an answer, it tells you which session to look at. If several things are going on, the most urgent one wins.

## Run it

You need Rex and a clone of this repository. From the repository root, in a Rex pane:

```sh
rex split --split=below --ratio 28 --focus=false --label C-Rex -- rex do "$PWD/rex/pet/pet.lua" --all
```

It needs about 11 rows and 34 columns. Close the pane to send it home.

## What it eats

Tokens. Under the caption, C-Rex says how many your coding agents have used today, as dinosaur food:

```
ate 3 goats, 312K tokens
```

| Dish | Tokens |
| --- | --- |
| nugget | 1 thousand |
| goat | 100 thousand |
| lawyer | 1 million |
| triceratops | 10 million |
| theme park | 100 million |
| asteroid | 1 billion |

He burps after his first count and each time he moves up to a bigger dish. Bigger dishes make longer burps.

The number adds up new input, cache writes and output since midnight, your time. Cache reads don't count. They are the same tokens chewed again, and there are so many that they would hide everything else. Treat it as a snack count, not a bill.

It comes from the logs that changed today in `~/.claude/projects` (Claude Code) and `~/.codex/sessions` (Codex). The pet uses only the token counts, timestamps and reply IDs in them. It checks for new ones every 30 seconds. On a busy day the first count can take a minute. If there are no logs, or none he can read, the line isn't there.

## What it can see

Programs report their state with Rex's [Program Status Protocol](https://www.superlogical.com/rex/docs/build/program-status.md). Claude Code already does. Anything else can join in from a shell script:

```sh
printf '\033]7501;state=done:msg=%s\033\\' "$(printf 'Backup finished' | base64)"
```

The pet only reads those reports and the logs above. It never types into a pane or sends anything off your machine.
