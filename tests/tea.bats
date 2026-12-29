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

get_arg_value() {
    local file="$1"
    local flag="$2"
    local prev=""
    local line
    while IFS= read -r line; do
        if [[ "$prev" == "$flag" ]]; then
            printf '%s\n' "$line"
            return 0
        fi
        prev="$line"
    done <"$file"
    return 1
}

@test "validate_directory_arg handles existing dirs, zoxide matches, and missing paths" {
    local existing="$TEST_TMPDIR/existing_dir"
    local zoxide_log="$TEST_TMPDIR/zoxide.log"
    mkdir -p "$existing"

    install_mock_cmd zoxide "
printf '%s\n' \"\$*\" >>'$zoxide_log'
if [[ \"\${1:-}\" == \"query\" && \"\${2:-}\" == \"myproj\" ]]; then
    echo '/mock/path/myproj'
    exit 0
fi
exit 1
"
    source_tea

    run validate_directory_arg "$existing"
    [ "$status" -eq 0 ]
    [ "$output" = "$existing" ]

    run validate_directory_arg "myproj"
    [ "$status" -eq 0 ]
    [ "$output" = "/mock/path/myproj" ]
    grep -Fxq "query myproj" "$zoxide_log"

    local err_file="$TEST_TMPDIR/validate.err"
    run bash -c "source '$TEA_SCRIPT'; validate_directory_arg 'missing_dir' >/dev/null 2>'$err_file'"
    [ "$status" -ne 0 ]
    [ "$(cat "$err_file")" = "No directory found for: missing_dir" ]
}

@test "process_single_session expands ~/ prefix to \$HOME/ before creating session" {
    source_tea
    create_and_attach_session() {
        printf 'CALLED:%s\n' "$1"
    }

    run process_single_session "~/Projects/demo"
    [ "$status" -eq 0 ]
    [ "$output" = "CALLED:$HOME/Projects/demo" ]

    run process_single_session "/abs/path/demo"
    [ "$status" -eq 0 ]
    [ "$output" = "CALLED:/abs/path/demo" ]

    run process_single_session "existing_session"
    [ "$status" -eq 0 ]
    [ "$output" = "CALLED:existing_session" ]

    run process_single_session "~/nested/~/dir"
    [ "$status" -eq 0 ]
    [ "$output" = "CALLED:$HOME/nested/~/dir" ]
}

@test "create_and_attach_session sanitizes names for basename and full-path styles" {
    local tmux_log="$TEST_TMPDIR/tmux.log"
    local zoxide_log="$TEST_TMPDIR/zoxide.log"
    local fake_home="$TEST_TMPDIR/home"
    local target_dir="$fake_home/Projects/my app.v1:main"
    mkdir -p "$target_dir"

    install_mock_cmd tmux "
printf '%s\n' \"\$*\" >>'$tmux_log'
case \"\$1\" in
    list-sessions) exit 0 ;;
    show-options|show-option) exit 0 ;;
    has-session) exit 1 ;;
    *) exit 0 ;;
esac
"
    install_mock_cmd zoxide "
printf '%s\n' \"\$*\" >>'$zoxide_log'
exit 0
"

    HOME="$fake_home" TMUX="fake_tmux_socket" source_tea
    [ "$run_type" = "attached" ]

    : >"$tmux_log"
    : >"$zoxide_log"
    session_name_style="basename"
    default_command=""
    HOME="$fake_home" run create_and_attach_session "$target_dir"
    [ "$status" -eq 0 ]
    grep -Fxq "add $target_dir" "$zoxide_log"
    grep -Fxq "new-session -d -s my_app_v1_main -c $target_dir" "$tmux_log"
    grep -Fxq "switch-client -t my_app_v1_main" "$tmux_log"

    : >"$tmux_log"
    : >"$zoxide_log"
    session_name_style="full-path"
    default_command=""
    HOME="$fake_home" run create_and_attach_session "$target_dir"
    [ "$status" -eq 0 ]
    grep -Fxq "add $target_dir" "$zoxide_log"
    grep -Fxq "new-session -d -s ~/Projects/my_app_v1_main -c $target_dir" "$tmux_log"
    grep -Fxq "switch-client -t ~/Projects/my_app_v1_main" "$tmux_log"
}

