import { expect, mock, test } from 'claude-code/testing'
import type { On } from 'claude-code'

const START = { cwd: '/', surface: 'terminal', isInteractive: true } as const

// Stands in for the settings file and returns a reader for what it holds.
function settingsFile(on: On, settings: object): () => unknown {
  let text = JSON.stringify(settings)
  on('fs.stat', () => ({ value: { kind: 'file', isLink: false, size: text.length, mtimeMs: 0, version: 1 } }))
  on('fs.read', () => ({ value: text }))
  on('fs.write', (_, e) => {
    text = e.text
    return { value: { isSet: true, version: 2 } }
  })
  on('ui.toast', () => ({ value: undefined }))
  on('session.start', (_, e) => ({ cwd: e.cwd }))
  return () => JSON.parse(text)
}

test('turning it on adds the two variables and keeps the rest', async ($, on) => {
  mock.env(on, { TERM_PROGRAM: 'rex', HOME: '/home' })
  const read = settingsFile(on, { model: 'opus', env: { KEEP: 'me' } })
  await $.session.start(START)
  expect(read()).toEqual({
    model: 'opus',
    env: { KEEP: 'me', CLAUDE_CODE_IMAGE_THUMBNAILS: '1', CLAUDE_CODE_FORCE_TERMINAL_IMAGES: '1' },
  })
})

test('turning it off removes them', { options: { images: false } }, async ($, on) => {
  mock.env(on, { TERM_PROGRAM: 'rex', HOME: '/home' })
  const read = settingsFile(on, { env: { KEEP: 'me', CLAUDE_CODE_IMAGE_THUMBNAILS: '1', CLAUDE_CODE_FORCE_TERMINAL_IMAGES: '1' } })
  await $.session.start(START)
  expect(read()).toEqual({ env: { KEEP: 'me' } })
})

test('it changes nothing outside Rex', async ($, on) => {
  mock.env(on, { TERM_PROGRAM: 'Apple_Terminal', HOME: '/home' })
  const read = settingsFile(on, { env: {} })
  await $.session.start(START)
  expect(read()).toEqual({ env: {} })
})
