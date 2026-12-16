"""Maintain the local NixOS checkout and system profile."""

import argparse
import fcntl
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import tomllib
from collections.abc import Iterator
from pathlib import Path

ROOT = Path(__file__).parents[3]
PROFILE = Path("/nix/var/nix/profiles/system")
BOOTED = Path("/run/booted-system")
ACTIVE = Path("/run/current-system")
EFIVARS = Path("/sys/firmware/efi/efivars")


def log(message: str) -> None:
    print(f"stark: {message}", file=sys.stderr)


def pick_config() -> str:
    picker = subprocess.run(["tv", "stark-config"], check=False, stdout=subprocess.PIPE, text=True)
    if picker.returncode == 130:
        return ""
    picker.check_returncode()
    return picker.stdout.strip()


def config_files() -> dict[str, list[Path]]:
    config = Path(os.getenv("XDG_CONFIG_HOME") or Path.home() / ".config")
    state = Path(
        os.getenv("NOCTALIA_STATE_HOME")
        or os.getenv("XDG_STATE_HOME")
        or Path.home() / ".local/state"
    )
    files = {
        "fish": [config / "fish/config.fish"],
        "hyprland": sorted((config / "hypr").glob("*.lua")),
        "kitty": [config / "kitty/kitty.conf", config / "kitty/open-actions.conf"],
        "noctalia": [config / "noctalia/config.toml", state / "noctalia/settings.toml"],
    }
    return {name: [path for path in paths if path.is_file()] for name, paths in files.items()}


def inspect_config(app: str | None, list_apps: bool) -> None:
    files = config_files()
    available = [name for name, paths in files.items() if paths]
    if list_apps or (app is None and (not sys.stdout.isatty() or not shutil.which("tv"))):
        for name in available:
            print(name)
        return
    if app is None and available:
        app = pick_config()
    if app:
        print_config(files, app)


def print_config(files: dict[str, list[Path]], app: str) -> None:
    if app not in files:
        sys.exit(f"Unknown app: {app}. Run stark config --list to see installed apps.")
    if not files[app]:
        sys.exit(f"No installed configuration found for {app}.")
    for path in files[app]:
        print(f"==> {path} <==")
        print(path.read_text())


def set_icon(path: str) -> None:
    subprocess.run(
        [
            "busctl",
            "call",
            "org.freedesktop.Accounts",
            f"/org/freedesktop/Accounts/User{os.getuid()}",
            "org.freedesktop.Accounts.User",
            "SetIconFile",
            "s",
            path,
        ],
        check=True,
    )


def avatar(username: str | None, clear: bool) -> None:
    if clear:
        set_icon("")
        return
    if not username or not re.fullmatch(r"[a-zA-Z0-9-]{1,39}", username):
        sys.exit("Expected a GitHub username.")
    with tempfile.TemporaryDirectory() as directory:
        image = Path(directory) / "avatar"
        subprocess.run(
            [
                "curl",
                "--fail",
                "--silent",
                "--show-error",
                "--location",
                "--proto",
                "=https",
                "--max-time",
                "30",
                "--max-filesize",
                "1048576",
                "--output",
                image,
                f"https://github.com/{username}.png?size=256",
            ],
            check=True,
        )
        if not image.read_bytes().startswith((b"\xff\xd8\xff", b"\x89PNG\r\n\x1a\n")):
            sys.exit("Expected a JPEG or PNG avatar from GitHub.")
        set_icon(str(image))


def enter_checkout() -> None:
    checkout = Path(os.environ.get("NH_OS_FLAKE") or ROOT)
    os.chdir(checkout)
    os.environ.pop("TACK_DIR", None)
    for name in subprocess.check_output(
        ["git", "rev-parse", "--local-env-vars"], text=True
    ).split():
        os.environ.pop(name, None)
    paths = subprocess.check_output(
        ["git", "rev-parse", "--show-toplevel", "--absolute-git-dir"], text=True
    ).splitlines()
    if Path(".git").is_symlink() or paths != [str(checkout), str(checkout / ".git")]:
        sys.exit(f"Expected a Git checkout at {checkout}.")


def pins_changed() -> bool:
    return bool(
        subprocess.check_output(["git", "status", "--porcelain", "-unormal", "--", ".tack/"])
    )