@test "create_and_attach_session passes default_command and respects existing sessions" {
    local tmux_log="$TEST_TMPDIR/tmux.log"
    local target_dir="$TEST_TMPDIR/proj"
    mkdir -p "$target_dir"

    install_mock_cmd tmux "
printf '%s\n' \"\$*\" >>'$tmux_log'
case \"\$1\" in
    list-sessions) exit 0 ;;
    show-options|show-option) exit 0 ;;
    has-session)
        if [[ \"\${2:-}\" == \"-t=existing\" ]]; then
            exit 0
        fi
        exit 1
        ;;
    *) exit 0 ;;
esac
"
    TMUX="fake_tmux_socket" source_tea

    : >"$tmux_log"
    session_name_style="basename"
    default_command="nvim"
    run create_and_attach_session "$target_dir"
    [ "$status" -eq 0 ]
    grep -Fxq "new-session -d -s proj -c $target_dir nvim" "$tmux_log"
    grep -Fxq "switch-client -t proj" "$tmux_log"

    # Existing non-path session should not trigger new-session; detached uses attach.
    : >"$tmux_log"
    run_type="detached"
    run create_and_attach_session "existing"
    [ "$status" -eq 0 ]
    ! grep -q "^new-session " "$tmux_log"
    grep -Fxq "attach -t existing" "$tmux_log"
}

@test "create_and_attach_session switches directly to pane and window targets" {
    local tmux_log="$TEST_TMPDIR/tmux.log"
    local zoxide_log="$TEST_TMPDIR/zoxide.log"

    install_mock_cmd tmux "
printf '%s\n' \"\$*\" >>'$tmux_log'
case \"\$1\" in
    list-sessions) exit 0 ;;
    show-options|show-option) exit 0 ;;
    switch-client) exit \"\${MOCK_SWITCH_FAIL:-0}\" ;;
    *) exit 0 ;;
esac
"
    install_mock_cmd zoxide "
printf '%s\n' \"\$*\" >>'$zoxide_log'
exit 0
"
    TMUX="fake_tmux_socket" source_tea

    : >"$tmux_log"
    : >"$zoxide_log"
    run create_and_attach_session "work:2.1 - vim (proj/app)"
    [ "$status" -eq 0 ]
    grep -Fxq "switch-client -t work:2.1" "$tmux_log"
    ! grep -q "^new-session " "$tmux_log"
    [ ! -s "$zoxide_log" ]

    : >"$tmux_log"
    MOCK_SWITCH_FAIL=1 run create_and_attach_session "work:2.1 - vim (proj/app)"
    [ "$status" -eq 0 ]
    grep -Fxq "switch-client -t work:2.1" "$tmux_log"
    grep -Fxq "select-pane -t work:2.1" "$tmux_log"

    : >"$tmux_log"
    : >"$zoxide_log"
    run create_and_attach_session "work:2 - editor (proj/app)"
    [ "$status" -eq 0 ]
    grep -Fxq "switch-client -t work:2" "$tmux_log"
    ! grep -q "^new-session " "$tmux_log"
    [ ! -s "$zoxide_log" ]

    : >"$tmux_log"
    MOCK_SWITCH_FAIL=1 run create_and_attach_session "work:2 - editor (proj/app)"
    [ "$status" -eq 0 ]
    grep -Fxq "switch-client -t work:2" "$tmux_log"
    grep -Fxq "select-window -t work:2" "$tmux_log"
}

@test "get_sessions_by_last_used sorts numerically descending and excludes current session" {
    install_mock_cmd tmux '
case "$1" in
    list-sessions)
        if [[ "${2:-}" == "-F" ]]; then
            cat <<SESSIONS
