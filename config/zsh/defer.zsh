#!/bin/zsh

# Deno
if [[ -z ${DENO_JOBS-} ]]; then
    _cpu_count() {
        if command -v getconf >/dev/null; then
            getconf _NPROCESSORS_ONLN
        elif command -v nproc >/dev/null; then
            nproc
        elif [[ "$OSTYPE" == darwin* ]]; then
            sysctl -n hw.ncpu
        else echo 1; fi
    }

    export DENO_JOBS=$(($(_cpu_count) + 1))
    unfunction _cpu_count
fi

_zsh_source_cached() {
    local name=$1 bin=$2
    shift 2
    local cache="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/${name}.zsh"
    local resolved=${bin:A}
    local marker="# bin: ${resolved}"
    local cached_marker=

    if [[ -r $cache ]]; then
        IFS= read -r cached_marker < "$cache"
        if [[ $cached_marker == $marker && ! $resolved -nt $cache ]]; then
            source "$cache"
            return 0
        fi
    fi

    local tmp="${cache}.tmp.$$" out
    if out="$("$@")"; then
        if ! { mkdir -p "${cache:h}" 2>/dev/null &&
            print -r -- "$marker"$'\n'"$out" >| "$tmp" 2>/dev/null &&
            mv -f "$tmp" "$cache" 2>/dev/null; }; then
            rm -f "$tmp" 2>/dev/null
        fi
        eval "$out"
    fi
}

# Go
export GO111MODULE="on"

# less
export LESSHISTFILE='-'

# irb
export IRBRC="$XDG_CONFIG_HOME/irb/irbrc"

# Python
export PYTHONSTARTUP="$XDG_CONFIG_HOME/python/startup.py"

# pylint
export PYLINTHOME="$XDG_CACHE_HOME/pylint"

# SQLite3
export SQLITE_HISTORY="$XDG_STATE_HOME/sqlite_history"

# MySQL
export MYSQL_HISTFILE="$XDG_STATE_HOME/mysql_history"

# PostgreSQL
export PSQL_HISTORY="$XDG_STATE_HOME/psql_history"

# ripgrep
export RIPGREP_CONFIG_PATH="$XDG_CONFIG_HOME/ripgrep/config"

# tealdeer
export TEALDEER_CONFIG_DIR="$XDG_CONFIG_HOME/tealdeer"

# GPG
export GPG_TTY=$TTY
export GNUPGHOME="$XDG_CONFIG_HOME/gnupg"

function git-by-tmux-fzf() {
    local root r
    root=$(ghq root) || return $?

    r=$(
        ghq list | fzf --tmux 90% \
            --preview-window="right,40%" \
            --layout=reverse \
            --bind='tab:down,shift-tab:up,btab:up' \
            --preview="git -C '$root/{}' log --color=always"
    )
    local fzf_status=$?
    ((fzf_status == 0)) || return $fzf_status

    [[ -n "$r" ]] || return 1
    print -r -- "$root/$r"
}

function gg() {
    local mode="$1" dir
    dir="$(git-by-tmux-fzf)" || return $?

    if [[ -z "$mode" ]]; then
        builtin cd -- "$dir"
        return 0
    fi

    local url repo
    url="$(git -C "$dir" remote get-url origin 2>/dev/null)" || url=""
    if [[ -n "$url" ]]; then
        repo="${url:t}"
        repo="${repo%.git}"
    else
        repo="${dir:t}"
    fi

    local branch
    branch="$(
        git -C "$dir" symbolic-ref --quiet --short HEAD 2>/dev/null ||
            git -C "$dir" rev-parse --short HEAD 2>/dev/null
    )"
    [[ -n "$branch" ]] || branch="unknown"

    local win
    win="${repo}:${branch}"

    local owner=""
    if [[ "$url" == (#b)(*)[:/]([^/:]##)/([^/ ]##)(.git|) ]]; then
        owner="$match[2]"
    fi

    local suffix
    if command -v shasum >/dev/null 2>&1; then
        suffix="$(print -rn -- "$dir" | shasum | cut -c1-6)"
    elif command -v sha1sum >/dev/null 2>&1; then
        suffix="$(print -rn -- "$dir" | sha1sum | cut -c1-6)"
    else
        suffix="$(print -rn -- "$dir" | openssl dgst -sha1 | awk '{print $2}' | cut -c1-6)"
    fi

    local sess_key sess
    if [[ -n "$owner" ]]; then
        sess_key="${owner}_${repo}"
    else
        sess_key="${dir:h:t}_${repo}"
    fi
    sess="${sess_key//[^A-Za-z0-9_-]/_}_${suffix}"

    local in_tmux=0
    [[ -n "$TMUX" ]] && in_tmux=1

    ensure_session() {
        tmux has-session -t "$sess" 2>/dev/null && return 0
        tmux new-session -d -c "$dir" -s "$sess" -n "$win"
    }

    goto_session() {
        if ((in_tmux)); then
            tmux switch-client -t "$sess"
        else
            tmux attach -t "$sess"
        fi
    }

    case "$mode" in
    s | session)
        ensure_session && goto_session
        ;;
    w | window)
        if ((in_tmux)); then
            tmux new-window -c "$dir" -n "$win"
        else
            ensure_session && goto_session
        fi
        ;;
    *)
        print -u2 -- "usage: gg [s|w]   (no args: cd)"
        return 2
        ;;
    esac
}

