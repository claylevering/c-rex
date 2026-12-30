# The Den

Every Rex session in one place, sorted into groups you name and color, with live status.

![The den, with two groups, live status and the machine's load](../assets/den.png)

Open it from the command palette with **C-Rex: Open the Den**. It needs Rex Server 1.1, which is in preview.

`±3` beside a session means its repository has three changed files. A closed group still shows a mark when something inside it is waiting, failed or finished. The bottom of the den shows how busy the machine is.

## Keys

| Key | What it does |
| --- | --- |
| `j` `k`, arrows | Move |
| `enter` | Go to the session, or open and close the group |
| click | Select the session, or open and close the group |
| `a` | Answer a session that is waiting, without leaving the den |
| `g` | Put the session in a group. Type a new name to make one, or nothing to take it out |
| `r` | Group the loose sessions that share a Git repository, worktrees included |
| `e` | Rename the group |
| `b` | Change its badge to two letters or an emoji |
| `c` | Change its color |
| `x` | Remove the group and keep its sessions |

To go to a session, turn on **Remote Control** in the Rex app under **Settings → General → Client Info**. The den has to ask the app to switch for you.

## Answer from the den

A red `!` means a session is waiting for you. Press `a` on it to see the end of its screen. Then press a number, `y`, `n` or `enter` to answer, or the arrows, `tab` and `space` to choose first. `esc` goes back without answering.

One answer closes the view. If the screen changed after you last saw it, the den sends nothing and shows you the new one. `↑ more above` means the den couldn't fit everything. If the question itself is cut off, go back and press `enter` to open the session.

## Let an agent tidy up

Scripts and agents can sort your sessions too. Ask yours to group them, or do it by hand:

```sh
rex block call -s SESSION -b DEN tree
rex block call -s SESSION -b DEN group '{"session_id":"session:...","name":"Work"}'
```

Replace `SESSION` with the session that contains the Den and `DEN` with its block ID from `rex block ls -s SESSION`. Use the first command to find the session ID to group.

## What it keeps

Your groups are in `~/.local/state/rex/crex/den.json`, or under `$XDG_STATE_HOME` if you set it. They survive restarts. The den reads the names, status and folders of your sessions, and asks Git how many files changed. It reads what is on a session's screen only while you are answering it, and doesn't save it. Nothing leaves your machine.