90 old
1000 notes
200 dev-api
500 dev
SESSIONS
        fi
        exit 0
        ;;
    display-message)
        printf "%s\n" "${MOCK_CURRENT_SESSION:-}"
        exit 0
        ;;
    show-options|show-option) exit 0 ;;
    *) exit 0 ;;
esac
'
    source_tea

    MOCK_CURRENT_SESSION="dev" run get_sessions_by_last_used
    [ "$status" -eq 0 ]
    [ "$output" = $'notes\ndev-api\nold' ]

    MOCK_CURRENT_SESSION="" run get_sessions_by_last_used
    [ "$status" -eq 0 ]
    [ "$output" = $'notes\ndev\ndev-api\nold' ]
}

@test "get_windows_results and get_panes_results sort numerically and format paths" {
    local fake_home="$TEST_TMPDIR/home"
    install_mock_cmd tmux "
case \"\$1\" in
    list-sessions) exit 0 ;;
    show-options|show-option) exit 0 ;;
    list-windows)
        cat <<WINDOWS
90 home:2 shell $fake_home
1000 work:1 code $fake_home/Projects/app
200 sys:0 logs /var/tmp/repo
WINDOWS
        ;;
    list-panes)
        cat <<PANES
50 main:0.0 zsh $fake_home
1200 dev:1.0 nvim $fake_home/work/api
300 ops:0.2 bash /opt/src/tool
PANES
        ;;
    *) exit 0 ;;
esac
"
    HOME="$fake_home" source_tea

    HOME="$fake_home" run get_windows_results
    [ "$status" -eq 0 ]
    [ "$output" = $'work:1 - code (Projects/app)\nsys:0 - logs (tmp/repo)\nhome:2 - shell (~)' ]

    HOME="$fake_home" run get_panes_results
    [ "$status" -eq 0 ]
    [ "$output" = $'dev:1.0 - nvim (work/api)\nops:0.2 - bash (src/tool)\nmain:0.0 - zsh (~)' ]
}

@test "show_help outputs usage, options, and keybindings for -h and --help" {
    local log_file="$TEST_TMPDIR/fzf_help.log"
    install_mock_fzf "0.77.0" "$log_file"

    local flag
    for flag in -h --help; do
        run bash "$TEA_SCRIPT" "$flag"
        [ "$status" -eq 0 ]
        [[ "$output" == *"USAGE:"* ]]
        [[ "$output" == *"OPTIONS:"* ]]
        [[ "$output" == *"KEYBINDINGS (Interactive mode):"* ]]
        [[ "$output" == *"-h, --help"* ]]
        [[ "$output" == *"-s, --session"* ]]
        [[ "$output" == *"-w, --window"* ]]
        [[ "$output" == *"-p, --pane"* ]]
        [[ "$output" == *"-a, --agent"* ]]
        [[ "$output" == *"-g, --git"* ]]
        [[ "$output" == *"-d, --dirty"* ]]
        [[ "$output" == *"-z, --zoxide"* ]]
        [[ "$output" == *"-f, --find"* ]]
        [[ "$output" == *"Ctrl+t"* ]]
        [ ! -e "$log_file" ]
    done
}

@test "CLI mode flags pass expected initial prompt and preview config to fzf" {
    local log_file="$TEST_TMPDIR/fzf_mode.log"
    install_mock_cmd tmux '
case "$1" in
    list-sessions) exit 0 ;;
    show-options|show-option) exit 0 ;;
    *) exit 0 ;;
