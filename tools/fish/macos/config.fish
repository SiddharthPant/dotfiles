# The following lines were added by Docker Desktop to add commands to your PATH.
export PATH="$PATH:/Users/sid/.docker/bin"
# End of Docker Desktop section.

# SSH clients such as Windows OpenSSH send no locale, and without one tmux
# assumes a non-UTF-8 terminal and draws every non-ASCII character as "_".
set -q LANG; or set -gx LANG en_IN.UTF-8

# Environment shared with the macOS Zsh setup.
set -gx EDITOR "code -w"
set -gx VISUAL $EDITOR
set -gx FZF_DEFAULT_COMMAND 'rg --files --ignore-vcs --hidden'

# Raise the open-file soft limit from macOS's default of 256; parallel test
# suites that open many sockets (database pools, NATS) run out otherwise.
ulimit -S -n 1048576

# Keep the effective macOS paths reproducible without relying on universal
# fish_user_paths state. fish_add_path ignores directories that do not exist.
fish_add_path --global \
    /opt/homebrew/bin \
    /opt/homebrew/sbin \
    /opt/homebrew/opt/make/libexec/gnubin \
    /usr/local/bin \
    $HOME/.local/bin \
    $HOME/.cargo/bin \
    "$HOME/Library/Application Support/Herd/bin" \
    "$HOME/Library/Application Support/JetBrains/Toolbox/scripts" \
    $HOME/.rd/bin \
    /Users/Shared/DBngin/postgresql/17.0/bin \
    /Users/Shared/DBngin/mysql/8.4.2/bin \
    $HOME/.lmstudio/bin

# This socket appears while the corresponding local MySQL service is running.
set -gx MYSQL_UNIX_PORT /tmp/mysql_3306.sock

if test -d "$HOME/Library/Application Support/Herd/config/php/84"
    set -gx HERD_PHP_84_INI_SCAN_DIR "$HOME/Library/Application Support/Herd/config/php/84/"
end

/Users/sid/.local/bin/mise activate fish | source

if status is-interactive
    set -g fish_greeting

    zoxide init fish | source

    fzf_configure_bindings --history=
    bind \cr history-pager

    abbr --add --global a 'php artisan'
    abbr --add --global chrome '/Applications/Google\ Chrome.app/Contents/MacOS/Google\ Chrome'
    abbr --add --global meld '/Applications/Meld.app/Contents/MacOS/Meld'
end

set -Ux MISE_PIN 1

# opencode
fish_add_path /Users/sid/.opencode/bin


# Added by Antigravity CLI installer
set -gx PATH "/Users/sid/.local/bin" $PATH

# >>> grok installer >>>
fish_add_path $HOME/.grok/bin
# <<< grok installer <<<
