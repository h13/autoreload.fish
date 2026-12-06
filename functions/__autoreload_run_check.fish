function __autoreload_run_check
    # A shell started on an older release keeps that release's conf.d state
    # while fisher swaps these autoloaded functions underneath it.
    set -q __autoreload_config_dir; or set -g __autoreload_config_dir $__fish_config_dir

    if __autoreload_is_disabled
        return
    end
    __autoreload_debug "checking "(count $__autoreload_files)" files"

    set -l _changed
    set -l _deleted

    # Phase 1: separate existing vs deleted files (builtins only, zero forks)
    set -l _existing
    set -l _saved
    # Index by counter, not `seq`: BSD seq prints "1 0" for `seq 0`.
    set -l i 0
    for file in $__autoreload_files
        set i (math $i + 1)
        if test -f $file
            set -a _existing $file
            set -a _saved $__autoreload_mtimes[$i]
        else
            set -a _deleted $file
        end
    end

    # Phase 2: batch mtime check — single fork for tracked files + conf.d directory
    set -l _conf_d_dir $__autoreload_config_dir/conf.d
    set -l _all_mtimes (__autoreload_mtime $_existing $_conf_d_dir)
    set -l _existing_count (count $_existing)
    set -l _expected (math $_existing_count + 1)
    set -l current_conf_d_mtime

    if test (count $_all_mtimes) -eq $_expected
        set -l i 0
        for file in $_existing
            set i (math $i + 1)
            if test "$_all_mtimes[$i]" != "$_saved[$i]"
                if __autoreload_is_excluded $file
                    continue
                end
                __autoreload_debug "changed: "(__autoreload_basename $file)
                set -a _changed $file
            end
        end
        set current_conf_d_mtime $_all_mtimes[-1]
    else
        # Race condition fallback: file vanished between test -f and stat
        __autoreload_debug "stat count mismatch, falling back to per-file check"
        set -l i 0
        for file in $_existing
            set i (math $i + 1)
            set -l _mt (__autoreload_mtime $file)
            if test -n "$_mt"; and test "$_mt" != "$_saved[$i]"
                if __autoreload_is_excluded $file
                    continue
                end
                __autoreload_debug "changed: "(__autoreload_basename $file)
                set -a _changed $file
            end
        end
        set current_conf_d_mtime (__autoreload_mtime $_conf_d_dir)
    end

    # detect config.fish creation (not in conf.d, needs separate check)
    set -l config_file $__autoreload_config_dir/config.fish
    if test -f $config_file; and not __autoreload_is_excluded $config_file; and not contains -- $config_file $__autoreload_files
        __autoreload_debug "new: config.fish"
        set -a _changed $config_file
    end

    # detect new files in conf.d only when directory mtime changed
    if test "$current_conf_d_mtime" != "$__autoreload_conf_d_mtime"
        set -g __autoreload_conf_d_mtime $current_conf_d_mtime
        set -l _discovered (__autoreload_conf_files)
        for file in $_discovered
            if test "$file" = "$config_file"
                continue
            end
            if not contains -- $file $__autoreload_files
                __autoreload_debug "new: "(__autoreload_basename $file)
                set -a _changed $file
            end
        end
    end

    if not set -q _deleted[1]; and not set -q _changed[1]
        return
    end
    if set -q _deleted[1]
        __autoreload_handle_deleted $_deleted
    end
    if set -q _changed[1]
        __autoreload_handle_changed $_changed
    end
    __autoreload_snapshot
end