esac
'
    install_mock_fzf "0.77.0" "$log_file"

    TMUX="fake_tmux_socket" source_tea

    check_mode_flag() {
        local flag="$1"
        local expected_prompt="$2"
        local expected_preview="$3"
        local expect_delim="$4"
        local expect_live="$5"
        rm -f "$log_file"

        TMUX="fake_tmux_socket" run bash "$TEA_SCRIPT" "$flag"
        [ "$status" -eq 0 ]

        [ "$(get_arg_value "$log_file" "--prompt")" = "$expected_prompt" ]
        [ "$(get_arg_value "$log_file" "--preview")" = "$expected_preview" ]

        if [[ "$expect_delim" == "yes" ]]; then
            grep -Fxq -- "--delimiter=/" "$log_file"
            grep -Fxq -- "--id-nth=.." "$log_file"
        else
            ! grep -Fxq -- "--delimiter=/" "$log_file"
            grep -Fxq -- "--id-nth=1" "$log_file"
        fi

        if [[ "$expect_live" == "yes" ]]; then
            grep -Fxq -- "every(2):refresh-preview" "$log_file"
        else
            ! grep -Fxq -- "every(2):refresh-preview" "$log_file"
        fi
    }

    check_mode_flag -s "  " "$session_preview_cmd" no no
    check_mode_flag -w "  " "$session_preview_cmd" no no
    check_mode_flag -p "  " "$session_preview_cmd" no no
    check_mode_flag -a "  " "$session_preview_cmd" no yes
    check_mode_flag -g "󰊢  " "$git_preview_cmd" yes no
    check_mode_flag -d "  " "$git_preview_cmd" yes no
    check_mode_flag -z "  " "$dir_preview_cmd" yes no
    check_mode_flag -f "  " "$dir_preview_cmd" yes no
    check_mode_flag --session "  " "$session_preview_cmd" no no
    check_mode_flag --window "  " "$session_preview_cmd" no no
    check_mode_flag --pane "  " "$session_preview_cmd" no no
    check_mode_flag --agent "  " "$session_preview_cmd" no yes
    check_mode_flag --git "󰊢  " "$git_preview_cmd" yes no
    check_mode_flag --dirty "  " "$git_preview_cmd" yes no
    check_mode_flag --zoxide "  " "$dir_preview_cmd" yes no
    check_mode_flag --find "  " "$dir_preview_cmd" yes no
}

@test "get_git_results and get_dirty_results fall back to fd and git without repowatch" {
    local fake_home="$TEST_TMPDIR/home"
    local clean_repo="$fake_home/Projects/clean"
    local dirty_repo="$fake_home/Projects/dirty"
    local fd_log="$TEST_TMPDIR/fd.log"
    mkdir -p "$clean_repo" "$dirty_repo"

    git -C "$clean_repo" init -q
    git -C "$clean_repo" config user.email "test@example.com"
    git -C "$clean_repo" config user.name "Test"
    echo "clean" >"$clean_repo/README.md"
    git -C "$clean_repo" add README.md
    git -C "$clean_repo" commit -q -m "initial commit"

    git -C "$dirty_repo" init -q
    git -C "$dirty_repo" config user.email "test@example.com"
    git -C "$dirty_repo" config user.name "Test"
    echo "dirty" >"$dirty_repo/README.md"

    # Strip repowatch's directory from PATH if installed on the host.
    local clean_path="" entry repowatch_bin=""
    if command -v repowatch &>/dev/null; then
        repowatch_bin="$(dirname "$(command -v repowatch)")"
    fi
    IFS=: read -ra path_entries <<<"$PATH"
    for entry in "${path_entries[@]}"; do
        [[ -n "$repowatch_bin" && "$entry" == "$repowatch_bin" ]] && continue
        clean_path="${clean_path:+$clean_path:}$entry"
    done
    export PATH="$clean_path"
    ! command -v repowatch &>/dev/null

    install_mock_cmd fd "
printf '%s\n' \"\$*\" >>'$fd_log'
cat <<REPOS
$dirty_repo/.git/
$clean_repo/.git
$dirty_repo/.git
REPOS
"
    HOME="$fake_home" source_tea

    : >"$fd_log"
    run get_git_results
    [ "$status" -eq 0 ]
    [ "$output" = $'~/Projects/clean\n~/Projects/dirty' ]
    grep -Fxq -- "-H -d $((max_depth + 1)) ^\.git$ $find_path" "$fd_log"

    : >"$fd_log"
    run get_dirty_results
    [ "$status" -eq 0 ]
    [ "$output" = "~/Projects/dirty" ]
    grep -Fxq -- "-H -d $((max_depth + 1)) ^\.git$ $find_path" "$fd_log"
}
