# claude-mods

Mods for [Claude Code](https://claude.com/claude-code).

## context-graph

A powerline-style graph of the context window under your status line, split the way `/context` splits it
(system prompt, tools, MCP, agents, memory, skills, messages, free space, autocompact buffer), with a pill
showing `used/window percent` that turns yellow at 60% and red at 80%. A legend row with each category's
tokens and the compaction threshold shows or hides with `/context-legend`, or a key you bind to it.

```
◖████▌▌▌██████░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░╱╱╱◗ ◖ 198.8k/1M 20% ◗
● system 4.2k  ● tools 28.8k  ● mcp 666  ● skills 9.9k  ● messages 151.6k  ● free 768.2k  ╱ compact at 967k
```

### Install

At the prompt of a terminal session:

```
/plugin install context-graph --marketplace mcginleyr1/claude-mods
```

Answer `y` to add the marketplace, then pick a scope (user scope loads it in every session).

From a shell:

```
claude plugin install context-graph --marketplace mcginleyr1/claude-mods
```

In the desktop app, where `/plugin` does not run: click + next to the prompt box, then Plugins, Add marketplace
with `mcginleyr1/claude-mods`, then Add plugin.

### Draw it in your status line

The mod only writes the breakdown, to `/tmp/claude-context-graph/<session_id>.json`; `context-graph/statusline.sh`
draws it. Clone this repo (or copy that script), and at the end of your status line script pipe the status
line's JSON into it:

```bash
input=$(cat)
# ... print your own status line ...
bash /path/to/claude-mods/context-graph/statusline.sh <<< "$input"
```

It needs `jq`, a truecolor terminal and a [Nerd Font](https://www.nerdfonts.com) for the rounded caps.

### Toggle the legend with a key

Bind the mod's command in `~/.claude/keybindings.json`:

```json
{
  "bindings": [
    { "context": "Chat", "bindings": { "ctrl+x l": "command:context-legend" } }
  ]
}
```

The status line only redraws on events such as a new message, so give it a timer in `~/.claude/settings.json`
for the toggle to show within a second:

```json
"statusLine": { "type": "command", "command": "bash /path/to/your-statusline.sh", "refreshInterval": 1 }
```
