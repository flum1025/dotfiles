#!/bin/sh
# agent(claude など)だけを、ワークスペースごとに状態と会話の名前つきで一覧にして選ぶ。keys.command の popup の中で動かす。
#   j/k: 移動  g/G: 先頭/末尾  /: 検索  Enter: その agent のペインへ移動する  Esc/q: 閉じる  C-d/C-u: プレビューのスクロール
set -eu
PATH="$HOME/.local/share/mise/shims:$PATH"
herdr="${HERDR_BIN_PATH:-herdr}"

list=$({ "$herdr" workspace list; "$herdr" tab list; "$herdr" agent list; } | jq -rs '
  def c($rgb; $s): "\u001b[38;2;\($rgb)m\($s)\u001b[0m";
  def icon($s): {working: c("249;226;175"; "●"), blocked: c("243;139;168"; "●"), done: c("148;226;213"; "●"), idle: c("166;227;161"; "○")}[$s] // c("108;112;134"; "·");
  def pad($n): if length < $n then . + " " * ($n - length) else . end;
  .[0].result.workspaces as $ws | .[1].result.tabs as $tabs | .[2].result.agents as $agents |
  ($tabs | map({(.tab_id): .}) | add // {}) as $tab |
  ([$agents[] | $tab[.tab_id].label | length] | max // 0) as $w |
  $ws[] as $s |
  [$agents[] | select(.workspace_id == $s.workspace_id)] as $a |
  select($a | length > 0) |
  "\($s.workspace_id)\t\($s.label)",
  ($a | sort_by($tab[.tab_id].number) | to_entries[] | .value as $x |
    "\($x.pane_id)\t  \(if .key == ($a | length) - 1 then "└─" else "├─" end) \(icon($x.agent_status)) "
    + ($tab[$x.tab_id].label | pad($w))
    + "  " + c("108;112;134"; ($x.agent | pad(8)) + "  " + ($x.agent_status | pad(8)))
    + "  " + ($x.terminal_title_stripped // "")
    + (if $x.focused then " *" else "" end))
')
[ -n "$list" ] || { echo "agent はいません"; sleep 1; exit 0; }
cur=$(printf '%s\n' "$list" | awk -F '\t' '/ \*$/ { print NR; exit }')

keys='j,k,g,G,q,/'
sel=$(printf '%s\n' "$list" | fzf \
  --ansi --delimiter '\t' --with-nth 2 --layout reverse --no-sort --no-input --info hidden --gutter ' ' \
  --bind "load:pos(${cur:-2})" \
  --bind 'j:down,k:up,g:first,G:last,q:abort' \
  --preview "case {1} in *:p*) '$herdr' pane read {1} --source visible | sed -E 's/─{4,}/────/g' | awk '{ l[NR] = \$0 } NF { n = NR } END { for (i = 1; i <= n; i++) print l[i] }' ;; esac" \
  --preview-window 'right,60%,wrap,follow,border-left' \
  --bind 'ctrl-d:preview-half-page-down,ctrl-u:preview-half-page-up' \
  --bind "/:show-input+unbind($keys)" \
  --bind "esc:transform:[ \"\$FZF_INPUT_STATE\" = hidden ] && echo abort || echo 'hide-input+clear-query+rebind($keys)'" \
  ) || exit 0

id=${sel%%"	"*}
case $id in
  *:p*) "$herdr" agent focus "$id" >/dev/null ;;
  *) "$herdr" workspace focus "$id" >/dev/null ;;
esac
