# pet

A tiny C-Rex that lives in a Rex pane and watches every session on that Rex server for you.

![C-Rex asleep, working, done, upset and waiting](../../assets/pet.png)

It sleeps while things are quiet and marches while programs work. When something finishes, fails or needs an answer, it tells you which session to look at. If several things are going on, the most urgent one wins.

## Run it

You need Rex and a clone of this repository. From the repository root, in a Rex pane:

```sh
rex split --split=below --ratio 25 --focus=false --label C-Rex -- rex do "$PWD/rex/pet/pet.lua" --all
```

It needs about 10 rows and 24 columns. Close the pane to send it home.

## What it can see

Programs report their state with Rex's [Program Status Protocol](https://www.superlogical.com/rex/docs/build/program-status.md). Claude Code already does. Anything else can join in from a shell script:

```sh
printf '\033]7501;state=done:msg=%s\033\\' "$(printf 'Backup finished' | base64)"
```

The pet only reads those reports. It never types into a pane or sends anything off your machine.
