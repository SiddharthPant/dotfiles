# /etc/skel/.bashrc
#
# This file is sourced by all *interactive* bash shells on startup,
# including some apparently interactive shells such as scp and rcp
# that can't tolerate any output.  So make sure this doesn't display
# anything or bad things will happen !

# Test for an interactive shell.  There is no need to set anything
# past this point for scp and rcp, and it's important to refrain from
# outputting anything in those cases.
if [[ $- != *i* ]] ; then
        # Shell is non-interactive.  Be done now!
        return
fi

# PATH (prepend without duplicates)
for _dir in "$HOME/.cargo/bin" "$HOME/.pi/agent/bin" "$HOME/.local/bin"; do
        if [[ -d "$_dir" && ":$PATH:" != *":$_dir:"* ]]; then
                export PATH="$_dir:$PATH"
        fi
done
unset _dir

# Environment
export EDITOR="nvim"
export VISUAL="nvim"
export FZF_DEFAULT_COMMAND='rg --files --ignore-vcs --hidden'
export MISE_PIN=1

# History
HISTSIZE=100000
HISTFILESIZE=100000
HISTCONTROL=ignoreboth:erasedups
shopt -s histappend checkwinsize

# Readline: prefix history search on Up/Down & case-insensitive completion
bind '"\e[A": history-search-backward'
bind '"\e[B": history-search-forward'
bind 'set completion-ignore-case on'

# fzf (Gentoo paths)
[[ -r /usr/share/bash-completion/completions/fzf ]] && source /usr/share/bash-completion/completions/fzf
[[ -r /usr/share/fzf/key-bindings.bash ]] && source /usr/share/fzf/key-bindings.bash

# Tools
command -v zoxide >/dev/null 2>&1 && eval "$(zoxide init bash)"
command -v mise   >/dev/null 2>&1 && eval "$(mise activate bash)"

# Aliases
alias la='ls -lahF --color=auto'

# Prompt (blue cwd + green/red status symbol)
_set_ps1() {
        local status=$?
        local sym_color='\[\e[32m\]'
        (( status != 0 )) && sym_color='\[\e[31m\]'
        PS1="\[\e[34m\]\w ${sym_color}\$\[\e[0m\] "
}
PROMPT_COMMAND="_set_ps1${PROMPT_COMMAND:+; $PROMPT_COMMAND}"

# Podman rootless Docker-compatible socket
export DOCKER_HOST="unix://${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/podman/podman.sock"
