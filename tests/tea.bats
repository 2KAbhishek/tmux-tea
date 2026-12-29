#!/usr/bin/env bats

load test_helper

setup() {
    setup_mock_bin
    install_mock_tmux
    install_mock_fzf "0.77.0 (abc123)"
    install_mock_cmd zoxide 'exit 0'
    install_mock_cmd fd 'exit 0'
}

teardown() {
    teardown_mock_bin
}

@test "translate_fzf_tmux_opts handles -p, dimensions, and empty default" {
    source_tea
    [ "$(translate_fzf_tmux_opts "-p 90%")" = "center,90%" ]
    [ "$(translate_fzf_tmux_opts "-p 80%,70%")" = "center,80%,70%" ]
    [ "$(translate_fzf_tmux_opts "")" = "center,90%" ]
}

@test "detect_fzf_version parses release strings and falls back when missing" {
    source_tea
    [ "$(detect_fzf_version)" = "0.77.0" ]

    install_mock_fzf "0.62.1 (debian)"
    [ "$(detect_fzf_version)" = "0.62.1" ]

    rm -f "$MOCK_BIN/fzf"
    PATH="$MOCK_BIN" run detect_fzf_version
    [ "$status" -eq 0 ]
    [ "$output" = "0.0.0" ]
}

@test "fzf_at_least compares semver numerically including octal-like digits" {
    source_tea
    fzf_version="0.77.0"
    fzf_at_least 0.77.0
    fzf_at_least 0.76.9
    ! fzf_at_least 0.78.0

    fzf_version="0.09.0"
    fzf_at_least 0.8.9
    ! fzf_at_least 0.10.0
}

@test "fzf_has_custom_color checks FZF_DEFAULT_OPTS and FZF_DEFAULT_OPTS_FILE" {
    source_tea
    ! fzf_has_custom_color

    FZF_DEFAULT_OPTS="--layout=reverse --color=light"
    fzf_has_custom_color

    unset FZF_DEFAULT_OPTS
    local opts_file="$TEST_TMPDIR/fzf_opts"
    printf '%s\n' "--color=dark" >"$opts_file"
    FZF_DEFAULT_OPTS_FILE="$opts_file"
    fzf_has_custom_color

    printf '%s\n' "--height=40%" >"$opts_file"
    ! fzf_has_custom_color
}

@test "build_mode_bind switches between atomic 0.77+ and classic <0.77 actions" {
    source_tea

    has_fzf_077=true
    run build_mode_bind "ctrl-g" "git> " "git_cmd" "prev_cmd" "right,60%"
    [ "$status" -eq 0 ]
    [[ "$output" == "ctrl-g:change-prompt(git> )+reload-sync(git_cmd)+change-query()+change-preview(prev_cmd)+change-preview-window(right,60%)+wait+first+refresh-preview2" ]]

    has_fzf_077=false
    run build_mode_bind "ctrl-g" "git> " "git_cmd" "prev_cmd" "right,60%"
    [ "$status" -eq 0 ]
    [[ "$output" == "ctrl-g:change-prompt(git> )+reload(git_cmd)+change-preview(prev_cmd)+change-preview-window(right,60%)" ]]
}

@test "click-footer resolves shortcuts and icons with serverless filtering" {
    source_tea
    # In setup(), tmux list-sessions fails so run_type is serverless
    [ "$run_type" = "serverless" ]
    [ "$(resolve_click_footer '^g')" = "trigger(ctrl-g)" ]
    [ "$(resolve_click_footer '')" = "trigger(ctrl-j)" ]
    [ "$(resolve_click_footer '^x')" = "trigger(ctrl-x)" ]
    [ -z "$(resolve_click_footer '^s')" ]
    [ -z "$(resolve_click_footer '^a')" ]

    # With tmux server running, tmux target shortcuts are enabled
    install_mock_cmd tmux '
case "$1" in
    list-sessions) exit 0 ;;
    show-options|show-option) exit 0 ;;
    *) exit 0 ;;
esac
'
    run bash -c "source '$TEA_SCRIPT'; FZF_CLICK_FOOTER_WORD='^a' bash -c \"\$click_footer_cmd\""
    [ "$status" -eq 0 ]
    [ "$output" = "trigger(ctrl-a)" ]
    run bash -c "source '$TEA_SCRIPT'; FZF_CLICK_FOOTER_WORD='' bash -c \"\$click_footer_cmd\""
    [ "$status" -eq 0 ]
    [ "$output" = "trigger(ctrl-s)" ]
}

