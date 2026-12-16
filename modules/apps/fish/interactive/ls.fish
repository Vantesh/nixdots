function ls --wraps=lez
    if isatty stdout
        command lez --group-directories-first --short-nix $argv
    else
        command ls $argv
    end
end
