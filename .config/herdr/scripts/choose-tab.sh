#!/bin/sh
# tmux の choose-tree(prefix + w)のように、ワークスペースとタブだけを一覧にして選ぶ。keys.command の popup の中で動かす。
# herdr の Go to はペインごとに 1 行出すので、タブ単位で選びたいときはこちらを使う。
#   j/k: 移動  g/G: 先頭/末尾  /: 検索  Enter: 移動する  Esc/q: 閉じる
set -eu
PATH="$HOME/.local/share/mise/shims:$PATH"
herdr="${HERDR_BIN_PATH:-herdr}"

list=$({ "$herdr" workspace list; "$herdr" tab list; "$herdr" agent list; } | jq -rs '
  def c($rgb; $s): "\u001b[38;2;\($rgb)m\($s)\u001b[0m";
  def icon($s): {working: c("249;226;175"; "●"), blocked: c("243;139;168"; "●"), done: c("148;226;213"; "●"), idle: c("166;227;161"; "○")}[$s] // c("108;112;134"; "·");
  def pad($n): if length < $n then . + " " * ($n - length) else . end;
  .[0].result.workspaces as $ws | .[1].result.tabs as $tabs | .[2].result.agents as $agents |
  ($ws[] | select(.focused) | .active_tab_id) as $cur |
  ([$tabs[] | "\(.number): \(.label)" | length] | max // 0) as $lw |
  $ws[] as $w |
  [$tabs[] | select(.workspace_id == $w.workspace_id)] as $t |
  "\($w.workspace_id)\t\($w.label)  (\($t | length) tabs)",
  ($t | to_entries[] | .value as $x |
    ([$agents[] | select(.tab_id == $x.tab_id) | .agent] | unique | join(",")) as $kind |
    "\($x.tab_id)\t  \(if .key == ($t | length) - 1 then "└─" else "├─" end) \(icon($x.agent_status)) "
    + ("\($x.number): \($x.label)" | pad($lw))
    + (if $kind == "" then "" else "  " + c("108;112;134"; ($kind | pad(8)) + "  " + $x.agent_status) end)
    + (if $x.tab_id == $cur then " *" else "" end))
')
cur=$(printf '%s\n' "$list" | awk -F '\t' '/ \*$/ { print NR; exit }')

keys='j,k,g,G,q,/'
sel=$(printf '%s\n' "$list" | fzf \
  --ansi --delimiter '\t' --with-nth 2 --layout reverse --no-sort --no-input --info hidden --gutter ' ' \
  --bind "load:pos(${cur:-1})" \
  --bind 'j:down,k:up,g:first,G:last,q:abort' \
  --bind "/:show-input+unbind($keys)" \
  --bind "esc:transform:[ \"\$FZF_INPUT_STATE\" = hidden ] && echo abort || echo 'hide-input+clear-query+rebind($keys)'" \
  ) || exit 0

id=${sel%%"	"*}
case $id in
  *:t*) "$herdr" tab focus "$id" >/dev/null ;;
  *) "$herdr" workspace focus "$id" >/dev/null ;;
esac