if (( ${+commands[git]} && ${+commands[git-wt]} )); then
    _zsh_source_cached git-wt-init "$commands[git-wt]" "$commands[git-wt]" --init zsh
elif (( ${+commands[git]} )); then
    eval "$(git wt --init zsh)"
fi

function git-wtx() {
    local target
    target="$(
        git wt |
            tail -n +2 |
            fzf --tmux 90% --ansi --exit-0 --layout=reverse --info=hidden --no-multi \
                --preview-window='right,40%' \
                --bind='tab:down,shift-tab:up,btab:up' \
                --preview='echo {} | awk '\''{print $NF}'\'' | xargs git show --color=always' |
            awk '{print $(NF-1)}'
    )" || return $?
    [[ -n "$target" ]] || return 1
    git wt "$target"
}

function awsc() {
    local src=$(aws-vault list --profiles | fzf --tmux 90%)
    echo "
Vim にすれば...
生産性向上！
健康！
将来安定！
幸福度UP！
                  ⠀⠀⠀⠀⠀⠀⢠⣾⣿⠷⠒⠛⠉⠛⠓⠦⣤⣶⣳⣆⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⣠⠖⢦⡀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢀⣴⣻⠽⠀⢀⣠⡔⣦⣄⠀⠰⣟⢻⡁⠉⢳⡄⠀⠀⠀⠀⠀⠀⠀⠀
⠸⠉⠙⠲⢷⣄⡈⠳⣄⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢀⣾⡿⠁⣠⠖⠋⠘⣇⡇⠈⠳⡄⠘⢷⣷⠀⠀⢹⡄⠀⠀⠀⠀⠀⠀⠀
⠨⠷⣶⡦⢄⡈⠑⢦⡈⢧⡀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⣾⡿⢡⡼⣓⠁⠀⠀⢿⣿⠒⠢⢽⡄⠀⠸⣧⠀⠀⢻⡀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠉⠙⠒⠯⢤⣽⡀⠉⠲⣄⠀⠀⠀⠀⠀⠀⠀⡼⢹⠇⣾⠻⣁⡟⠀⠀⠀⠻⢾⣉⡾⣷⠠⢐⣿⡆⠂⠀⢳⡀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠈⠑⠦⡀⠑⢄⠀⠀⢀⣀⡼⢁⣾⣿⡏⠀⠀⢠⠤⣤⣀⡀⠀⠉⠀⢸⣼⣿⣿⣷⠸⡀⠈⢧⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠈⠳⣄⠳⣾⣿⣿⣷⣼⡭⣿⣧⡀⠀⡼⠀⠀⢸⠀⠀⠀⢀⣼⣿⣿⠟⢻⡀⣧⠀⠘⣇⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠈⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣦⣇⠀⠀⢸⠀⣀⣠⣾⣿⡟⠁⠀⠈⡇⢸⡄⠀⢹⡆⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠹⣿⣿⣿⣿⣿⣿⣿⣿⡿⠉⣛⣿⣯⠿⣻⡿⠛⢿⣿⠓⠀⠀⠀⣇⠈⣇⠀⠈⣿⡀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⡼⠉⣽⡹⣏⣟⣻⣿⣷⢴⡿⢩⣿⡞⠹⡄⠀⠀⣹⣇⠀⠀⠀⣟⠀⢿⠀⢃⠸⣧⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢰⠃⢰⣯⢳⡝⣦⢻⣿⢏⡾⠁⢸⠀⠷⢶⠿⣿⣿⣿⣿⠀⠀⢀⣏⠰⠌⠀⠸⡐⡽⡄⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⡞⠀⣾⢧⡻⣜⡧⠟⠛⣾⠁⢀⡿⠒⠎⢦⢹⣿⣿⣿⣿⣧⠀⢰⡇⠨⢀⡐⠀⡇⣝⣳⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢸⠃⢀⡿⣧⣛⣾⢿⡄⢀⣽⣠⣏⠀⠢⠄⡈⢺⣿⣿⣿⣿⣿⡆⣸⠃⠀⡀⢧⠀⢸⢰⠽⡆
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⣼⢠⠊⣹⢧⢯⡽⣮⢿⣿⣿⣿⣿⣧⣀⣤⣴⣿⣿⣯⣿⢿⣿⣿⡿⠀⠁⡀⢸⠆⢸⣹⢚⣷
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⣯⡏⠀⣿⣛⡮⣗⠿⣦⣽⠛⠿⣿⣿⣿⣿⣿⢻⣿⣷⣿⣿⣿⣿⢃⡀⠁⡀⢸⢣⠸⡜⣷⢺
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢻⠀⢸⢸⡿⡼⣭⡻⣵⡿⣯⣙⢚⣧⣴⠒⣋⣡⣴⣟⠳⠴⢿⣿⣾⠀⠠⠀⡼⢣⢸⡕⣻⣿
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢸⡄⢸⡇⠏⣷⡳⡽⢶⡟⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⠀⠀⠘⠀⣯⡄⠀⠄⣏⣛⢦⠽⣱⣟
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠈⢷⡘⣿⣄⢹⣳⡽⠋⠀⢻⣿⣿⣿⣿⣿⣿⣿⣿⣿⡇⠀⠀⠀⠹⣶⠀⢸⢣⡝⢮⡹⣥⡟
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠈⢷⣼⡹⢾⠏⠀⠀⠀⢸⣿⣿⣿⣿⣿⣿⣿⣿⣿⠁⠀⠀⠀⠀⠙⢧⣜⡳⣚⢧⢳⡽⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠉⠻⢿⠂⠀⠀⠀⠈⣿⣿⣿⣿⣿⣿⣿⣿⠏⠀⠀⠀⠀⠀⠀⠀⢹⢶⡙⣮⠟⠁⠀
⠀⠀    ⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠈⠻⠿⢛⡿⠿⠿⠋⠀⠀⠀⠀⠀⠀⠀⠀⢸⡧⠟⠁⠀⠀⠀
"
    [ -n "$src" ] && aws-vault exec "$src" "$@"
}