def update_pins(names: list[str], exclude: list[str], list_pins: bool = False) -> None:
    enter_checkout()
    if list_pins:
        groups = tomllib.loads(Path(".tack/pins.toml").read_text())["inputs"]
        for group, pins in groups.items():
            print(group, *pins, sep="\n")
        return
    if pins_changed():
        sys.exit("Commit or stash changes in .tack/ before updating.")
    log("Updating Tack pins…")
    flags = [f"--exclude={name}" for name in exclude]
    subprocess.run(["nix", "develop", "-c", "tack", "update", *flags, *names], check=True)
    changes = subprocess.check_output(
        ["git", "status", "--short", "-uno", "--", ".", ":(exclude).tack"], text=True
    )
    if changes:
        log(f"Checking with these local changes:\n{changes.rstrip()}")
    elif not pins_changed() and checkout_deployed():
        log("Pins unchanged and checkout already deployed.")
        return
    subprocess.run(["git", "--no-pager", "diff", "HEAD", "--", ".tack/"], check=True)
    log("Checking the updated configuration…")
    subprocess.run(["nix", "flake", "check", "-L"], check=True)
    log("Checks passed. Review changes, then run stark boot or stark switch.")


def checkout_deployed() -> bool:
    return (
        ACTIVE.samefile(PROFILE)
        and source_revision(ACTIVE)
        == subprocess.check_output(["git", "rev-parse", "HEAD"], text=True).strip()
    )


def rebuild(mode: str) -> None:
    enter_checkout()
    log(f"Running nh os {mode}…")
    subprocess.run(["nh", "os", mode, "--diff", "full", "."], check=True)
    if mode == "build":
        log("Build complete. No activation.")
    else:
        system_status()


def system_generations() -> tuple[dict[int, Path], int]:
    generations = {
        int(match[1]): link
        for link in PROFILE.parent.glob("system-*-link")
        if (match := re.fullmatch(r"system-([1-9][0-9]*)-link", link.name))
    }
    if not generations:
        sys.exit("No system generations found.")
    profile = PROFILE.parent / PROFILE.readlink()
    for number, link in generations.items():
        if link == profile:
            return dict(sorted(generations.items())), number
    sys.exit("Unexpected system profile link.")


def generation_roles(generations: dict[int, Path], profile: int) -> dict[int, list[str]]:
    active = ACTIVE.resolve(strict=True)
    booted = BOOTED.resolve(strict=True)
    roles = {}
    for number, link in generations.items():
        target = link.resolve(strict=True)
        roles[number] = []
        if number == profile:
            roles[number].append("profile")
        if target == active:
            roles[number].append("active")
        if target == booted:
            roles[number].append("booted")
    return roles


def list_generations() -> None:
    generations, profile = system_generations()
    roles = generation_roles(generations, profile)
    for number, link in generations.items():
        date = time.strftime("%Y-%m-%d %H:%M", time.localtime(link.lstat().st_mtime))
        print(f"{number}\t{date}  {', '.join(roles[number])}".rstrip())


def diff(numbers: list[int]) -> None:
    generations, profile = system_generations()
    if len(numbers) > 2 or not all(n in generations for n in numbers):
        sys.exit("Specify up to two existing generations. See: stark gen")
    if len(numbers) < 2:
        selected = numbers[0] if numbers else profile
        ids = list(generations)
        index = ids.index(selected)
        if not index:
            if numbers:
                print("Oldest generation")
                return
            sys.exit("No previous system generation.")
        numbers = [ids[index - 1], selected]
    paths = [generations[n].resolve(strict=True) for n in numbers]
    subprocess.run(["dix", "diff", "--full", *paths], check=True)


def efi_overrides() -> str | None:
    try:
        variables = os.listdir(EFIVARS)
    except OSError:
        return "unavailable"
    if not variables or not EFIVARS.is_mount():
        return "unavailable"
    names = ("LoaderEntryDefault", "LoaderEntryOneShot", "LoaderEntryPreferred")
    guid = "4a67b082-0a4c-41cf-b6c7-440b29bb8c4f"
    return ", ".join(name for name in names if f"{name}-{guid}" in variables) or None


def prune_candidates(keep: int) -> dict[str, Path]:
    if overrides := efi_overrides():
        sys.exit(f"Cannot prune. EFI boot entry overrides: {overrides}.")
    generations, profile = system_generations()
    roles = generation_roles(generations, profile)
    return {str(n): generations[n].readlink() for n in list(roles)[:-keep] if not roles[n]}


def wait_for_gc() -> None:
    # A GC already scanning profiles may have missed the new roots.
    with (PROFILE.parent.parent / "gc.lock").open("a+") as lock:
        fcntl.flock(lock, fcntl.LOCK_SH)


def delete_generations(remove: dict[str, Path], keep: int, backup: Path) -> None:
    # Nix scans profiles recursively. Hard-link the symlinks to keep their dates too.
    try:
        for number in remove:
            link = PROFILE.with_name(f"system-{number}-link")
            os.link(link, backup / link.name, follow_symlinks=False)
        wait_for_gc()
        if prune_candidates(keep) != remove:
            sys.exit("Generations changed. Run prune again.")
        subprocess.run(
            ["nix-env", "--profile", PROFILE, "--delete-generations", *remove], check=True
        )
        subprocess.run([PROFILE / "bin/switch-to-configuration", "boot"], check=True)
    except BaseException:
        for saved in backup.iterdir():
            link = PROFILE.with_name(saved.name)
            if not link.is_symlink() or link.readlink() != saved.readlink():
                os.link(saved, link, follow_symlinks=False)
        wait_for_gc()
        shutil.rmtree(backup)
        log("Generations preserved. Verify the boot menu before rebooting.")
        raise
    shutil.rmtree(backup)


