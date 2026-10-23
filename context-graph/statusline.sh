#!/bin/bash
# Prints the context-graph rows for a Claude Code status line: a spacer, the /context bar with its fill pill,
# and the legend while /context-legend has it on. Pipe the status line's stdin JSON in, after printing your own line.
export LC_ALL=en_US.UTF-8
input=$(cat)
graph="/tmp/claude-context-graph/$(jq -r '.session_id' <<< "$input").json"
[ -f "$graph" ] || exit 0

E=$'\033'
RED='224;108;117' ORANGE='209;154;102' YELLOW='229;192;123'
GREEN='152;195;121' BLUE='97;175;239' PURPLE='198;120;221' CYAN='86;182;194'
RAINBOW=("$RED" "$ORANGE" "$YELLOW" "$GREEN" "$CYAN" "$BLUE" "$PURPLE")
FREE='62;68;82' BUFFER='44;49;58' HATCH='92;99;112'
LCAP=$'\xee\x82\xb6' RCAP=$'\xee\x82\xb4'

out=""
cap() { out+="$E[38;2;${1}m$2$E[0m"; }
seg() { out+="$E[1;38;2;33;37;43;48;2;${1}m$2$E[0m"; }

K='def k: if . >= 1e6 then "\(. / 1e5 | round / 10)M" elif . >= 1e3 then "\(. / 1e2 | round / 10)k" else "\(.)" end;'
read -r pct total max compact < <(jq -r "$K"'"\(.percent | round) \(.total | k) \(.max | k) \(.compactAt | if . then k else "-" end)"' "$graph")
pill=" $total/$max $pct% "
# Claude Code passes the terminal width as COLUMNS; 4 leaves room for its side padding
w=$(( ${COLUMNS:-0} - 9 - ${#pill} ))
[ "$w" -lt 10 ] && w=10
key="" i=0
while read -r kind cells tokens name; do
  case $kind in
    used) color=${RAINBOW[i++ % 7]} ;;
    free) color=$FREE ;;
    buffer) color=$BUFFER ;;
  esac
  [ -z "$out" ] && cap "$color" "$LCAP"
  bar=$(printf '%*s' "$cells" '')
  if [ "$kind" = buffer ]; then out+="$E[38;2;${HATCH};48;2;${BUFFER}m${bar// /╱}$E[0m"
  else out+="$E[48;2;${color}m$bar$E[0m"; key+="$E[38;2;${color}m●$E[0m $name $E[1m$tokens$E[0m  "; fi
done < <(jq -r --argjson w "$w" "$K"'.max as $max
  | [.slices[] | .cells = if .kind == "free" then 0 else ([(.tokens / $max * $w | round), (if .kind == "used" then 1 else 0 end)] | max) end] as $s
  | ([$w - ([$s[].cells] | add), 0] | max) as $free
  | $s[] | "\(.kind) \(if .kind == "free" then $free else .cells end) \(.tokens | k) \(.name)"' "$graph")
cap "$color" "$RCAP"
tone=$GREEN; [ "$pct" -ge 60 ] && tone=$YELLOW; [ "$pct" -ge 80 ] && tone=$RED
out+=" "
cap "$tone" "$LCAP"
seg "$tone" "$pill"
cap "$tone" "$RCAP"
# U+2800 (braille blank) keeps the spacer row: Claude Code drops whitespace-only lines
printf '\n\xe2\xa0\x80\n%s' "$out"
[ "$compact" != - ] && key+="$E[38;2;${HATCH}m╱$E[0m $E[2mcompact at $compact$E[0m"
if [ "$(cat /tmp/claude-context-graph/legend 2>/dev/null)" = on ]; then printf '\n%s' "$key"; fi
