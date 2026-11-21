"""Update only the storage policy block in user-owned AGENTS.md files."""

import sys
from os import fchmod, fchown, fstat, readlink, stat_result
from os.path import samestat
from pathlib import Path
from stat import S_IMODE, S_ISLNK, S_ISREG
from subprocess import run
from tempfile import NamedTemporaryFile

START = b"<!-- stark:storage -->"
END = b"<!-- /stark:storage -->"


def split_block(old: bytes) -> tuple[bytes, bytes]:
    before, _, rest = old.partition(START)
    _, marker, after = rest.partition(END)
    if old.count(START) != 1 or old.count(END) != 1 or not marker:
        raise ValueError("malformed storage markers")
    if (before and not before.endswith(b"\n")) or (after and not after.startswith(b"\n")):
        raise ValueError("inline storage markers")
    return before, after


def merge(old: bytes, policy: bytes | None) -> bytes:
    block = START + b"\n" + policy + END if policy is not None else b""
    if START not in old and END not in old:
        return old + b"\n\n" + block + b"\n" if block else old
    before, after = split_block(old)
    if block:
        return before + block + after
    # Undo the exact separator we append, preserving the user's original trailing newlines.
    if before.endswith(b"\n\n") and after == b"\n":
        return before[:-2]
    return before + after.removeprefix(b"\n")


def update(path: Path, policy: Path, enabled: bool, mv: str) -> None:
    try:
        original = path.lstat()
    except FileNotFoundError:
        if enabled:
            path.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
            path.symlink_to(policy)
        return
    if S_ISREG(original.st_mode) and original.st_nlink == 1:
        update_file(path, policy, enabled, mv, original)
        return
    managed = S_ISLNK(original.st_mode) and readlink(path) == str(policy)
    if enabled and not managed:
        sys.exit(f"Review linked or special instructions before merging: {path}")
    if managed and not enabled:
        if not samestat(original, path.lstat()):
            sys.exit(f"Instructions changed during activation: {path}")
        path.unlink()


def update_file(path: Path, policy: Path, enabled: bool, mv: str, original: stat_result) -> None:
    old = path.read_bytes()
    try:
        new = merge(old, policy.read_bytes() if enabled else None)
    except ValueError as error:
        if enabled:
            sys.exit(f"Review {error}: {path}")
        return
    if old == new:
        return
    changed = f"Instructions changed during activation: {path}"
    if not unchanged(path, original, old):
        sys.exit(changed)
    saved = exchange(path, new, original, mv)
    if not unchanged(saved, original, old):
        sys.exit(f"{changed}. Edits saved at {saved}")
    saved.unlink()


def exchange(path: Path, new: bytes, original: stat_result, mv: str) -> Path:
    saved = None
    replacement = None
    try:
        with NamedTemporaryFile(dir=path.parent, delete=False) as tmp:
            saved = Path(tmp.name)
            fd = tmp.fileno()
            replacement = fstat(fd)
            tmp.write(new)
            tmp.flush()
            if replacement.st_gid != original.st_gid:
                fchown(fd, -1, original.st_gid)
            fchmod(fd, S_IMODE(original.st_mode))
        run([mv, "-T", "--exchange", saved, path], check=True)
    except BaseException:
        # An interrupted exchange may already have put the user's file at saved.
        if saved is not None and (replacement is None or samestat(replacement, saved.lstat())):
            saved.unlink()
        raise
    return saved


def unchanged(path: Path, original: stat_result, old: bytes) -> bool:
    current = path.lstat()
    return (
        samestat(original, current)
        and current.st_nlink == 1
        and current.st_gid == original.st_gid
        and current.st_mode == original.st_mode
        and path.read_bytes() == old
    )


if __name__ == "__main__":
    _, mv, policy, *targets = sys.argv
    for directory, enabled in zip(targets[::2], targets[1::2], strict=True):
        update(Path(directory) / "AGENTS.md", Path(policy), enabled == "true", mv)
