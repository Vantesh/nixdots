function restore -d "Move a named or latest backup into place" --argument filename
    if test (count $argv) -ne 1; or test -z "$filename"; or string match -qr '\n' -- "$filename"
        echo "Usage: restore <filename>" >&2
        return 1
    end

    set filename (string replace -r '/+$' '' -- "$filename")
    if test -z "$filename"
        echo "Error: Refusing to restore the filesystem root." >&2
        return 1
    end

    set -l dir (command dirname -- "$filename")
    set -l base (command basename -- "$filename")
    set -l backup
    set -l timestamp '\d{4}-\d{2}-\d{2}-\d{2}:\d{2}:\d{2}'
    if string match -qr -- "\\.bak\\.$timestamp\$" "$base"
        set backup "$filename"
        set base (string replace -r "\\.bak\\.$timestamp\$" '' -- "$base")
    end
    if test -z "$base"; or contains -- "$base" . ..
        echo "Error: Use an explicit file or directory name." >&2
        return 1
    end
    set filename "$dir/$base"

    if test -z "$backup"
        for candidate in "$dir/$base.bak."*
            string match -qr '\n' -- "$candidate"; and continue
            set -l suffix (string replace -- "$dir/$base.bak." '' "$candidate")
            if string match -qr -- "^$timestamp\$" "$suffix"
                set backup "$candidate"
            end
        end
    end
    if not test -e "$backup"; and not test -L "$backup"
        echo "Error: No backup found for '$filename'." >&2
        return 1
    end

    set -l staging (command mktemp -d -- "$dir/.restore.XXXXXXXXXX")
    or return 1
    if test -e "$filename"; or test -L "$filename"
        if not command mv -T -- "$filename" "$staging/original"
            echo "Error: Could not move the existing destination; backup preserved." >&2
            command rmdir -- "$staging"
            return 1
        end
    end

    if not command mv -T --update=none-fail -- "$backup" "$filename"
        echo "Error: Could not install restored content; backup preserved." >&2
        if test -e "$staging/original"; or test -L "$staging/original"
            if not command mv -T --update=none-fail -- "$staging/original" "$filename"
                echo "Error: Could not roll back; original retained at '$staging/original'." >&2
                return 1
            end
        end
        command rmdir -- "$staging"
        return 1
    end

    if not command rm -rf -- "$staging"
        echo "Error: Content restored, but could not remove '$staging'." >&2
        return 1
    end

    echo "Restore complete."
end