def prune(keep: int) -> None:
    if keep < 5:
        sys.exit("Keep at least five generations.")
    backup = PROFILE.parent / ".stark-prune"
    blocked = (
        f"{backup} exists. Wait for any running prune to finish. "
        "If interrupted, follow .github/docs/recovery.md#recover-an-interrupted-prune."
    )
    if backup.exists(follow_symlinks=False):
        sys.exit(blocked)
    remove = prune_candidates(keep)
    if not remove:
        print("Nothing to prune.")
        return
    if os.geteuid() != 0:
        os.execvp("sudo", ["sudo", sys.executable, "-I", __file__, "gen", "prune", str(keep)])
    if input(f"Delete system generations {', '.join(remove)}? [y/N] ").lower() != "y":
        sys.exit("Cancelled.")
    try:
        backup.mkdir()
    except FileExistsError:
        sys.exit(blocked)
    delete_generations(remove, keep, backup)


def failed_units(scope: str) -> str:
    result = subprocess.run(
        ["systemctl", f"--{scope}", "--failed", "--plain", "--no-legend", "--no-pager"],
        check=False,
        capture_output=True,
        text=True,
    )
    if result.returncode:
        return "unavailable"
    return (
        ", ".join(line.split()[0] for line in result.stdout.splitlines() if line.strip()) or "none"
    )


def kernel_changed() -> bool:
    if (BOOTED / "kernel-params").read_bytes() != (ACTIVE / "kernel-params").read_bytes():
        return True
    return any(
        (BOOTED / part).resolve() != (ACTIVE / part).resolve()
        for part in ("kernel", "initrd", "kernel-modules")
    )


def source_revision(system: Path) -> str:
    try:
        return (system / "stark-source").read_text().strip()
    except (OSError, UnicodeError):
        return "unknown"


def deployed_source(system: Path) -> str:
    label, _, digest = source_revision(system).partition(":sha256-")
    if label.endswith("-dirty"):
        label = f"{label[:12]}-dirty"
    if digest:
        return f"{label}:{digest[:12]}"
    return label[:12] or "unknown"


def print_generations(roles: dict[int, list[str]]) -> None:
    summary = " | ".join(f"{n} ({', '.join(tags)})" for n, tags in roles.items() if tags)
    print("Generations:", summary)
    if not any("active" in tags for tags in roles.values()):
        print("Active system: temporary (no matching generation)")
    sources: dict[str, list[str]] = {}
    for role, system in (("active", ACTIVE), ("booted", BOOTED), ("profile", PROFILE)):
        sources.setdefault(deployed_source(system), []).append(role)
    print("Sources:", " | ".join(f"{'/'.join(tags)} {src}" for src, tags in sources.items()))


def system_status() -> None:
    generations, number = system_generations()
    roles = generation_roles(generations, number)
    print_generations(roles)
    if "active" not in roles[number]:
        print("The Nix profile differs from the active system.")
    print("EFI boot entry overrides:", efi_overrides() or "none")
    print("Kernel changes since boot (active system):", "yes" if kernel_changed() else "no")
    for scope in ("system", "user"):
        print(f"Failed {scope} units:", failed_units(scope))


def status() -> None:
    system_status()
    enter_checkout()
    branch, *changes = subprocess.check_output(["git", "status", "-sb"], text=True).splitlines()
    print(f"Checkout: {branch.removeprefix('## ')} ({len(changes)} changes)")
    if pins_changed():
        print("Update blocked: commit or stash changes in .tack/")


EXPECTED_FILES = {
    "/etc/.clean",
    "/etc/.updated",
    "/etc/NIXOS",
    "/etc/brave/policies/managed/noctalia-color.json",
    "/etc/fwupd/fwupd.conf",
    "/etc/logrotate.conf",
    "/etc/resolv.conf",
    "/etc/sudoers",
    "/root/.cache/nix/binary-cache-v8.sqlite",
    "/var/.updated",
    "/var/lib/lastlog/lastlog2.db",
    "/var/lib/logrotate.status",
    "/var/lib/systemd/catalog/database",
    "/var/lib/systemd/tpm2-srk-public-key.pem",
    "/var/lib/systemd/tpm2-srk-public-key.tpm2b_public",
}