function cdd() {
    local directory=$(
        fd -t d |
            fzf --tmux 90%
    )
    [ -n "$directory" ] && cd $directory
}

## キーバインド

bindkey '^[' _ghq-fzf
function _ghq-fzf() {
    local repository=$(ghq list --full-path --vcs git | fzf --tmux 90%)
    if [ -n "$repository" ]; then
        BUFFER="cd \"$repository\""
        zle accept-line
    fi

    zle -R -c
}
zle -N _ghq-fzf

## エイリアス

# sudo の後のコマンドでエイリアスを有効にする
alias sudo='sudo '

# グローバルエイリアス
alias -g L='| less'
alias -g G='| grep'

# C で標準出力をクリップボードにコピーする
# mollifier delta blog : http://mollifier.hatenablog.com/entry/20100317/p1
if (( ${+commands[pbcopy]} )); then
    # Mac
    alias -g C='| pbcopy'
elif (( ${+commands[xsel]} )); then
    # Linux
    alias -g C='| xsel --input --clipboard'
elif (( ${+commands[putclip]} )); then
    # Cygwin
    alias -g C='| putclip'
fi

# tar
tgz() {
    env COPYFILE_DISABLE=1 tar zcvf "$1" --exclude=".DS_Store" "${@:2}"
}

# ls color
if [[ -r /proc/version && $(</proc/version) == *(Microsoft|WSL)* ]]; then
    LS_COLORS="${LS_COLORS}:ow=01;34"
    export LS_COLORS
fi

if (( ${+commands[brew]} )); then
    _brew_site_functions="${HOMEBREW_PREFIX:-${commands[brew]:h:h}}/share/zsh/site-functions"
    if [[ -d $_brew_site_functions ]] && (( ! ${fpath[(Ie)$_brew_site_functions]} )); then
        fpath=("$_brew_site_functions" $fpath)
    fi
    unset _brew_site_functions
fi

# Zoxide
(( ${+commands[zoxide]} )) && _zsh_source_cached zoxide-init "$commands[zoxide]" zoxide init zsh

# fzf
[ -f ~/.fzf.zsh ] && source ~/.fzf.zsh
(( ${+commands[fzf]} )) && _zsh_source_cached fzf-init "$commands[fzf]" fzf --zsh

unfunction _zsh_source_cached

# anyframe
autoload -Uz anyframe-init && anyframe-init

if ((${+TMUX} && $+commands[tmux])); then
    VISUAL='tmux display-popup -E -h 70% -w 70% -d '#{pane_current_path}' nvim'
else
    VISUAL='nvim'
fi
export VISUAL FCEDIT=$VISUAL

autoload -Uz edit-command-line
zle -N edit-command-line

bindkey -M vicmd 'jj' edit-command-line
bindkey -M viins 'jj' edit-command-line

# zacrs
source "$ZDOTDIR/plugins/zacrs/zsh-autocomplete-rs.plugin.zsh"
