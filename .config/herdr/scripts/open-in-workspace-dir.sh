#!/bin/sh
# ワークスペース名をディレクトリのパスとみなし、そこで新しいペイン・タブを開く(tmux のセッションの作業ディレクトリ相当)。
# 名前は ~/… と /… はそのまま、それ以外は $HOME からの相対パスとして扱う。ディレクトリが無ければ今のペインのディレクトリで開く。
#   usage: open-in-workspace-dir.sh right|down|tab
set -eu
PATH="$HOME/.local/share/mise/shims:$PATH"
herdr="${HERDR_BIN_PATH:-herdr}"
mode=$1
ws=$HERDR_ACTIVE_WORKSPACE_ID

label=$("$herdr" workspace get "$ws" | jq -r '.result.workspace.label // empty')
case $label in
  "") dir= ;;
  "~" | "~/"*) dir=$HOME${label#"~"} ;;
  /*) dir=$label ;;
  *) dir=$HOME/$label ;;
esac
[ -n "$dir" ] && [ -d "$dir" ] || dir=${HERDR_ACTIVE_PANE_CWD:-}

set --
[ -n "$dir" ] && set -- --cwd "$dir"

case $mode in
  right | down) "$herdr" pane split "$HERDR_ACTIVE_PANE_ID" --direction "$mode" "$@" --focus >/dev/null ;;
  tab) "$herdr" tab create --workspace "$ws" "$@" --focus >/dev/null ;;
  *) echo "usage: $0 right|down|tab" >&2; exit 2 ;;
esac
