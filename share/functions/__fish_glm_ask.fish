# localization: skip(private)
function __fish_glm_ask --description "Ask GLM about a prompt read from stdin"
    if not set -q argv[1]
        echo >&2 "__fish_glm_ask: missing system prompt"
        return 2
    end
    set -l system $argv[1]

    # GLM_CLIENT is an escape hatch for tests and alternative providers.
    # Do not prefix this with `command` so that function names work too.
    if set -q GLM_CLIENT[1]
        $GLM_CLIENT "--system=$system"
        return $status
    end

    if not set -q GLM_API_KEY[1]; or test -z "$GLM_API_KEY"
        echo >&2 "GLM_API_KEY is not set. Set it with: set -Ux GLM_API_KEY <your-key>"
        return 2
    end

    set -l python (__fish_anypython)
    if not set -q python[1]
        echo >&2 "GLM-4-Flash needs Python 3, but none was found in PATH."
        echo >&2 "Install Python 3, or set GLM_CLIENT to an alternative client."
        return 2
    end

    if not status list-files tools/explain | string match -q 'tools/explain/glm_client.py'
        echo >&2 "The bundled GLM client is missing from this fish build."
        echo >&2 "Rebuild fish so that share/tools/explain/glm_client.py is embedded."
        return 2
    end

    # __fish_data_with_directory appends the materialized directory as the
    # final argument, so wrap the invocation in a nested function.
    function __fish_glm_client_run -V python -V system -a dir
        set -lx GLM_API_KEY "$GLM_API_KEY"
        set -lx GLM_API_BASE "$GLM_API_BASE"
        set -lx GLM_MODEL "$GLM_MODEL"
        set -lx GLM_TIMEOUT "$GLM_TIMEOUT"
        $python -I $dir/glm_client.py "--system=$system"
    end
    __fish_data_with_directory tools/explain 'glm_client\.py' __fish_glm_client_run
    set -l st $status
    functions -e __fish_glm_client_run
    return $st
end
