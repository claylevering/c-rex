# The Den

Every Rex session in one place, sorted into groups you name and color, with live status.

![The den, with two groups, live status and the machine's load](../assets/den.png)

Open it from the command palette with **C-Rex: Open the Den**. It needs Rex Server 1.1, which is in preview.

A closed group still shows a mark when something inside it is waiting, failed or finished. The bottom of the den shows how busy the machine is.

## Keys

| Key | What it does |
| --- | --- |
| `j` `k`, arrows | Move |
| `enter`, click | Go to the session, or open and close the group |
| `g` | Put the session in a group. Type a new name to make one, or nothing to take it out |
| `e` | Rename the group |
| `b` | Change its badge to two letters or an emoji |
| `c` | Change its color |
| `x` | Remove the group and keep its sessions |

## Let an agent tidy up

Scripts and agents can sort your sessions too. Ask yours to group them, or do it by hand:

```sh
rex block call -s SESSION -b DEN tree
rex block call -s SESSION -b DEN group '{"session_id":"session:...","name":"Work"}'
```

Replace `SESSION` with the session that contains the Den and `DEN` with its block ID from `rex block ls -s SESSION`. Use the first command to find the session ID to group.

## What it keeps

Your groups are in `~/.local/state/rex/crex/den.json`, or under `$XDG_STATE_HOME` if you set it. They survive restarts. The den reads the names and status of your sessions, never what is on screen, and sends nothing anywhere.
