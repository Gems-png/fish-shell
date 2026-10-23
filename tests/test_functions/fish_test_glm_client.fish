function fish_test_glm_client
    argparse system= -- $argv
    or return 2
    # A command substitution would read /dev/null instead of stdin, so use read.
    set -l input
    read -z input
    if set -q TMPDIR[1]
        printf '%s' $input >$TMPDIR/mock-user.txt
        printf '%s' $_flag_system >$TMPDIR/mock-system.txt
    end
    if string match -q -- '*FAIL*' $input
        echo "mock client: simulated failure" >&2
        return 3
    end
    printf 'MOCK ANSWER\n'
end
