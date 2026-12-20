#!/usr/bin/env bash
set -e

# Run the picker without a tmux server or interactive fzf.
unset TMUX
tmux() {
    case "$1" in
    show-options) echo '@tea-agent-patterns local-bot' ;;
    list-panes)
        cat <<'PANES'
11 work:0.0 rovo /projects/demo
10 work:0.1 rovodev /projects/demo
9 work:0.2 atlassian_cli_rovodev /projects/demo
8 work:0.3 atlassian_cli_r /projects/demo
7 work:0.4 claude /projects/demo
6 work:0.5 codex /projects/demo
5 work:0.6 local-bot /projects/demo
4 rovo:0.0 bash /projects/rovo
3 work:0.7 atlassian_cli_runner /projects/demo
2 work:0.8 acli /projects/demo
1 work:0.9 rovo-helper /projects/demo
PANES
        ;;
    esac
}

# Capture the input without selecting a pane.
fzf() { cat >&2; }

results=$(source "$(dirname "$0")/../bin/tea.sh" -a 2>&1)
diff -u - <(printf '%s\n' "$results") <<'EXPECTED'
work:0.0 - rovo (projects/demo)
work:0.1 - rovodev (projects/demo)
work:0.2 - atlassian_cli_rovodev (projects/demo)
work:0.3 - atlassian_cli_r (projects/demo)
work:0.4 - claude (projects/demo)
work:0.5 - codex (projects/demo)
work:0.6 - local-bot (projects/demo)
EXPECTED
