import { expect, mock, test } from 'claude-code/testing'
import type { ContextCategory, SessionUsage } from 'claude-code'

const row = (name: string, tokens: number, kind: ContextCategory['kind'] = 'used'): ContextCategory => ({
  name,
  tokens,
  kind,
  color: 'inactive',
  isDeferred: kind === 'deferred',
})

const usage: SessionUsage = {
  startedAt: 0,
  context: {
    tokens: 46_000,
    window: 200_000,
    percent: 23,
    breakdown: {
      categories: [
        row('Free space', 121_000, 'free'),
        row('System prompt', 3_400),
        row('MCP server instructions', 666),
        row('MCP tools (deferred)', 9_000, 'deferred'),
        row('Messages', 28_500),
        row('Autocompact buffer', 33_000, 'buffer'),
      ],
      totalTokens: 46_000,
      maxTokens: 200_000,
      rawMaxTokens: 200_000,
      autocompactSource: 'auto',
      percentage: 23,
      gridRows: [],
      model: 'claude-opus-5-5',
      memoryFiles: [],
      mcpTools: [],
      agents: [],
      autoCompactThreshold: 167_000,
      isAutoCompactEnabled: true,
      apiUsage: null,
    },
  },
  rateLimits: [],
}

const FILE = '/tmp/claude-context-graph/session-1.json'
const LEGEND = {
  command: 'context-legend',
  args: '',
  origin: { kind: 'composer' },
  presentation: { isFullscreen: true, columns: 200 },
} as const

test('a context change writes the graph, and /context-legend flips its legend', async ($, on) => {
  const writes: { path: string; text: string }[] = []
  mock.store(on)
  on('session.usage', () => ({ value: usage }))
  on('session.id', () => ({ value: 'session-1' }))
  on('session.measure', (_, e) => ({ changed: e.changed }))
  on('fs.write', (_, e) => (writes.push(e), { value: undefined }))

  await $.session.measure({ ...usage, changed: ['cost'] })
  expect(writes).toEqual([])

  await $.session.measure({ ...usage, changed: ['context'] })
  expect(writes[0]?.path).toBe(FILE)
  expect(JSON.parse(writes[0]?.text ?? '')).toEqual({
    total: 46_000,
    max: 200_000,
    percent: 23,
    compactAt: 167_000,
    slices: [
      { name: 'system', tokens: 3_400, kind: 'used' },
      { name: 'mcp', tokens: 666, kind: 'used' },
      { name: 'messages', tokens: 28_500, kind: 'used' },
      { name: 'free', tokens: 121_000, kind: 'free' },
      { name: 'buffer', tokens: 33_000, kind: 'buffer' },
    ],
  })

  expect(await $.command.run(LEGEND)).toEqual({})
  expect(writes[1]).toEqual({ path: '/tmp/claude-context-graph/legend', text: 'on' })

  await $.command.run(LEGEND)
  expect(writes[2]).toEqual({ path: '/tmp/claude-context-graph/legend', text: 'off' })
  expect(writes.length).toBe(3)
})
