import type { EngineInterface, Register } from 'claude-code'

// Rex draws pictures, but Claude Code doesn't recognize Rex yet and shows [Image #1] instead.
// It reads these once as it starts, before any plugin runs, so they have to be in the settings file.
const VARIABLES = ['CLAUDE_CODE_IMAGE_THUMBNAILS', 'CLAUDE_CODE_FORCE_TERMINAL_IMAGES']

// Returns whether the settings file changed.
async function save($: EngineInterface, isOn: boolean): Promise<boolean> {
  const folder = (await $.env.get('CLAUDE_CONFIG_DIR')) ?? `${await $.env.get('HOME')}/.claude`
  const path = `${folder}/settings.json`
  const { version = 0 } = await $.fs.stat(path)
  const settings = JSON.parse(await $.fs.read(path))

  const env = { ...settings.env }
  for (const name of VARIABLES) {
    if (isOn) env[name] = '1'
    else delete env[name]
  }
  if (VARIABLES.every((name) => env[name] === settings.env?.[name])) return false

  // Writes nothing if the file changed since it was read. The next start tries again.
  const { isSet } = await $.fs.write(path, JSON.stringify({ ...settings, env }, null, 2) + '\n', { ifVersion: version })
  return isSet
}

export const register: Register = (on, options) => {
  on('session.start', async ($, e, next) => {
    if ((await $.env.get('TERM_PROGRAM')) === 'rex') {
      try {
        const isOn = options.images !== false
        if (await save($, isOn)) $.ui.toast(`Images in the chat are ${isOn ? 'on' : 'off'}. Restart Claude Code to see the change.`)
      } catch (error) {
        $.ui.toast(`rex-images couldn't change your settings file: ${error instanceof Error ? error.message : error}`)
      }
    }
    return next(e)
  })

  // Turning the plugin off or uninstalling it puts the settings back.
  on('session.end', async ($, e, next) => {
    if (e.reason === 'unload') await save($, false)
    return next(e)
  })
}
