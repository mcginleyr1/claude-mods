#!/bin/bash
# Redraws the README images from the real scripts, run in a sandbox with placeholder names and sample usage.
# Needs jq, jj, uv and JetBrains Mono Nerd Font (FONTS names its folder); macOS's Menlo fills in missing glyphs.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
repo=$(dirname "$here")
fonts=${FONTS:-$HOME/Library/Fonts/JetBrainsMono}
graphs=/tmp/claude-context-graph
demo=$(mktemp -d)

mkdir -p "$graphs" "$demo/bin" "$demo/home/.config/gcloud/configurations" "$demo/home/.kube" \
  "$demo/home/.config/starship-jj" "$demo/home/develop/my-app"
printf 'default' > "$demo/home/.config/gcloud/active_config"
printf '[core]\nproject = my-project\n' > "$demo/home/.config/gcloud/configurations/config_default"
printf 'current-context: my-cluster\n' > "$demo/home/.kube/config"
cp "$HOME/.config/starship-jj/starship-jj.toml" "$demo/home/.config/starship-jj/" 2>/dev/null || true
printf '#!/bin/sh\necho dev\n' > "$demo/bin/whoami"
chmod +x "$demo/bin/whoami"
touch "$demo/home/develop/my-app/Cargo.toml" "$demo/home/develop/my-app/package.json"
printf '[user]\nname = "dev"\nemail = "dev@example.com"\n[signing]\nbehavior = "drop"\n' > "$demo/jj.toml"
export JJ_CONFIG=$demo/jj.toml
(cd "$demo/home/develop/my-app" && jj git init --quiet && jj desc --quiet -m "Add login flow")

now=$(date +%s)
jq -n --arg cwd "$demo/home/develop/my-app" --argjson five $((now + 3 * 3600 + 35 * 60 + 30)) --argjson week $((now + 2 * 86400 + 6 * 3600 + 30)) '{
  session_id: "readme-demo", cwd: $cwd, workspace: {current_dir: $cwd}, model: {display_name: "Opus 5.5"},
  context_window: {used_percentage: 34},
  rate_limits: {five_hour: {used_percentage: 23, resets_at: $five}, seven_day: {used_percentage: 82, resets_at: $week}}
}' > "$demo/input.json"
cat > "$graphs/readme-demo.json" <<'JSON'
{"total":340000,"max":1000000,"percent":34,"compactAt":967000,"slices":[
 {"name":"system","tokens":4200,"kind":"used"},{"name":"tools","tokens":28800,"kind":"used"},
 {"name":"mcp","tokens":2100,"kind":"used"},{"name":"agents","tokens":1300,"kind":"used"},
 {"name":"memory","tokens":2400,"kind":"used"},{"name":"skills","tokens":9900,"kind":"used"},
 {"name":"messages","tokens":291300,"kind":"used"},{"name":"free","tokens":627000,"kind":"free"},
 {"name":"buffer","tokens":33000,"kind":"buffer"}]}
JSON
legend=$(cat "$graphs/legend" 2>/dev/null || echo off)
trap 'printf %s "$legend" > "$graphs/legend"; rm -rf "$graphs/readme-demo.json" "$demo"' EXIT
printf on > "$graphs/legend"

HOME=$demo/home PATH=$demo/bin:$PATH COLUMNS=140 bash "$repo/starship-statusline/statusline.sh" < "$demo/input.json" > "$demo/starship-statusline.ans"
COLUMNS=140 bash "$repo/context-graph/statusline.sh" < "$demo/input.json" | tail -n +3 > "$demo/context-graph.ans"
for name in starship-statusline context-graph; do
  uv run --quiet --with fonttools python "$here/render.py" "$fonts/JetBrainsMonoNerdFontMono-Regular.ttf" \
    "$fonts/JetBrainsMonoNerdFontMono-Bold.ttf" /System/Library/Fonts/Menlo.ttc < "$demo/$name.ans" > "$here/$name.svg"
done
