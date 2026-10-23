import type { EngineInterface, Register } from 'claude-code'

const SHORT: Record<string, string> = {
  'system prompt': 'system',
  'system tools': 'tools',
  'mcp server instructions': 'mcp',
  'custom agents': 'agents',
  'memory files': 'memory',
  'free space': 'free',
  'autocompact buffer': 'buffer',
}
const RANK = { used: 0, free: 1, buffer: 2 }
// ../statusline.sh draws these in the status line: the graph keyed by session_id, the legend flag shared
const DIR = '/tmp/claude-context-graph'

const writeLegend = async ($: EngineInterface, isShown: boolean) => {
  await $.store.set('legend', isShown)
  await $.fs.write(`${DIR}/legend`, isShown ? 'on' : 'off')
}

const refresh = async ($: EngineInterface) => {
  const [usage, id] = await Promise.all([$.session.usage({ breakdown: 'summary' }), $.session.id()])
  const b = usage.context.breakdown
  if (b === undefined) return
  await $.fs.write(
    `${DIR}/${id}.json`,
    JSON.stringify({
      total: b.totalTokens,
      max: b.rawMaxTokens,
      percent: b.percentage,
      compactAt: b.autoCompactThreshold,
      slices: b.categories
        .filter(c => c.kind !== 'deferred' && c.tokens > 0)
        .map(c => ({
          name: SHORT[c.name.toLowerCase()] ?? c.name.toLowerCase(),
          tokens: c.tokens,
          kind: c.kind as keyof typeof RANK,
        }))
        .sort((x, y) => RANK[x.kind] - RANK[y.kind]),
    }),
  )
}

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    await $.command.register({
      name: 'context-legend',
      description: 'Show or hide the context graph legend in the status line',
    })
    await Promise.all([writeLegend($, (await $.store.get('legend')) === true), refresh($)])

    return next(e)
  })

  on('session.measure', async ($, e, next) => {
    if (e.changed.includes('context')) await refresh($)

    return next(e)
  })

  on('command.run', { command: 'context-legend' }, async $ => {
    await writeLegend($, (await $.store.get('legend')) !== true)

    return {}
  })
}
