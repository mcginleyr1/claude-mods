#!/bin/bash
# Claude Code status line in the style of a starship onedark powerline prompt.
export LC_ALL=en_US.UTF-8
input=$(cat)
cwd=$(jq -r '.workspace.current_dir // .cwd' <<< "$input")
# git reports the repo root with symlinks resolved (/tmp is /private/tmp on macOS), so compare against the same
cwd=$(cd "$cwd" 2>/dev/null && pwd -P || echo "$cwd")
model=$(jq -r '.model.display_name // empty' <<< "$input")
used=$(jq -r '.context_window.used_percentage // empty' <<< "$input")

E=$'\033'
RED='224;108;117' ORANGE='209;154;102' YELLOW='229;192;123'
GREEN='152;195;121' BLUE='97;175;239' PURPLE='198;120;221' CYAN='86;182;194'
LCAP=$'\xee\x82\xb6' ARROW=$'\xee\x82\xb0' RCAP=$'\xee\x82\xb4'
MACOS=$'\xf3\xb0\x80\xb5' GCLOUD=$'\xf3\xb1\x87\xb6' K8S=$'\xee\xa0\x9d' DROP=$'\xf0\x9f\x92\xa7'

out=""
cap() { out+="$E[38;2;${1}m$2$E[0m"; }
sep() { out+="$E[38;2;${1};48;2;${2}m$ARROW$E[0m"; }
seg() { out+="$E[1;38;2;33;37;43;48;2;${1}m$2$E[0m"; }
has() { local p; for p in "$@"; do compgen -G "$cwd/$p" >/dev/null && return 0; done; return 1; }
width() { local s; s=$(sed "s/$E\[[0-9;]*m//g" <<< "$1"); echo "${#s}"; }

# directory: truncate_to_repo, home contraction, substitutions, then last 3 components
top=$(git --no-optional-locks -C "$cwd" rev-parse --show-toplevel 2>/dev/null)
if [ -n "$top" ] && [ "$top" != "$HOME" ]; then dir=${top##*/}${cwd#"$top"}; else dir=${cwd/#$HOME/\~}; fi
dir=$(sed -e $'s|Documents|\xf3\xb0\x88\x99 |g' -e $'s|Downloads|\xef\x80\x99 |g' -e $'s|Music|\xf3\xb0\x9d\x9a |g' \
  -e $'s|Pictures|\xef\x80\xbe |g' -e $'s|Developer|\xf3\xb0\xb2\x8b |g' <<< "$dir")
IFS=/ read -ra p <<< "$dir"
n=${#p[@]}
[ "$n" -gt 3 ] && dir="…/${p[n-3]}/${p[n-2]}/${p[n-1]}"

# custom.jj: starship hides the module when the command fails (e.g. outside a jj repo)
jj=$(cd "$cwd" 2>/dev/null && starship-jj --ignore-working-copy starship prompt 2>/dev/null) || jj=""

# languages: starship's default detection, symbol only (version lookups are too slow per render)
lang=""
has '*.c' '*.h' && lang+=$' \xee\x98\x9e  '
has Cargo.toml '*.rs' && lang+=$' \xee\x9e\xa8 '
has go.mod go.sum go.work glide.yaml Gopkg.yml Gopkg.lock .go-version Godeps '*.go' && lang+=$' \xee\x98\xa7 '
has package.json .node-version .nvmrc node_modules '*.js' '*.mjs' '*.cjs' '*.ts' '*.mts' '*.cts' && lang+=$' \xee\x9c\x98 '
has mix.exs && lang+="$DROP "
has composer.json .php-version '*.php' && lang+=$' \xee\x98\x88 '
has pom.xml build.gradle.kts build.sbt .java-version deps.edn project.clj build.boot .sdkmanrc \
  '*.java' '*.class' '*.jar' '*.gradle' '*.clj' '*.cljc' && lang+=$' \xee\x89\x96  '
has '*.kt' '*.kts' && lang+=$' \xee\x98\xb4 '
has stack.yaml cabal.project '*.hs' '*.cabal' '*.hs-boot' && lang+=$' \xee\x98\x9f '
has requirements.txt .python-version pyproject.toml Pipfile tox.ini setup.py __init__.py '*.py' '*.ipynb' && lang+=$' \xee\x98\x86 '

cap "$RED" "$LCAP"
seg "$RED" "$MACOS $(whoami) "
sep "$RED" "$ORANGE"
seg "$ORANGE" " $dir "
sep "$ORANGE" "$YELLOW"
out+=$jj
sep "$YELLOW" "$GREEN"
seg "$GREEN" "$lang"
cap "$GREEN" "$RCAP"
out+=" "
cap "$CYAN" "$LCAP"
seg "$CYAN" "$model${used:+ ctx $(printf '%.0f' "$used")%} "
cap "$CYAN" "$RCAP"

# plan usage (what /usage shows): one pill per limit window, toned by how full it is, with time to reset
now=$(date +%s)
while read -r kind pct resets; do
  p=$(printf '%.0f' "$pct") s=$(( resets - now ))
  if [ "$s" -ge 86400 ]; then eta="$((s / 86400))d$((s % 86400 / 3600))h"
  elif [ "$s" -ge 3600 ]; then eta="$((s / 3600))h$((s % 3600 / 60))m"
  else eta="$((s / 60))m"; fi
  tone=$GREEN; [ "$p" -ge 80 ] && tone=$YELLOW; [ "$p" -ge 95 ] && tone=$RED
  out+=" "
  cap "$tone" "$LCAP"
  seg "$tone" "$kind $p% ↻$eta "
  cap "$tone" "$RCAP"
done < <(jq -r '.rate_limits // {} | to_entries[]
  | "\({five_hour: "5h", seven_day: "7d", spend_limit: "spend"}[.key] // .key) \(.value.used_percentage) \(.value.resets_at | floor)"' <<< "$input")
left=$out

# gcloud + kubernetes, right-aligned like starship's $fill; a Tailscale context shows its host name alone
cfg=$(cat "$HOME/.config/gcloud/active_config" 2>/dev/null)
proj=$(sed -n 's/^project *= *//p' "$HOME/.config/gcloud/configurations/config_${cfg:-default}" 2>/dev/null | head -1)
ctx=$(sed -n 's/^current-context: *//p' "$HOME/.kube/config" 2>/dev/null | sed -E 's/\.[^.]+\.ts\.net$//')
out=""
cap "$BLUE" "$LCAP"
seg "$BLUE" "${proj:+$GCLOUD $proj }"
sep "$BLUE" "$PURPLE"
seg "$PURPLE" "${ctx:+ $K8S $ctx }"
cap "$PURPLE" "$RCAP"
right=$out

# Claude Code passes the terminal width as COLUMNS; 4 leaves room for its side padding
fill=$(( ${COLUMNS:-0} - 4 - $(width "$left") - $(width "$right") ))
[[ $lang == *$DROP* ]] && fill=$((fill - 1))
[ "$fill" -lt 1 ] && fill=1
printf '%s%*s%s' "$left" "$fill" "" "$right"

# context graph rows from the context-graph mod beside this folder
bash "${BASH_SOURCE%/*}/../context-graph/statusline.sh" <<< "$input"
