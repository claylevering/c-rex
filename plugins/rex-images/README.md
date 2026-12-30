# rex-images

Paste an image into Claude Code in Rex and see the picture in the chat, not `[Image #1]`.

Claude Code can already do this, and so can Rex. Claude Code just doesn't recognize Rex yet. This plugin tells it to go ahead.

## Install and enable previews

```sh
claude plugin marketplace add claylevering/c-rex
claude plugin install rex-images@c-rex
```

Start Claude Code in Rex, then restart it once. After that, pasted images show up as thumbnails. You need Rex for Mac 1.0 or later and Claude Code's full-screen view (`/tui fullscreen`).

## Turn it off

Run `/plugin configure rex-images@c-rex` and switch off **Show pasted images in the chat**, then restart Claude Code. Turning off or uninstalling the plugin does the same.

## What it changes

It adds two entries to `env` in `~/.claude/settings.json`, and removes them when you turn it off:

- `CLAUDE_CODE_IMAGE_THUMBNAILS`
- `CLAUDE_CODE_FORCE_TERMINAL_IMAGES`

If you set either variable yourself, save its previous value first. The plugin removes both entries when disabled. It does not restore previous values.

Claude Code reads that file in every terminal. If you also use one that can't draw pictures, such as Apple's Terminal, images there may show as boxes. If you hit that, turn it off.
