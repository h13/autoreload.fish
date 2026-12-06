# autoreload.fish — Auto-reload fish config files on change
# https://github.com/h13/autoreload.fish

if not status is-interactive
    exit
end

# Require Fish 3.1+ (builtin realpath, string escape --style=var)
if not builtin -q realpath
    echo "autoreload.fish requires Fish 3.1+" >&2
    exit
end

set -g __autoreload_version 1.19.2
set -g __autoreload_self (builtin realpath (status filename))
if test -z "$__autoreload_self"
    exit
end

# fish 4.9 made __fish_config_dir read-only, so overriding it (as the test
# suite does to sandbox the plugin) now fails. Capture it once into a
# plugin-owned variable and have every function read that instead.
set -g __autoreload_config_dir $__fish_config_dir

# initialize tracking state
set -g __autoreload_tracked_keys

# take initial snapshot (triggers autoload of __autoreload_snapshot)
__autoreload_snapshot

# Event-bound functions — must be in conf.d (fish does not autoload event handlers)
function __autoreload_check --on-event fish_prompt
    __autoreload_run_check
end

# Fisher lifecycle events
function _autoreload_uninstall --on-event autoreload_uninstall
    __autoreload_cleanup_all
    functions -e _autoreload_uninstall
end
