#
# ~/.bashrc
#

# Source the single PATH definition before the interactive guard so non-interactive
# shells (SSH commands, login shells, and agents) resolve installed tools.
if [[ ":$PATH:" != *":$HOME/.local/share/mise/shims:"* && -r "$HOME/.config/environment.d/10-path.conf" ]]; then
        # shellcheck source=/dev/null
        source "$HOME/.config/environment.d/10-path.conf"
        export PATH
fi

export EDITOR="code --wait"
export VISUAL="$EDITOR"
export FZF_DEFAULT_COMMAND='rg --files --ignore-vcs --hidden'
export MISE_PIN=1
export DOCKER_HOST="unix://${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/podman/podman.sock"

# Stop here for non-interactive shells so scp/rsync never see stray output.
[[ $- != *i* ]] && return

# History
HISTSIZE=100000
HISTFILESIZE=100000
HISTCONTROL=ignoreboth:erasedups
shopt -s histappend checkwinsize

# Readline: prefix history search on Up/Down & case-insensitive completion
bind '"\e[A": history-search-backward'
bind '"\e[B": history-search-forward'
bind 'set completion-ignore-case on'

# fzf
command -v fzf >/dev/null 2>&1 && eval "$(fzf --bash)"

# Tools
command -v zoxide >/dev/null 2>&1 && eval "$(zoxide init bash)"
command -v mise   >/dev/null 2>&1 && eval "$(mise activate bash)"

# Aliases
alias la='ls -lahF --color=auto'
alias ls='ls --color=auto'
alias grep='grep --color=auto'

# Git aliases (Oh My Zsh git plugin subset)
alias gst='git status'
alias ga='git add'
alias gd='git diff'
alias gco='git checkout'
alias gfa='git fetch --all --tags --prune --jobs=10'
alias glog='git log --oneline --decorate --graph'
alias gcam='git commit --all --message'
alias gcmsg='git commit --message'
alias 'gc!'='git commit --verbose --amend'
alias 'gca!'='git commit --verbose --all --amend'

_git_current_branch() {
        git symbolic-ref --short HEAD 2>/dev/null || git rev-parse --short HEAD 2>/dev/null
}
ggp() {
        if (( $# == 0 )); then
                git push origin "$(_git_current_branch)"
        else
                git push origin "$@"
        fi
}
ggl() {
        if (( $# == 0 )); then
                git pull origin "$(_git_current_branch)"
        else
                git pull origin "$@"
        fi
}

# Prompt (blue cwd + git ref/dirty dot/ahead count + green/red status symbol)
_git_prompt_ref() {
        local ref head_sha line sha msg target tag_sha
        ref=$(git symbolic-ref --short -q HEAD 2>/dev/null)
        if [[ -n "$ref" ]]; then
                printf '%s' "$ref"
                return
        fi

        head_sha=$(git rev-parse --verify -q HEAD 2>/dev/null) || return

        # Prefer the exact tag used to check out when multiple tags point to HEAD
        while IFS= read -r line; do
                sha=${line%% *}
                msg=${line#* }
                [[ "$sha" != "$head_sha" ]] && break
                if [[ "$msg" == "checkout: moving from "*' to '* ]]; then
                        target=${msg##* to }
                        target=${target#refs/tags/}
                        tag_sha=$(git rev-parse --verify -q "refs/tags/${target}^{commit}" 2>/dev/null)
                        if [[ -n "$tag_sha" && "$tag_sha" == "$head_sha" ]]; then
                                printf '%s' "$target"
                                return
                        fi
                        break
                fi
        done < <(git log -g -n 10 --format='%H %gs' HEAD 2>/dev/null)

        # Fallback: exact tag on HEAD, otherwise short commit hash
        ref=$(git describe --tags --exact-match HEAD 2>/dev/null)
        if [[ -n "$ref" ]]; then
                printf '%s' "$ref"
                return
        fi

        git rev-parse --short HEAD 2>/dev/null
}

_set_ps1() {
        local status=$?
        local sym_color='\[\e[32m\]'
        (( status != 0 )) && sym_color='\[\e[31m\]'

        local git_part=""
        if [[ "$(git rev-parse --is-inside-work-tree 2>/dev/null)" == "true" ]]; then
                local ref
                ref=$(_git_prompt_ref)
                if [[ -n "$ref" ]]; then
                        local dirty="" ahead="" line count=0
                        # Git emits branch headers before any changed paths.
                        while IFS= read -r line; do
                                case "$line" in
                                        "# branch.ab +"*)
                                                count=${line#*+}
                                                count=${count%% *}
                                                ;;
                                        "# "*) ;;
                                        *) dirty='\[\e[33m\]•'; break ;;
                                esac
                        done < <(git status --porcelain=v2 --branch --ahead-behind 2>/dev/null)
                        [[ $count =~ ^[1-9][0-9]*$ ]] && ahead=" \[\e[36m\]↑${count}"
                        git_part=" \[\e[90m\]${ref}${dirty}${ahead}\[\e[0m\]"
                fi
        fi

        PS1="\[\e[34m\]\w${git_part} ${sym_color}\$\[\e[0m\] "
}
PROMPT_COMMAND="_set_ps1${PROMPT_COMMAND:+; $PROMPT_COMMAND}"
