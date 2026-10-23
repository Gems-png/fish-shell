# localization: skip(private)
function __fish_glm_report --description "Write a Markdown report for explain/check"
    argparse kind= command= system= user= answer-file= status= pipestatus= signal= duration= save= no-save -- $argv
    or return 2

    if not set -q _flag_kind[1]; or not set -q _flag_command[1]
        or not set -q _flag_system[1]; or not set -q _flag_user[1]
        or not set -q _flag_answer_file[1]
        echo >&2 "__fish_glm_report: internal error: missing required argument"
        return 2
    end

    if set -q _flag_save[1]; and set -q _flag_no_save[1]
        echo >&2 "__fish_glm_report: --save and --no-save are mutually exclusive"
        return 1
    end

    if set -q _flag_no_save[1]
        return 0
    end

    set -l timestamp (date +%Y%m%d-%H%M%S 2>/dev/null)
    if not set -q timestamp[1]
        set timestamp (random)
    end

    set -l path
    set -l explicit_save false
    if set -q _flag_save[1]
        set explicit_save true
        set path $_flag_save[1]
        if test -z "$path"
            echo >&2 "__fish_glm_report: --save requires a path"
            return 1
        end
        if not path is -d (path dirname -- $path)
            echo >&2 "__fish_glm_report: directory does not exist: "(path dirname -- $path)
            return 1
        end
    else
        if set -q fish_private_mode[1]; and test -n "$fish_private_mode"
            echo >&2 "Not saving the report: private mode is enabled."
            return 0
        end
        set -l cache_dir (__fish_make_cache_dir explain)
        if not set -q cache_dir[1]
            echo >&2 "Could not create the report cache directory."
            return 0
        end
        set -l slug (string replace -ra '[^A-Za-z0-9_.-]' '_' -- $_flag_command[1] |
            string sub -l 40)
        set path "$cache_dir/$timestamp-$_flag_kind-$slug.md"
    end

    set -l model glm-4-flash
    if set -q GLM_MODEL[1]; and test -n "$GLM_MODEL"
        set model $GLM_MODEL
    end
    set -l fence (__fish_glm_md_fence -- $_flag_command[1])

    set -l old_umask (umask)
    umask 077
    begin
        printf '# fish %s report\n\n' $_flag_kind
        printf '%s\n' "- 生成时间: $timestamp"
        printf '%s\n' "- 类型: $_flag_kind"
        printf '%s\n' "- 当前目录: $PWD"
        printf '%s\n' "- fish 版本: $version"
        printf '%s\n' "- fish 路径: "(status fish-path)
        printf '%s\n' "- 模型: $model"
        if set -q _flag_status[1]
            printf '%s\n' "- 退出状态: $_flag_status[1]"
        end
        if set -q _flag_pipestatus[1]
            printf '%s\n' "- 管道状态: $_flag_pipestatus[1]"
        end
        if set -q _flag_signal[1]
            printf '%s\n' "- 终止信号: $_flag_signal[1]"
        end
        if set -q _flag_duration[1]
            printf '%s\n' "- 运行时长: $_flag_duration[1] ms"
        end
        printf '\n## 命令\n\n%s%s\n%s\n%s\n\n' $fence fish $_flag_command[1] $fence
        printf '## 系统提示词\n\n%s\n\n' $_flag_system[1]
        printf '## 用户提示词\n\n%s\n\n' $_flag_user[1]
        printf '## 模型回答\n\n'
        command cat -- $_flag_answer_file[1]
    end >$path
    set -l write_status $status
    umask $old_umask
    command chmod 600 $path 2>/dev/null

    if test $write_status -ne 0
        echo >&2 "Could not write the report to $path"
        if $explicit_save
            return 1
        end
        return 0
    end

    echo >&2 "Saved to $path"
    return 0
end
