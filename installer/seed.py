"""Initialize the newly installed encrypted pool before its first boot."""

import argparse
import json
import os
import re
import subprocess
import tempfile
import uuid
from pathlib import Path

STATE = json.loads(Path(__file__).with_name("state.json").read_text())
POOL_DEVICE = Path("/dev/pool/root")
SWAP_DEVICE = Path("/dev/pool/swap")


def output(*args):
    return subprocess.check_output(args, text=True).strip()


def login_name(value):
    if (
        not isinstance(value, str)
        or not re.fullmatch(r"[a-z_][a-z0-9_-]{0,30}", value)
        or value == "root"
    ):
        raise ValueError("Invalid login name.")
    return value


def require(ok, reason):
    if not ok:
        raise SystemExit(reason)


def mount_source(path, filesystem, fsroot):
    fs, root, source = output("findmnt", "-nrv", "-M", path, "-o", "FSTYPE,FSROOT,SOURCE").split()
    if (fs, root) != (filesystem, fsroot):
        raise ValueError(f"Wrong mount: {path}")
    return source


def check_pool_mount(path, subvol):
    source = mount_source(path, "btrfs", subvol)
    if not POOL_DEVICE.samefile(source):
        raise ValueError(f"Unexpected pool volume at {path}")
    return source


def check_target_mounts(target):
    mount_source(target, "tmpfs", "/")
    check_pool_mount(target / "home", "/@home")
    return check_pool_mount(target / "nix", "/@nix")


def check_account(root, user):
    home = root / "home" / user
    entries = [line.split(":") for line in (root / "etc/passwd").read_text().splitlines()]
    (account,) = [row for row in entries if row[0] == user]
    uid = int(account[2])
    require(
        uid > 0
        and account[5] == "/home/" + user
        and home.resolve() == home
        and home.is_dir()
        and home.stat().st_uid == uid,
        "Wrong home",
    )
    shadow = root / "etc/shadow"
    info = shadow.lstat()
    require(
        info.st_uid == 0 and f"{info.st_mode & 0o7777:o}" in STATE["shadowModes"], "Unsafe shadow"
    )
    require(
        any(line.startswith(user + ":$") for line in shadow.read_text().splitlines()),
        "Missing password",
    )


def state_paths(root):
    required = STATE["requiredMutable"] + STATE["requiredPersistent"]
    mid = root / "etc/machine-id"
    if mid.exists() and mid.stat().st_size:
        require(re.fullmatch("[0-9a-f]{32}", mid.read_text().strip()), "Invalid machine ID")
    else:
        required.remove("etc/machine-id")
    optional = STATE["optionalMutable"] + STATE["optionalPersistent"]
    required.extend(name for name in optional if (root / name).exists())
    for name in required:
        path = root / name
        require(
            path.resolve() == path and path.is_file() and path.stat().st_size,
            f"Missing or unsafe {name}",
        )
    return required


def directory_mode(mode):
    if not isinstance(mode, str) or not re.fullmatch("[0-7]{3,4}", mode):
        raise ValueError(f"Invalid directory mode: {mode!r}")
    return int(mode, 8)


def relative_directory(name):
    if (
        not isinstance(name, str)
        or "\0" in name
        or any(part in ("", ".", "..") for part in name.split("/"))
    ):
        raise ValueError(f"Invalid relative directory: {name!r}")
    return name


def persistence_directories(manifest):
    directories = json.loads(manifest.read_text())
    if not isinstance(directories, dict) or not directories:
        raise ValueError("Missing persistence directories")
    modes = {}
    for name, mode in directories.items():
        if not name.startswith("/"):
            raise ValueError(f"Expected absolute persistence directory: {name!r}")
        modes[relative_directory(name[1:])] = directory_mode(mode)
    return modes


def seed(root, top, user, manifest):
    check_pool_mount(top, "/")
    persist = top / "@persist"
    tmp = top / "@tmp"
    for path in (persist, tmp):
        require(path.resolve() == path and not any(path.iterdir()), f"Collision: {path}")
        output("btrfs", "subvolume", "show", path)
    check_account(root, user)
    required = state_paths(root)
    directories = persistence_directories(manifest)
    for name in [*directories, "var/tmp"]:
        path = root / name
        require(path.resolve() == path and (not path.exists() or path.is_dir()), f"Unsafe /{name}")
    print("Seed @persist and @tmp:", *directories, *required, sep="\n")
    old_tmp = root / "var/tmp"
    if old_tmp.exists():
        output("cp", "-a", "--", f"{old_tmp}/.", tmp)
    os.chown(tmp, 0, 0)
    tmp.chmod(0o1777)
    copy_state(root, persist, directories, required)
    swap_bytes = int(output("lsblk", "-bdno", "SIZE", SWAP_DEVICE))
    (persist / "installation.json").write_text(json.dumps({"swapBytes": swap_bytes}) + "\n")
    if "etc/machine-id" not in required:
        (persist / "etc/machine-id").write_text(uuid.uuid4().hex + "\n")
        required.append("etc/machine-id")
    (persist / ".required").write_text("\n".join(required) + "\n")


def copy_state(root, persist, directories, required):
    persist.chmod(0o700)
    for name in [*directories, *required]:
        src = root / name
        dst = persist / name
        if dst.exists():
            continue
        dst.parent.mkdir(parents=True, exist_ok=True)
        if src.exists():
            output("cp", "-a", src, dst)
        else:
            dst.mkdir(mode=directories[name])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("user", type=login_name)
    parser.add_argument("target", type=Path)
    parser.add_argument("manifest", type=Path)
    args = parser.parse_args()
    device = check_target_mounts(args.target)
    require("crypt" in output("lsblk", "-snro", "TYPE", device).split(), "Expected encrypted pool")
    tmp = tempfile.mkdtemp(dir="/run")
    try:
        output("mount", "-o", "subvolid=5,nodiscard", device, tmp)
        try:
            seed(args.target, Path(tmp), args.user, args.manifest)
        finally:
            output("umount", tmp)
    finally:
        os.rmdir(tmp)
