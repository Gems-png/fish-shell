complete -c explain -f
complete -c explain -s h -l help -d "Show help"
complete -c explain -l save -r -F -d "Write the Markdown report to this path"
complete -c explain -l no-save -d "Do not write a Markdown report"
complete -c explain -l buffer -d "Explain the current command line"
complete -c explain -l command -x -a '(__fish_complete_command)' -d "Explain this command"
