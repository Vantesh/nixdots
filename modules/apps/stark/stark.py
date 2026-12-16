"""Maintain the local NixOS checkout and system profile."""

import argparse
import re
import subprocess
import sys
import time
import tomllib
from pathlib import Path

ROOT = Path(__file__).parents[3]
PROFILE = Path("/nix/var/nix/profiles/system")
BOOTED = Path("/run/booted-system")
ACTIVE = Path("/run/current-system")
EFIVARS = Path("/sys/firmware/efi/efivars")


def log(message: str) -> None:
    print(f"stark: {message}", file=sys.stderr)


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


def command_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(prog="stark", description=__doc__)
    commands = parser.add_subparsers(required=True)
    gen = commands.add_parser("gen", help="List and manage system generations")
    gen.set_defaults(run=list_generations)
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
