# Shared setup helpers for tmux-tea bats tests.

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEA_SCRIPT="$REPO_ROOT/bin/tea.sh"

setup_mock_bin() {
    TEST_TMPDIR="$(mktemp -d)"
    MOCK_BIN="$TEST_TMPDIR/bin"
    mkdir -p "$MOCK_BIN"
    ORIG_PATH="$PATH"
    export PATH="$MOCK_BIN:$ORIG_PATH"
    unset FZF_DEFAULT_OPTS FZF_DEFAULT_OPTS_FILE TMUX FZF_TMUX_OPTS
}

teardown_mock_bin() {
    export PATH="$ORIG_PATH"
    if [[ -n "${TEST_TMPDIR:-}" && -d "$TEST_TMPDIR" ]]; then
        rm -rf "$TEST_TMPDIR"
    fi
}

install_mock_cmd() {
    local name="$1"
    shift
    local body="$1"
    cat >"$MOCK_BIN/$name" <<EOF
#!/usr/bin/env bash
$body
EOF
    chmod +x "$MOCK_BIN/$name"
}

install_mock_tmux() {
    local body="${1:-}"
    install_mock_cmd tmux "
case \"\$1\" in
    list-sessions) exit 1 ;;
    show-options|show-option) exit 0 ;;
    new-session|kill-session) exit 0 ;;
    *)
        ${body:-exit 0}
        ;;
esac
"
}

install_mock_fzf() {
    local version="$1"
    local log_file="${2:-}"
    install_mock_cmd fzf "
if [[ \"\${1:-}\" == \"--version\" ]]; then
    echo '$version'
    exit 0
fi
if [[ -n '$log_file' ]]; then
    printf 'fzf\n' >'$log_file'
    printf '%s\n' \"\$@\" >>'$log_file'
fi
exit 0
"
}

install_mock_fzf_tmux() {
    local log_file="$1"
    install_mock_cmd fzf-tmux "
printf 'fzf-tmux\n' >'$log_file'
printf '%s\n' \"\$@\" >>'$log_file'
exit 0
"
}

source_tea() {
    # shellcheck source=../bin/tea.sh
    source "$TEA_SCRIPT"
}

run_secondary_preview() {
    local prompt="$1"
    local item="$2"
    local cmd="${secondary_preview_cmd% \{\}}"
    FZF_PROMPT="$prompt" eval "$cmd $(printf '%q' "$item")"
}

resolve_click_footer() {
    local word="$1"
    FZF_CLICK_FOOTER_WORD="$word" bash -c "$click_footer_cmd"
}
