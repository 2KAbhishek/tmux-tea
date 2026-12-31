#!/usr/bin/env bash

readonly DEFAULT_FIND_PATH="$HOME/Projects"
readonly DEFAULT_SHOW_NTH="-2,-1"
readonly DEFAULT_MAX_DEPTH="2"
readonly DEFAULT_PREVIEW_POSITION="top"
readonly DEFAULT_LAYOUT="reverse"
readonly DEFAULT_SESSION_NAME_STYLE="basename"
readonly DEFAULT_FZF_TMUX_OPTIONS="-p 90%"
readonly DEFAULT_EZA_OPTIONS="-ahlT -L=2 -s=extension --group-directories-first --icons --git --git-ignore --no-user --color=always --color-scale=all --color-scale-mode=gradient"
readonly DEFAULT_INCLUDE_SESSIONS="true"
readonly DEFAULT_AGENT_PATTERNS="antigravity,agy,aider,claude,copilot,codex,goose,interpreter,cline,cursor,windsurf,devin,openhands,swe-agent,autogpt,rovo,atlassian_cli_r,gemini,opencode,qwen,kimi,kiro,^amp$,^droid$,crush,vibe,hermes,grok,kilo,^agent$,^pi$,^omp$"

readonly PROMPT='  '
readonly MARKER=''
readonly BORDER_LABEL='   tmux-tea   '
readonly HEADER='^f   ^j   ^g 󰊢  ^d   ^s   ^w   ^p   ^a   ^x   '
readonly FOOTER_077=$'^f  find · ^j  zox   · ^g 󰊢 git  · ^d  dirty · ^s  sess  · ^w  win\n^p  pane · ^a  agent · ^x  kill · ^v  ctx   · ^r 󰑓 rfrsh · ^t 󰗼 quit'
readonly FOOTER_077_SERVERLESS=$'^f  find · ^j  zox · ^g 󰊢 git   · ^d  dirty\n^x  kill · ^v  ctx · ^r 󰑓 rfrsh · ^t 󰗼 quit'

# home path fix for sed
home_replacer=""
fzf_tmux_options=${FZF_TMUX_OPTS:-"$DEFAULT_FZF_TMUX_OPTIONS"}
[[ "$HOME" =~ ^[a-zA-Z0-9_/.@-]+$ ]] && home_replacer="s|^$HOME/|~/|"

detect_fzf_version() {
    local raw=""
    if command -v fzf &>/dev/null; then
        raw="$(fzf --version 2>/dev/null)"
        if [[ "$raw" =~ ^([0-9]+)\.([0-9]+)(\.([0-9]+))? ]]; then
            printf '%s.%s.%s\n' "${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}" "${BASH_REMATCH[4]:-0}"
            return 0
        fi
    fi
    printf '0.0.0\n'
}

fzf_version="$(detect_fzf_version)"

