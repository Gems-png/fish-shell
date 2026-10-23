complete -c check -f
complete -c check -s h -l help -d "Show help"
complete -c check -l save -r -F -d "Write the Markdown report to this path"
complete -c check -l no-save -d "Do not write a Markdown report"
complete -c check -l command -x -a '(__fish_complete_command)' -d "Diagnose this command instead of the previous one"
complete -c check -l status -x -a '0 1 2 127 130' -d "Exit status to diagnose"