@test "secondary_preview_cmd handles empty item, git repo, and non-git dir" {
    source_tea

    run run_secondary_preview '  ' ''
    [ "$status" -eq 0 ]
    [ -z "$output" ]

    local repo="$TEST_TMPDIR/myrepo"
    mkdir -p "$repo"
    git -C "$repo" init -q
    git -C "$repo" config user.email "test@example.com"
    git -C "$repo" config user.name "Test"
    echo "hello" >"$repo/README.md"
    git -C "$repo" add README.md
    git -C "$repo" commit -q -m "initial commit"
    echo "dirty" >>"$repo/README.md"

    run run_secondary_preview '  ' "$repo"
    [ "$status" -eq 0 ]
    [[ "$output" == *"README.md"* ]]
    [[ "$output" == *"initial commit"* ]]

    local plain="$TEST_TMPDIR/plain"
    mkdir -p "$plain/subdir"
    touch "$plain/a.txt" "$plain/b.txt"

    run run_secondary_preview '  ' "$plain"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Directory: $plain"* ]]
    [[ "$output" == *"Files: 2  Dirs: 1"* ]]
}

@test "get_agent_results matches default agent patterns case-insensitively on command field" {
    install_mock_cmd tmux '
case "$1" in
    list-sessions) exit 1 ;;
    show-options|show-option) exit 0 ;;
    list-panes)
        cat <<PANES
300 work:1.0 Claude /home/user/proj/app
250 work:1.1 vim /home/user/proj/app
200 work:1.2 codex /home/user/proj/api
150 work:1.3 zsh /home/user/proj/docs
100 work:1.4 amp /home/user/proj/cli
PANES
        ;;
    *) exit 0 ;;
esac
'
    source_tea

    run get_agent_results
    [ "$status" -eq 0 ]
    [[ "$output" == *"work:1.0 - Claude"* ]]
    [[ "$output" == *"work:1.2 - codex"* ]]
    [[ "$output" == *"work:1.4 - amp"* ]]
    [[ "$output" != *"work:1.1 - vim"* ]]
    [[ "$output" != *"work:1.3 - zsh"* ]]
}

@test "tea.sh enables modern flags on fzf 0.77+" {
    local log_file="$TEST_TMPDIR/fzf_077.log"
    install_mock_cmd tmux '
case "$1" in
    list-sessions) exit 0 ;;
    show-options|show-option) exit 0 ;;
    *) exit 0 ;;
esac
'
    install_mock_fzf "0.77.0" "$log_file"

    TMUX="fake_tmux_socket" run bash "$TEA_SCRIPT" -a
    [ "$status" -eq 0 ]

    local invoked
    invoked="$(cat "$log_file")"
    [[ "$invoked" == fzf$'\n'* ]]
    [[ "$invoked" == *"--popup=center,90%"* ]]
    [[ "$invoked" == *"--preview2"* ]]
    [[ "$invoked" == *"ctrl-v:toggle-preview2"* ]]
    [[ "$invoked" == *"ctrl-r:refresh-preview+refresh-preview2"* ]]
    [[ "$invoked" == *"every(2):refresh-preview"* ]]
    [[ "$invoked" == *"--footer"* ]]
    [[ "$invoked" == *"--footer-border=inline"* ]]
    [[ "$invoked" == *"click-footer:transform("* ]]
    [[ "$invoked" == *"bg-transform-preview-label"* ]]
    [[ "$invoked" == *"bg-transform-preview2-label"* ]]
    [[ "$invoked" == *"--track"* ]]
    [[ "$invoked" == *"--id-nth=1"* ]]
    [[ "$invoked" == *"--accept-nth=.."* ]]
    [[ "$invoked" == *"--ghost="* ]]
    [[ "$invoked" == *"--highlight-line"* ]]
    [[ "$invoked" == *"--color=hl:reverse,hl+:bold:reverse,selected-hl:reverse"* ]]
    [[ "$invoked" == *"reload-sync("* ]]
    [[ "$invoked" != *$'\n--header\n'* ]]
}

@test "tea.sh falls back cleanly to fzf-tmux and classic flags on fzf <0.77" {
    local log_file="$TEST_TMPDIR/fzf_old.log"
    install_mock_cmd tmux '
case "$1" in
    list-sessions) exit 0 ;;
    show-options|show-option) exit 0 ;;
    *) exit 0 ;;
esac
'
    install_mock_fzf "0.70.0" "$log_file"
    install_mock_fzf_tmux "$log_file"

    TMUX="fake_tmux_socket" run bash "$TEA_SCRIPT" -a
    [ "$status" -eq 0 ]

    local invoked
    invoked="$(cat "$log_file")"
    [[ "$invoked" == fzf-tmux$'\n'* ]]
    [[ "$invoked" == *"--header"* ]]
    [[ "$invoked" == *"--color=hl:reverse,hl+:bold:reverse"* ]]
    [[ "$invoked" == *"--preview"* ]]
    [[ "$invoked" != *"--popup="* ]]
    [[ "$invoked" != *"--preview2"* ]]
    [[ "$invoked" != *"--footer"* ]]
    [[ "$invoked" != *"--track"* ]]
    [[ "$invoked" != *"--ghost="* ]]
    [[ "$invoked" != *"--highlight-line"* ]]
    [[ "$invoked" != *"every(2):refresh-preview"* ]]
    [[ "$invoked" != *"reload-sync("* ]]
    [[ "$invoked" != *"ctrl-v:"* ]]
    [[ "$invoked" != *"ctrl-r:"* ]]
}