fzf_at_least() {
    local req="$1"
    local cur_maj=0 cur_min=0 cur_pat=0
    local req_maj=0 req_min=0 req_pat=0
    IFS=. read -r cur_maj cur_min cur_pat <<<"$fzf_version"
    IFS=. read -r req_maj req_min req_pat <<<"$req"
    cur_maj=${cur_maj:-0}; cur_min=${cur_min:-0}; cur_pat=${cur_pat:-0}
    req_maj=${req_maj:-0}; req_min=${req_min:-0}; req_pat=${req_pat:-0}

    if ((10#$cur_maj != 10#$req_maj)); then
        ((10#$cur_maj > 10#$req_maj))
    elif ((10#$cur_min != 10#$req_min)); then
        ((10#$cur_min > 10#$req_min))
    else
        ((10#$cur_pat >= 10#$req_pat))
    fi
}

has_fzf_077=false
if fzf_at_least 0.77.0; then
    has_fzf_077=true
fi

fzf_has_custom_color() {
    if [[ "${FZF_DEFAULT_OPTS:-}" == *"--color"* ]]; then
        return 0
    fi
    if [[ -n "${FZF_DEFAULT_OPTS_FILE:-}" && -r "$FZF_DEFAULT_OPTS_FILE" ]] && grep -q -- '--color' "$FZF_DEFAULT_OPTS_FILE"; then
        return 0
    fi
    return 1
}

translate_fzf_tmux_opts() {
    local opts="$1"
    local pos="center"
    local size="" w="" h=""
    local -a tokens=()
    read -ra tokens <<<"$opts"
    local i=0
    while [[ $i -lt ${#tokens[@]} ]]; do
        local tok="${tokens[$i]}"
        case "$tok" in
        -p)
            pos="center"
            if [[ $((i + 1)) -lt ${#tokens[@]} && "${tokens[$((i + 1))]}" != -* ]]; then
                size="${tokens[$((i + 1))]}"
                ((i++))
            fi
            ;;
        -p*)
            pos="center"
            size="${tok#-p}"
            ;;
        -u)
            pos="top"
            if [[ $((i + 1)) -lt ${#tokens[@]} && "${tokens[$((i + 1))]}" != -* ]]; then
                size="${tokens[$((i + 1))]}"
                ((i++))
            fi
            ;;
        -d)
            pos="bottom"
            if [[ $((i + 1)) -lt ${#tokens[@]} && "${tokens[$((i + 1))]}" != -* ]]; then
                size="${tokens[$((i + 1))]}"
                ((i++))
            fi
            ;;
        -l)
            pos="left"
            if [[ $((i + 1)) -lt ${#tokens[@]} && "${tokens[$((i + 1))]}" != -* ]]; then
                size="${tokens[$((i + 1))]}"
                ((i++))
            fi
            ;;
        -r)
            pos="right"
            if [[ $((i + 1)) -lt ${#tokens[@]} && "${tokens[$((i + 1))]}" != -* ]]; then
                size="${tokens[$((i + 1))]}"
                ((i++))
            fi
            ;;
        -w)
            if [[ $((i + 1)) -lt ${#tokens[@]} && "${tokens[$((i + 1))]}" != -* ]]; then
                w="${tokens[$((i + 1))]}"
                ((i++))
            fi
            ;;
        -w*) w="${tok#-w}" ;;
        -h)
            if [[ $((i + 1)) -lt ${#tokens[@]} && "${tokens[$((i + 1))]}" != -* ]]; then
                h="${tokens[$((i + 1))]}"
                ((i++))
            fi
            ;;
        -h*) h="${tok#-h}" ;;
        esac
        ((i++))
    done

    if [[ -n "$size" ]]; then
        printf '%s,%s\n' "$pos" "$size"
    elif [[ -n "$w" && -n "$h" ]]; then
        printf '%s,%s,%s\n' "$pos" "$w" "$h"
    elif [[ -n "$w" ]]; then
        printf '%s,%s\n' "$pos" "$w"
    elif [[ -n "$h" ]]; then
        printf '%s,%s\n' "$pos" "$h"
    else
        printf 'center,90%%\n'
    fi
}

# determine if the tmux server is running
tmux_running=1
tmux list-sessions &>/dev/null && tmux_running=0

# determine the user's current position relative tmux:
run_type="serverless"
[[ "$tmux_running" -eq 0 ]] && run_type=$([[ "$TMUX" ]] && echo "attached" || echo "detached")

# if tmux server is not running, start a temporary session to load user's tmux config options
tmux_server_started_by_tea=0
if [[ "$tmux_running" -ne 0 ]]; then
    tmux new-session -d -s __tea_init__ 2>/dev/null
    tmux_server_started_by_tea=1
fi

declare -A TEA_OPTIONS
while IFS=' ' read -r opt val; do
    TEA_OPTIONS["$opt"]="$val"
done < <(tmux show-options -g 2>/dev/null | grep "^@tea-")

if [[ "$tmux_server_started_by_tea" -eq 1 ]]; then
    tmux kill-session -t __tea_init__ 2>/dev/null
fi

get_tmux_option() {
    local option="$1"
    local default="$2"
    local value="${TEA_OPTIONS[$option]}"

    if [ -z "$value" ]; then
        value="$(tmux show-option -gqv "$option" 2>/dev/null)"
    fi

    if [ -n "$value" ]; then
        value="${value#\"}"
        value="${value%\"}"
        value="${value#\'}"
        value="${value%\'}"
        if [[ "$value" =~ ^\$[a-zA-Z_][a-zA-Z0-9_]*$ ]]; then
            local var_name="${value#\$}"
            value="${!var_name}"
        elif [[ "$value" == *"\$HOME"* ]]; then
            value="${value//\$HOME/$HOME}"
        elif [[ "$value" == "~"* ]]; then
            value="${value/#\~/$HOME}"
        fi
        printf '%s\n' "$value"
    else
        printf '%s\n' "$default"
    fi
}

find_path=$(get_tmux_option "@tea-find-path" "$DEFAULT_FIND_PATH")
find_path="${find_path/#\~/$HOME}"
if [[ ! -d "$find_path" ]]; then
    find_path="$HOME"
fi

show_nth=$(get_tmux_option "@tea-show-nth" "$DEFAULT_SHOW_NTH")
max_depth=$(get_tmux_option "@tea-max-depth" "$DEFAULT_MAX_DEPTH")
git_depth=$((max_depth + 1))
preview_position=$(get_tmux_option "@tea-preview-position" "$DEFAULT_PREVIEW_POSITION")
layout=$(get_tmux_option "@tea-layout" "$DEFAULT_LAYOUT")
session_name_style=$(get_tmux_option "@tea-session-name" "$DEFAULT_SESSION_NAME_STYLE")
default_command=$(get_tmux_option "@tea-default-command" "")
eza_options=$(get_tmux_option "@tea-eza-options" "$DEFAULT_EZA_OPTIONS")
include_sessions=$(get_tmux_option "@tea-include-sessions" "$DEFAULT_INCLUDE_SESSIONS")
custom_agent_patterns=$(get_tmux_option "@tea-agent-patterns" "")
agent_patterns=$(printf '%s,%s\n' "$DEFAULT_AGENT_PATTERNS" "$custom_agent_patterns" | tr ',|' '\n' | sed -E 's/^[[:space:]]+|[[:space:]]+$//g; /^$/d' | paste -sd '|' -)
escaped_agent_patterns="${agent_patterns//\'/\'\\\'\'}"

session_preview_cmd="tmux capture-pane -ep -t \$(echo {} | awk '{print \$1}')"
git_preview_cmd="bash -c 'p=\"\${1/#\\~/\$HOME}\"; if command -v repowatch &>/dev/null; then repowatch --preview-helper \"\$p\"; else git -c color.status=always --no-optional-locks -C \"\$p\" status -sb 2>/dev/null && echo && git -c color.ui=always --no-optional-locks -C \"\$p\" log -n 5 --graph --pretty=format:\"%C(yellow)%h%Creset %C(cyan)%cr%Creset %s\" 2>/dev/null; fi' _ {}"
if command -v eza &>/dev/null; then
    dir_preview_cmd="bash -c 'p=\"\${1/#\\~/\$HOME}\"; eza ${eza_options} \"\$p\"' _ {}"
elif command -v exa &>/dev/null; then
    dir_preview_cmd="bash -c 'p=\"\${1/#\\~/\$HOME}\"; exa ${eza_options} \"\$p\"' _ {}"
else
    dir_preview_cmd="bash -c 'p=\"\${1/#\\~/\$HOME}\"; ls -la --color=always \"\$p\"' _ {}"
fi
preview="$session_preview_cmd 2>/dev/null || $dir_preview_cmd"

secondary_preview_cmd=$(cat <<'EOF'
bash -c '
item="$1"
[ -z "$item" ] && exit 0
expand_tilde() {
    case "$1" in
        "~/"*) printf "%s\n" "$HOME/${1#~/}" ;;
        "~") printf "%s\n" "$HOME" ;;
        *) printf "%s\n" "$1" ;;
    esac
}
show_dir() {
    local d="$1"
    local -a opts=()
    if [ -n "${TEA_EZA_OPTIONS:-}" ]; then
        read -ra opts <<< "$TEA_EZA_OPTIONS"
    fi
    if command -v eza &>/dev/null; then
        eza "${opts[@]}" "$d" | head -n 150
    elif command -v exa &>/dev/null; then
        exa "${opts[@]}" "$d" | head -n 150
    else
        ls -la --color=always "$d" | head -n 150
    fi
}
show_git() {
    local d="$1"
    if git -C "$d" rev-parse --is-inside-work-tree &>/dev/null; then
        git -c color.status=always --no-optional-locks -C "$d" status -sb 2>/dev/null
        echo
        git -c color.ui=always --no-optional-locks -C "$d" log -n 5 --graph --pretty=format:"%C(yellow)%h%Creset %C(cyan)%cr%Creset %s" 2>/dev/null
        return 0
    fi
    return 1
}
show_summary() {
    local d="$1"
    local files dirs
    files=$(find "$d" -maxdepth 1 -type f 2>/dev/null | wc -l | tr -d " ")
    dirs=$(find "$d" -maxdepth 1 -mindepth 1 -type d 2>/dev/null | wc -l | tr -d " ")
    printf "Directory: %s\n" "$d"
    printf "Files: %s  Dirs: %s\n\n" "$files" "$dirs"
    ls -la --color=always "$d" 2>/dev/null | head -n 25
}
case "$FZF_PROMPT" in
    *󰊢*|**)
        p=$(expand_tilde "$item")
        [ -d "$p" ] && show_dir "$p"
        ;;
    **|**|**|**)
        if [[ "$FZF_PROMPT" == ** && ( "$item" == /* || "$item" == "~/"* || "$item" == "~" ) ]]; then
            p=$(expand_tilde "$item")
            [ -d "$p" ] && { show_git "$p" || show_summary "$p"; }
        else
            target="${item%% *}"
            p=$(tmux display-message -p -t "$target" "#{pane_current_path}" 2>/dev/null)
            if [ -n "$p" ] && [ -d "$p" ]; then
                show_git "$p" || show_dir "$p"
            else
                p=$(expand_tilde "$item")
                [ -d "$p" ] && { show_git "$p" || show_summary "$p"; }
            fi
        fi
        ;;
    **|**)
        p=$(expand_tilde "$item")
        [ -d "$p" ] && { show_git "$p" || show_summary "$p"; }
        ;;
    *)
        p=$(expand_tilde "$item")
        [ -d "$p" ] && { show_git "$p" || show_summary "$p"; }
        ;;
esac
' _ {}
EOF
)

window_reload_cmd="tmux list-windows -a -F '#{window_activity} #{session_name}:#{window_index} #{window_name} #{pane_current_path}' | sort -nr | awk -v home=\"\$HOME\" '{ sub(\"^\" home, \"~\", \$4); n = split(\$4, segs, \"/\"); short = (n >= 2) ? segs[n-1] \"/\" segs[n] : \$4; print \$2 \" - \" \$3 \" (\" short \")\"; }'"
pane_reload_cmd="tmux list-panes -a -F '#{window_activity} #{session_name}:#{window_index}.#{pane_index} #{pane_current_command} #{pane_current_path}' | sort -nr | awk -v home=\"\$HOME\" '{ sub(\"^\" home, \"~\", \$4); n = split(\$4, segs, \"/\"); short = (n >= 2) ? segs[n-1] \"/\" segs[n] : \$4; print \$2 \" - \" \$3 \" (\" short \")\"; }'"
agent_reload_cmd="${pane_reload_cmd} | TEA_AGENT_PATTERNS='${escaped_agent_patterns}' awk 'tolower(\$3) ~ tolower(ENVIRON[\"TEA_AGENT_PATTERNS\"])'"
session_reload_cmd="curr=\$(tmux display-message -p '#S' 2>/dev/null); tmux list-sessions -F '#{?session_last_attached,#{session_last_attached},#{session_created}} #{session_name}' 2>/dev/null | sort -nr | awk '{print \$2}' | if [[ -n \"\$curr\" ]]; then grep -v -F -x \"\$curr\"; else cat; fi"
git_reload_cmd="if command -v repowatch &>/dev/null; then repowatch --scan-helper \"$find_path\" true false $git_depth 2>/dev/null | sed '1,3d' | awk -F'\t' '\$NF ~ /^\// {print \$NF}' | sed -e \"$home_replacer\"; else fd -H -d $git_depth '^\.git$' \"$find_path\" 2>/dev/null | sed -E 's|/\.git/?$||' | sort -u | sed -e \"$home_replacer\"; fi"
dirty_reload_cmd="if command -v repowatch &>/dev/null; then repowatch --scan-helper \"$find_path\" true true $git_depth 2>/dev/null | sed '1,3d' | awk -F'\t' '\$NF ~ /^\// {print \$NF}' | sed -e \"$home_replacer\"; else fd -H -d $git_depth '^\.git$' \"$find_path\" 2>/dev/null | sed -E 's|/\.git/?$||' | sort -u | while IFS= read -r r; do [ -n \"\$r\" ] && [ -n \"\$(git -C \"\$r\" status --porcelain 2>/dev/null)\" ] && echo \"\$r\"; done | sed -e \"$home_replacer\"; fi"

build_mode_bind() {
    local key="$1"
    local prompt="$2"
    local reload_cmd="$3"
    local preview_cmd="$4"
    local preview_win="$5"

    if [[ "$has_fzf_077" == "true" ]]; then
        printf '%s:change-prompt(%s)+reload-sync(%s)+change-query()+change-preview(%s)+change-preview-window(%s)+wait+first+refresh-preview2\n' \
            "$key" "$prompt" "$reload_cmd" "$preview_cmd" "$preview_win"
    else
        printf '%s:change-prompt(%s)+reload(%s)+change-preview(%s)+change-preview-window(%s)\n' \
            "$key" "$prompt" "$reload_cmd" "$preview_cmd" "$preview_win"
    fi
}

t_bind="ctrl-t:abort"
tab_bind="tab:down,btab:up"
session_bind="$(build_mode_bind "ctrl-s" "  " "$session_reload_cmd" "$session_preview_cmd" "$preview_position,85%")"
zoxide_bind="$(build_mode_bind "ctrl-j" "  " "zoxide query -l | sed -e \"$home_replacer\"" "$dir_preview_cmd" "right")"
find_bind="$(build_mode_bind "ctrl-f" "  " "fd -H -d $max_depth -t d . $find_path | sed 's|/$||'" "$dir_preview_cmd" "right")"
git_bind="$(build_mode_bind "ctrl-g" "󰊢  " "$git_reload_cmd" "$git_preview_cmd" "right,60%")"
dirty_bind="$(build_mode_bind "ctrl-d" "  " "$dirty_reload_cmd" "$git_preview_cmd" "right,60%")"
window_bind="$(build_mode_bind "ctrl-w" "  " "$window_reload_cmd" "$session_preview_cmd" "$preview_position")"
pane_bind="$(build_mode_bind "ctrl-p" "  " "$pane_reload_cmd" "$session_preview_cmd" "$preview_position")"
agent_bind="$(build_mode_bind "ctrl-a" "  " "$agent_reload_cmd" "$session_preview_cmd" "$preview_position")"

preview_label_cmd='item={}; case "$FZF_PROMPT" in *󰊢*) echo " 󰊢 Repository ";; **) echo "  Dirty Repo ";; **) echo "  Agent Output ";; **) echo "  Pane Output ";; **) echo "  Window Output ";; **) echo "  Directory ";; **) echo "  Directory ";; *) case "$item" in /*|"~"*) echo "  Directory ";; *) echo "  Session Output ";; esac;; esac'
preview2_label_cmd='case "$FZF_PROMPT" in *󰊢*|**) echo "  Directory ";; *) echo "  Context ";; esac'

refresh_bind=""
preview2_toggle_bind=""
focus_bind=""
if [[ "$has_fzf_077" == "true" ]]; then
    refresh_bind="ctrl-r:refresh-preview+refresh-preview2"
    preview2_toggle_bind="ctrl-v:toggle-preview2"
    focus_bind="focus:bg-transform-preview-label($preview_label_cmd)+bg-transform-preview2-label($preview2_label_cmd)"
fi

if [[ "$run_type" != "serverless" ]]; then
    click_footer_cmd='case "$FZF_CLICK_FOOTER_WORD" in "^f"|"") echo "trigger(ctrl-f)";; "^j"|"") echo "trigger(ctrl-j)";; "^g"|"󰊢") echo "trigger(ctrl-g)";; "^d"|"") echo "trigger(ctrl-d)";; "^s"|"") echo "trigger(ctrl-s)";; "^w"|"") echo "trigger(ctrl-w)";; "^p"|"") echo "trigger(ctrl-p)";; "^a"|"") echo "trigger(ctrl-a)";; "^x"|"") echo "trigger(ctrl-x)";; "^v"|"") echo "trigger(ctrl-v)";; "^r"|"󰑓") echo "trigger(ctrl-r)";; "^t"|"󰗼") echo "trigger(ctrl-t)";; esac'
else
    click_footer_cmd='case "$FZF_CLICK_FOOTER_WORD" in "^f"|"") echo "trigger(ctrl-f)";; "^j"|"") echo "trigger(ctrl-j)";; "^g"|"󰊢") echo "trigger(ctrl-g)";; "^d"|"") echo "trigger(ctrl-d)";; "^x"|"") echo "trigger(ctrl-x)";; "^v"|"") echo "trigger(ctrl-v)";; "^r"|"󰑓") echo "trigger(ctrl-r)";; "^t"|"󰗼") echo "trigger(ctrl-t)";; esac'
fi
click_footer_bind="click-footer:transform($click_footer_cmd)"

kill_reload_cmd="if [[ \"\$FZF_PROMPT\" =~  ]]; then $window_reload_cmd; elif [[ \"\$FZF_PROMPT\" =~  ]]; then $pane_reload_cmd; elif [[ \"\$FZF_PROMPT\" =~  ]]; then $agent_reload_cmd; elif [[ \"\$FZF_PROMPT\" =~ 󰊢 ]]; then $git_reload_cmd; elif [[ \"\$FZF_PROMPT\" =~  ]]; then $dirty_reload_cmd; elif [[ \"\$FZF_PROMPT\" =~  ]]; then zoxide query -l | sed -e \"$home_replacer\"; elif [[ \"\$FZF_PROMPT\" =~  ]]; then fd -H -d $max_depth -t d . $find_path | sed 's|/$||'; else if [[ \"$include_sessions\" == \"true\" ]]; then $session_reload_cmd; fi; zoxide query -l | sed -e \"$home_replacer\"; fi"
kill_bind="ctrl-x:execute-silent(target=\$(echo {} | awk '{print \$1}'); if [[ \$target =~ ^([^:]+):([0-9]+)\.([0-9]+) ]]; then tmux kill-pane -t \$target; elif [[ \$target =~ ^([^:]+):([0-9]+)$ ]]; then tmux kill-window -t \$target; elif [[ ! \$target =~ / ]] && tmux has-session -t \$target 2>/dev/null; then tmux kill-session -t \$target; fi)+reload($kill_reload_cmd)"
if [[ "$has_fzf_077" == "true" ]]; then
    kill_bind="${kill_bind}+refresh-preview2"
fi

get_sessions_by_last_used() {
    local current_session
    current_session=$(tmux display-message -p '#S' 2>/dev/null)

    tmux list-sessions -F '#{?session_last_attached,#{session_last_attached},#{session_created}} #{session_name}' 2>/dev/null |
        sort --numeric-sort --reverse |
        awk '{print $2}' |
        if [[ -n "$current_session" ]]; then
            grep -v -F -x "${current_session}"
        else
            cat
        fi
}

get_windows_results() {
    tmux list-windows -a -F '#{window_activity} #{session_name}:#{window_index} #{window_name} #{pane_current_path}' 2>/dev/null |
        sort -nr |
        awk -v home="$HOME" '{
            sub("^" home, "~", $4);
            n = split($4, segs, "/");
            short = (n >= 2) ? segs[n-1] "/" segs[n] : $4;
            print $2 " - " $3 " (" short ")";
        }'
}

format_pane_targets() {
    tmux list-panes -a -F '#{window_activity} #{session_name}:#{window_index}.#{pane_index} #{pane_current_command} #{pane_current_path}' 2>/dev/null |
        sort -nr |
        awk -v home="$HOME" '{
            sub("^" home, "~", $4);
            n = split($4, segs, "/");
            short = (n >= 2) ? segs[n-1] "/" segs[n] : $4;
            print $2 " - " $3 " (" short ")";
        }'
}

get_panes_results() {
    format_pane_targets
}

get_agent_results() {
    format_pane_targets | TEA_AGENT_PATTERNS="$agent_patterns" awk 'tolower($3) ~ tolower(ENVIRON["TEA_AGENT_PATTERNS"])'
}

get_zoxide_results() {
    zoxide query -l | sed -e "$home_replacer"
}

get_find_results() {
    fd -H -d "$max_depth" -t d . "$find_path" 2>/dev/null | sed 's|/$||'
}

get_git_results() {
    local git_depth=$((max_depth + 1))
    if command -v repowatch &>/dev/null; then
        repowatch --scan-helper "$find_path" true false "$git_depth" 2>/dev/null | sed '1,3d' | awk -F'\t' '$NF ~ /^\// {print $NF}' | sed -e "$home_replacer"
    else
        fd -H -d "$git_depth" '^\.git$' "$find_path" 2>/dev/null | sed -E 's|/\.git/?$||' | sort -u | sed -e "$home_replacer"
    fi
}

get_dirty_results() {
    local git_depth=$((max_depth + 1))
    if command -v repowatch &>/dev/null; then
        repowatch --scan-helper "$find_path" true true "$git_depth" 2>/dev/null | sed '1,3d' | awk -F'\t' '$NF ~ /^\// {print $NF}' | sed -e "$home_replacer"
    else
        local repo
        while IFS= read -r repo; do
            [ -n "$repo" ] || continue
            if [ -n "$(git -C "$repo" status --porcelain 2>/dev/null)" ]; then
                printf '%s\n' "$repo"
            fi
        done < <(fd -H -d "$git_depth" '^\.git$' "$find_path" 2>/dev/null | sed -E 's|/\.git/?$||' | sort -u) | sed -e "$home_replacer"
    fi
}

get_fzf_results() {
    if [[ "$tmux_running" -eq 0 ]]; then
        local sessions=""
        if [[ "$include_sessions" == "true" ]]; then
            sessions=$(get_sessions_by_last_used)
        fi
        if [[ -n "$sessions" ]]; then
            echo "$sessions"
        fi
    fi
    get_zoxide_results
}

create_and_attach_session() {
    local result="$1"
    local session_name

    # Handle pane target: session_name:window_index.pane_index - command (path)
    local pane_target_regex='^([^:]+):([0-9]+)\.([0-9]+)'
    if [[ "$result" =~ $pane_target_regex ]]; then
        local target_session="${BASH_REMATCH[1]}"
        local target_window="${BASH_REMATCH[2]}"
        local target_pane="${BASH_REMATCH[3]}"
        tmux switch-client -t "${target_session}:${target_window}.${target_pane}" 2>/dev/null || tmux select-pane -t "${target_session}:${target_window}.${target_pane}" 2>/dev/null
        exit 0
    fi

    # Handle window target: session_name:window_index - name (path)
    local window_target_regex='^([^:]+):([0-9]+)'
    if [[ "$result" =~ $window_target_regex ]]; then
        local target_session="${BASH_REMATCH[1]}"
        local target_window="${BASH_REMATCH[2]}"
        tmux switch-client -t "${target_session}:${target_window}" 2>/dev/null || tmux select-window -t "${target_session}:${target_window}" 2>/dev/null
        exit 0
    fi

    zoxide add "$result" &>/dev/null

    if [[ $result != /* ]]; then # not a dir path
        session_name=$result
    else
        if [[ "$session_name_style" = "full-path" ]]; then
            session_name="${result/$HOME/\~}"
        else
            session_name=$(basename "$result")
        fi
        session_name=$(echo "$session_name" | tr ' .:' '_')
    fi

    if [[ "$run_type" = "serverless" ]] || ! tmux has-session -t="$session_name" &>/dev/null; then
        if [[ -e "$result"/.tmuxinator.yml ]] && command -v tmuxinator &>/dev/null; then
            cd "$result" && tmuxinator local
        elif [[ -e "$HOME/.config/tmuxinator/$session_name.yml" ]] && command -v tmuxinator &>/dev/null; then
            tmuxinator "$session_name"
        else
            if [[ -n "$default_command" ]]; then
                tmux new-session -d -s "$session_name" -c "$result" "$default_command"
            else
                tmux new-session -d -s "$session_name" -c "$result"
            fi
        fi
    fi

    case $run_type in
    attached) tmux switch-client -t "$session_name" ;;
    detached | serverless) tmux attach -t "$session_name" ;;
    esac
}

show_help() {
    cat <<'EOF'
tmux-tea - tmux sessions as easy as tea

USAGE:
    tea [OPTIONS] [DIRECTORY...]

OPTIONS:
    -h, --help     Show this help message
    -s, --session  Start directly in session picker mode
    -w, --window   Start directly in window picker mode
    -p, --pane     Start directly in pane picker mode
    -a, --agent    Start directly in AI agent mode
    -g, --git      Start directly in git repository mode
    -d, --dirty    Start directly in dirty repository mode
    -z, --zoxide   Start directly in zoxide mode
    -f, --find     Start directly in find mode

ARGUMENTS:
    DIRECTORY      One or more directories to open as tmux sessions
                   Can be absolute paths or zoxide queries

EXAMPLES:
    tea            # Interactive mode with fzf
    tea -a         # Start directly in AI agent mode
    tea -g         # Start directly in git repository mode
    tea -d         # Start directly in dirty repository mode
    tea -s         # Start directly in session picker mode
    tea -w         # Start directly in window picker mode
    tea -p         # Start directly in pane picker mode
    tea -z         # Start directly in zoxide recent directories mode
    tea -f         # Start directly in find mode
    tea ~/myapp    # Open session for ~/Projects/myapp
    tea dir1 dir2  # Open multiple sessions using zoxide

KEYBINDINGS (Interactive mode):
    Ctrl+f         Directory mode (find directories)
    Ctrl+j         Zoxide mode (recent directories)
    Ctrl+g         Git mode (git repositories)
    Ctrl+d         Dirty mode (repositories with uncommitted/unpushed changes)
    Ctrl+s         Session mode (existing sessions)
    Ctrl+w         Window mode (existing windows)
    Ctrl+p         Pane mode (existing panes)
    Ctrl+a         Agent mode (running AI agents)
    Ctrl+x         Kill highlighted item (session, window, or pane)
    Ctrl+v         Toggle secondary context preview (fzf 0.77+)
    Ctrl+r         Refresh preview(s) (fzf 0.77+)
    Ctrl+t         Toggle tea

Note: fzf 0.77+ unlocks built-in --popup, dual previews (--preview2),
      dynamic labels, live Agent mode refresh (every 2s), atomic mode
      switching, clickable footer, and cursor tracking.

For more information, see: https://github.com/2kabhishek/tmux-tea
EOF
}

validate_directory_arg() {
    local arg="$1"

    if [[ -d "$arg" ]]; then
        echo "$arg"
        return 0
    elif zoxide query "$arg" &>/dev/null; then
        zoxide query "$arg"
        return 0
    else
        echo "No directory found for: $arg" >&2
        return 1
    fi
}

process_single_session() {
    local result="$1"

    if [[ -n "$home_replacer" ]]; then
        result="${result/#\~\//$HOME/}"
    fi
    create_and_attach_session "$result"
}

process_argument() {
    local arg="$1"
    local result

    if result=$(validate_directory_arg "$arg"); then
        process_single_session "$result"
        return 0
    else
        return 1
    fi
}

if [[ "${BASH_SOURCE[0]}" != "$0" ]]; then
    return 0
fi

initial_mode="default"

if [[ $# -ge 1 ]]; then
    case "$1" in
    -h | --help)
        show_help
        exit 0
        ;;
    -s | --session)
        initial_mode="session"
        shift
        ;;
    -w | --window)
        initial_mode="window"
        shift
        ;;
    -p | --pane)
        initial_mode="pane"
        shift
        ;;
    -a | --agent)
        initial_mode="agent"
        shift
        ;;
    -g | --git)
        initial_mode="git"
        shift
        ;;
    -d | --dirty)
        initial_mode="dirty"
        shift
        ;;
    -z | --zoxide)
        initial_mode="zoxide"
        shift
        ;;
    -f | --find)
        initial_mode="find"
        shift
        ;;
    esac
fi

if [[ $# -ge 1 ]]; then
    if [[ $# -eq 1 ]]; then
        process_argument "$1" || exit 1
    else
        successful_sessions=0
        for arg in "$@"; do
            if process_argument "$arg"; then
                ((successful_sessions++))
            fi
        done

        if [[ $successful_sessions -eq 0 ]]; then
            echo "No valid directories found for any arguments." >&2
            exit 1
        fi
    fi
    exit 0
else
    nth_opts=()
    if [[ "$initial_mode" == "default" || "$initial_mode" == "zoxide" || "$initial_mode" == "find" || "$initial_mode" == "git" || "$initial_mode" == "dirty" ]]; then
        nth_opts=(--delimiter=/ --with-nth="$show_nth" --keep-right)
    fi

    if [[ "$initial_mode" == "session" ]]; then
        init_prompt='  '
        init_results=$(get_sessions_by_last_used)
        init_preview="$session_preview_cmd"
    elif [[ "$initial_mode" == "window" ]]; then
        init_prompt='  '
        init_results=$(get_windows_results)
        init_preview="$session_preview_cmd"
    elif [[ "$initial_mode" == "pane" ]]; then
        init_prompt='  '
        init_results=$(get_panes_results)
        init_preview="$session_preview_cmd"
    elif [[ "$initial_mode" == "agent" ]]; then
        init_prompt='  '
        init_results=$(get_agent_results)
        init_preview="$session_preview_cmd"
    elif [[ "$initial_mode" == "git" ]]; then
        init_prompt='󰊢  '
        init_results=$(get_git_results)
        init_preview="$git_preview_cmd"
    elif [[ "$initial_mode" == "dirty" ]]; then
        init_prompt='  '
        init_results=$(get_dirty_results)
        init_preview="$git_preview_cmd"
    elif [[ "$initial_mode" == "zoxide" ]]; then
        init_prompt='  '
        init_results=$(get_zoxide_results)
        init_preview="$dir_preview_cmd"
    elif [[ "$initial_mode" == "find" ]]; then
        init_prompt='  '
        init_results=$(get_find_results)
        init_preview="$dir_preview_cmd"
    else
        init_prompt="$PROMPT"
        init_results=$(get_fzf_results)
        init_preview="$preview"
    fi

    fzf_args=(
        --bind "$find_bind"
        --bind "$tab_bind"
        --bind "$zoxide_bind"
        --bind "$git_bind"
        --bind "$dirty_bind"
        --bind "$kill_bind"
        --bind "$t_bind"
        --border-label "$BORDER_LABEL"
        --no-sort
        --cycle
        "${nth_opts[@]}"
        --prompt "$init_prompt"
        --marker "$MARKER"
        --preview "$init_preview"
        --preview-window="${preview_position},75%"
        --layout="$layout"
    )

    if [[ "$run_type" != "serverless" ]]; then
        fzf_args+=(
            --bind "$session_bind"
            --bind "$window_bind"
            --bind "$pane_bind"
            --bind "$agent_bind"
        )
    fi

    if [[ "$has_fzf_077" == "true" ]]; then
        id_nth=1
        if [[ ${#nth_opts[@]} -gt 0 ]]; then
            id_nth=..
        fi

        footer_text="$FOOTER_077"
        if [[ "$run_type" == "serverless" ]]; then
            footer_text="$FOOTER_077_SERVERLESS"
        fi

        fzf_args+=(
            --highlight-line
            --list-border=rounded
            # Use '..' rather than '-1' because delimiter='/' (path modes) and
            # whitespace-separated pane/window targets would be truncated by '-1'.
            --accept-nth=..
            --ghost="Jump to session, repo, or pane..."
            --footer "$footer_text"
            --footer-border=inline
            --bind "$click_footer_bind"
            --track
            --id-nth="$id_nth"
            --bind "$focus_bind"
            --preview-window="${preview_position},75%:border-rounded"
            --preview-label="  Preview "
            --preview2 "$secondary_preview_cmd"
            --preview2-window="40%:wrap:border-rounded"
            --preview2-label="  Context "
            --bind "$preview2_toggle_bind"
            --bind "$refresh_bind"
        )

        fzf_args+=(--bind 'every(2):bg-transform:case "$FZF_PROMPT" in **) echo refresh-preview ;; esac')

        if ! fzf_has_custom_color; then
            fzf_args+=(--color="hl:reverse,hl+:bold:reverse,selected-hl:reverse")
        fi
    else
        fzf_args+=(--header "$HEADER")

        if ! fzf_has_custom_color; then
            fzf_args+=(--color="hl:reverse,hl+:bold:reverse")
        fi
    fi

    export TEA_EZA_OPTIONS="$eza_options"

    if [[ "$has_fzf_077" == "true" ]]; then
        popup_opts="$(translate_fzf_tmux_opts "$fzf_tmux_options")"
        fzf_args+=(--popup="$popup_opts")
        result=$(if [[ -n "$init_results" ]]; then printf '%s\n' "$init_results"; fi | fzf "${fzf_args[@]}")
    elif [[ "$run_type" == "attached" ]]; then
        read -ra fzf_tmux_flag_arr <<<"$fzf_tmux_options"
        result=$(if [[ -n "$init_results" ]]; then printf '%s\n' "$init_results"; fi | fzf-tmux "${fzf_tmux_flag_arr[@]}" "${fzf_args[@]}")
    else
        result=$(if [[ -n "$init_results" ]]; then printf '%s\n' "$init_results"; fi | fzf "${fzf_args[@]}")
    fi
fi

[[ -n "$result" ]] || exit 0

if [[ "$result" == *$'\t'* ]]; then
    result="${result##*$'\t'}"
fi

if [[ -n "$home_replacer" ]]; then
    result="${result/#\~\//$HOME/}"
fi

create_and_attach_session "$result"
