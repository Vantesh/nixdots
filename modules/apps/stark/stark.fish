complete -c stark -f
complete -c stark -s h -l help -d 'Show help'
complete -c stark -n __fish_use_subcommand -a avatar -d 'Set your avatar from GitHub'
complete -c stark -n '__fish_seen_subcommand_from avatar; and test (count (commandline -opc)) -eq 2' -l clear -d 'Remove your avatar'
complete -c stark -n __fish_use_subcommand -a update -d 'Update Tack pins and check without activating'
set -l update '__fish_seen_subcommand_from update; and not __fish_seen_subcommand_from -- --list'
complete -c stark -n "$update" -a '(stark update --list)'
complete -c stark -n "$update" -l exclude -r -a '(stark update --list)' -d 'Skip a pin or group'
complete -c stark -n "$update" -l list -d 'List pins and groups'
complete -c stark -n __fish_use_subcommand -a build -d 'Build without activating'
complete -c stark -n __fish_use_subcommand -a test -d 'Activate until reboot'
complete -c stark -n __fish_use_subcommand -a boot -d 'Update the system profile and boot menu'
complete -c stark -n __fish_use_subcommand -a switch -d 'Activate and update the system profile and boot menu'
complete -c stark -n __fish_use_subcommand -a config -d 'Inspect installed application configuration'
set -l config '__fish_seen_subcommand_from config; and test (count (commandline -opc)) -eq 2'
complete -c stark -n "$config" -l list -d 'List applications'
complete -c stark -n "$config" -a '(stark config --list)'
complete -c stark -n __fish_use_subcommand -a status -d 'Check system health and checkout'
complete -c stark -n __fish_use_subcommand -a gen -d 'List and manage system generations'
complete -c stark -n __fish_use_subcommand -a storage -d 'Inspect ephemeral root files'

set -l gen '__fish_seen_subcommand_from gen; and test (count (commandline -opc)) -eq 2'
complete -c stark -n "$gen" -a diff -d 'Compare generations (one number compares with previous)'
complete -c stark -n "$gen" -a prune -d 'Keep protected generations and the newest N (minimum and default 5)'
complete -c stark -n '__fish_seen_subcommand_from storage' -l all -d 'Include expected files'

function __stark_generations
    set -l args (commandline -opc)
    stark gen | while read -l number details
        contains -- "$number" $args; or printf '%s\t%s\n' "$number" "$details"
    end
end

complete -c stark -n '__fish_seen_subcommand_from gen; and __fish_seen_subcommand_from diff; and test (count (commandline -opc)) -lt 5' -a '(__stark_generations)'
