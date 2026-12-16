complete -c stark -f
complete -c stark -s h -l help -d 'Show help'
complete -c stark -n __fish_use_subcommand -a build -d 'Build without activating'
complete -c stark -n __fish_use_subcommand -a test -d 'Activate until reboot'
complete -c stark -n __fish_use_subcommand -a boot -d 'Update the system profile and boot menu'
complete -c stark -n __fish_use_subcommand -a switch -d 'Activate and update the system profile and boot menu'
complete -c stark -n __fish_use_subcommand -a status -d 'Check system health and checkout'
complete -c stark -n __fish_use_subcommand -a gen -d 'List and manage system generations'

set -l gen '__fish_seen_subcommand_from gen; and test (count (commandline -opc)) -eq 2'
complete -c stark -n "$gen" -a diff -d 'Compare generations (one number compares with previous)'

function __stark_generations
    set -l args (commandline -opc)
    stark gen | while read -l number details
        contains -- "$number" $args; or printf '%s\t%s\n' "$number" "$details"
    end
end

complete -c stark -n '__fish_seen_subcommand_from gen; and __fish_seen_subcommand_from diff; and test (count (commandline -opc)) -lt 5' -a '(__stark_generations)'
