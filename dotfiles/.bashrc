[[ $- != *i* ]] && return

HISTSIZE=10000
HISTFILESIZE=20000
HISTCONTROL=ignoreboth:erasedups
shopt -s histappend checkwinsize

export AI_PROVIDER="kilocode"
export AI_ROTATE_PROVIDERS="kilocode,powerbrain,pollinations,isou"

if [ "${EUID:-$(id -u)}" -eq 0 ]; then
    printf '\033]11;#2b0b0e\007'
    trap 'printf "\033]111\007"' EXIT
fi

ssh() {
    printf '\033]11;#2b0b0e\007'
    command ssh "$@"
    local rc=$?
    printf '\033]111\007'
    return "$rc"
}

alias ls='ls --color=auto'
alias ll='ls -lah --color=auto'
alias la='ls -A --color=auto'
alias l='ls -CF'
alias rm='rm -i'
alias cp='cp -iv'
alias mv='mv -iv'
alias grep='grep --color=auto'
alias fgrep='fgrep --color=auto'
alias egrep='egrep --color=auto'
alias cls='clear'
alias quit='exit'
alias e='micro'
alias cekssd='sudo smartctl -a /dev/nvme0n1 | grep -E "Temperature:|Percentage Used:|Data Units Written:|Power On Hours:"'
alias trimssd='sudo fstrim -av'
alias ip4='ip -4 -br addr'
alias ports='ss -tulpn'
alias ping1='ping -c 4 1.1.1.1'
alias rdp='rdp-winpro --pick'

ai() {
    local pp="Anda asisten teknis ringkas untuk pengguna Artix Linux (dinit, labwc Wayland, footclient), administrator Windows Pro dan Dynamics AX 2012, serta diagnostik jaringan IT Support. Jawab ringkas dalam Bahasa Indonesia."
    if [ ! -t 0 ]; then
        ai-ask "$@"
    elif [ "$#" -eq 0 ]; then
        tgpt --provider "$AI_PROVIDER" --rotate "$AI_ROTATE_PROVIDERS" -i --preprompt "$pp"
    else
        tgpt --provider "$AI_PROVIDER" --rotate "$AI_ROTATE_PROVIDERS" -q -w --preprompt "$pp" "$*" | tr -d '\r'
    fi
}

aicmd() {
    [ "$#" -eq 0 ] && return 1
    local cmd
    cmd=$(tgpt --provider "$AI_PROVIDER" --rotate "$AI_ROTATE_PROVIDERS" -s -q "$*" < /dev/null 2>/dev/null | tr -d '\r' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//;/^$/d' | head -n1)
    if [ -n "$cmd" ]; then
        printf '%s\n' "$cmd"
        if [ -n "${WAYLAND_DISPLAY:-}" ] && command -v wl-copy >/dev/null 2>&1; then
            printf '%s' "$cmd" | wl-copy
        fi
    fi
}

if command -v fd >/dev/null 2>&1; then
    export FZF_DEFAULT_COMMAND='fd --type f --hidden --exclude .git'
    export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
fi
if command -v fzf >/dev/null 2>&1; then
    eval "$(fzf --bash)"
fi
if command -v zoxide >/dev/null 2>&1; then
    eval "$(zoxide init bash)"
fi
if command -v direnv >/dev/null 2>&1; then
    eval "$(direnv hook bash)"
fi

__cmd_timer_start() {
    [ -n "${COMP_LINE:-}" ] && return
    case "$BASH_COMMAND" in
        __cmd_timer_stop*) return ;;
    esac
    if [ -z "${__cmd_t0:-}" ]; then
        __cmd_t0=$SECONDS
        __cmd_last="$BASH_COMMAND"
    fi
}

__cmd_timer_stop() {
    local rc=$?
    if [ -n "${__cmd_t0:-}" ]; then
        local dt=$((SECONDS - __cmd_t0))
        if [ "$dt" -ge 10 ] && [ -n "${WAYLAND_DISPLAY:-}" ]; then
            notify-send -a "Terminal" -r 990 -t 4500 "Selesai (${dt}s, exit $rc)" "${__cmd_last}"
            pw-play /usr/share/sounds/freedesktop/stereo/complete.oga >/dev/null 2>&1 &
        fi
        unset __cmd_t0 __cmd_last
    fi
}

trap '__cmd_timer_start' DEBUG
PROMPT_COMMAND="__cmd_timer_stop${PROMPT_COMMAND:+;$PROMPT_COMMAND}"

PS1='\[\033[01;32m\]\u@\h\[\033[00m\]:\[\033[01;34m\]\w\[\033[00m\]\$ '
export PATH="$HOME/.cargo/bin:$PATH"