def root_files(exclude: tuple[str, ...]) -> Iterator[tuple[str, bytes]]:
    if subprocess.check_output(["findmnt", "-nr", "-M", "/", "-o", "FSTYPE"]).strip() != b"tmpfs":
        sys.exit("Expected a tmpfs root.")
    find = ["sudo", "find", "/", "-xdev"]
    for path in exclude:
        find.extend(["-path", path, "-prune", "-o"])
    files = subprocess.check_output([*find, "-type", "f", "-printf", r"%D %s %p\0"])
    # -xdev skips mounted directories but still reports file mounts like /etc/machine-id.
    root = f"{Path('/').stat().st_dev} ".encode()
    for entry in files.split(b"\0"):
        if not entry.startswith(root):
            continue
        size, name = entry.removeprefix(root).split(b" ", 1)
        yield os.fsdecode(name), size


def storage(show_all: bool) -> None:
    """List unexpected files on the ephemeral root."""
    state = json.loads((ROOT / "installer/state.json").read_text())
    expected = EXPECTED_FILES.union(
        "/" + p for p in state["requiredMutable"] + state["optionalMutable"]
    )
    placeholders = {"/etc/wpa_supplicant/imperative.conf", "/usr/sbin/nft"}
    exclude = () if show_all else ("/tmp", "/var/cache", "/var/log")
    paths = []
    for path, size in root_files(exclude):
        placeholder = size == b"0" and path in placeholders
        if show_all or (path not in expected and not placeholder):
            paths.append(path)
    if paths:
        print(*sorted(paths), sep="\n")
    elif not show_all:
        print("No unexpected files on the ephemeral root.")


def command_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(prog="stark", description=__doc__)
    commands = parser.add_subparsers(required=True)
    icon = commands.add_parser("avatar", help="Set your avatar from GitHub or clear it")
    source = icon.add_mutually_exclusive_group(required=True)
    source.add_argument("username", nargs="?", help="GitHub username")
    source.add_argument("--clear", action="store_true", help="Remove your avatar")
    icon.set_defaults(run=avatar)
    config = commands.add_parser("config", help="Inspect installed application configuration")
    config.add_argument("app", nargs="?", help="Application name (default: browse with Television)")
    config.add_argument("--list", dest="list_apps", action="store_true", help="List applications")
    config.set_defaults(run=inspect_config)
    for mode, description in {
        "build": "Build NixOS without activating",
        "test": "Activate NixOS until reboot",
        "boot": "Update the system profile and boot menu",
        "switch": "Activate NixOS and update the system profile and boot menu",
    }.items():
        commands.add_parser(mode, help=description).set_defaults(run=rebuild, mode=mode)
    update = commands.add_parser("update", help="Update Tack pins and check without activating")
    update.add_argument("names", nargs="*", metavar="NAME", help="Pins or groups (default: all)")
    update.add_argument(
        "--exclude", action="append", default=[], metavar="NAME", help="Skip a pin or group"
    )
    update.add_argument(
        "--list", dest="list_pins", action="store_true", help="List pins and groups"
    )
    update.set_defaults(run=update_pins)
    commands.add_parser(
        "status", help="Check generations, sources, boot overrides, failed units and checkout"
    ).set_defaults(run=status)
    files = commands.add_parser("storage", help=storage.__doc__)
    files.add_argument("--all", dest="show_all", action="store_true", help="Include expected files")
    files.set_defaults(run=storage)
    gen = commands.add_parser("gen", help="List and manage system generations")
    gen.set_defaults(run=list_generations)
    actions = gen.add_subparsers()
    compare = actions.add_parser(
        "diff", help="Compare two generations or a selected generation with its predecessor"
    )
    compare.add_argument("numbers", type=int, nargs="*", metavar="GEN")
    compare.set_defaults(run=diff)
    clean = actions.add_parser("prune", help="Keep the latest N and protected generations")
    clean.add_argument(
        "keep",
        type=int,
        metavar="N",
        nargs="?",
        default=5,
        help="Newest to keep (minimum and default: 5)",
    )
    clean.set_defaults(run=prune)
    return parser


def main() -> None:
    try:
        args = vars(command_parser().parse_args())
        args.pop("run")(**args)
    except KeyboardInterrupt:
        log("Cancelled.")
        sys.exit(130)
    except EOFError:
        log("Cancelled: input closed.")
        sys.exit(1)
    except subprocess.CalledProcessError as error:
        code = error.returncode
        if code < 0:
            code = 128 - code
        if code == 130:
            log("Cancelled.")
        else:
            log(f"{Path(error.cmd[0]).name} failed (exit {code}).")
        sys.exit(code)
    except (OSError, tomllib.TOMLDecodeError) as error:
        log(str(error))
        sys.exit(1)


if __name__ == "__main__":
    main()
