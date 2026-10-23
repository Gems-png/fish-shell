# localization: skip(private)
function __fish_glm_md_fence --description "Print a Markdown code fence longer than any backtick run in the input"
    set -l longest 0
    for run in (string match -ra '`+' -- $argv)
        set -l len (string length -- $run)
        if test $len -gt $longest
            set longest $len
        end
    end
    set -l width (math $longest + 1)
    if test $width -lt 3
        set width 3
    end
    string repeat -n $width '`'
end
