import json
import os
import shlex
import subprocess
from importlib.machinery import SourceFileLoader
from pathlib import Path
from types import ModuleType
from unittest.mock import Mock

import pytest

SCRIPT = Path(__file__).resolve().parents[1] / "install"


@pytest.fixture
def installer():
    module = ModuleType("install")
    module.__file__ = str(SCRIPT)
    SourceFileLoader("install", str(SCRIPT)).exec_module(module)
    return module


def write_host(host):
    host.mkdir(parents=True)
    for name in ("default.nix", "hardware.nix"):
        (host / name).write_text("{}\n")


def test_login_name_length(installer):
    assert installer.seed.login_name("a" * 31) == "a" * 31
    with pytest.raises(ValueError, match="Invalid login name"):
        installer.seed.login_name("a" * 32)


def test_host_discovery_requires_a_complete_local_host(installer, tmp_path):
    host = tmp_path / "atlas"
    write_host(host)
    assert installer.valid_host(host)
    (tmp_path / "link").symlink_to(host)
    assert not installer.valid_host(tmp_path / "link")
    (host / "hardware.nix").unlink()
    assert not installer.valid_host(host)
    (host / "hardware.nix").symlink_to("default.nix")
    assert not installer.valid_host(host)


@pytest.fixture
def saved_host(installer, tmp_path, monkeypatch):
    repo = tmp_path / "repo"
    repo.mkdir()
    monkeypatch.chdir(repo)
    monkeypatch.setenv("GIT_CONFIG_GLOBAL", "/dev/null")
    monkeypatch.setenv("GIT_CONFIG_NOSYSTEM", "1")
    installer.run("git", "init", "-qb", "main")
    saved = Path("hosts/orion")
    write_host(saved)
    Path(".gitignore").write_text("*.ignored\n")
    installer.run("git", "add", ".")
    installer.run(
        "git", "-c", "user.email=test@example.org", "-c", "user.name=Test", "commit", "-qm", "main"
    )

    # Use local trees as Nix archive sources, but run the real Git commands.
    real_output = installer.seed.output

    def output(*args):
        if args[0] == "nix":
            return json.dumps({"path": str(Path(args[-1]).resolve())})
        return real_output(*args)

    monkeypatch.setattr(installer.seed, "output", output)
    return saved


@pytest.mark.parametrize("change", ["modified", "staged", "untracked"])
def test_checkout_rejects_selected_host_changes(installer, saved_host, change):
    name = "extra.nix" if change == "untracked" else "hardware.nix"
    (saved_host / name).write_text("changed")
    if change == "staged":
        installer.run("git", "add", saved_host)
    with (
        pytest.raises(ValueError, match="hosts/orion differs from local main"),
        installer.checkout_archive(saved_host),
    ):
        pytest.fail("Archived a different host")


def test_checkout_accepts_unrelated_and_ignored_changes(installer, saved_host):
    (saved_host / "local.ignored").touch()
    Path(".gitignore").write_text("*.ignored\n*.tmp\n")
    with installer.checkout_archive(saved_host) as (_, clone, added):
        assert not added
        assert installer.valid_host(clone / saved_host)


def test_checkout_uses_main_plus_new_host_and_never_overwrites(
    installer, saved_host, tmp_path, monkeypatch
):
    (saved_host / "default.nix").write_text("uncommitted")
    Path("private").touch()
    with pytest.raises(ValueError, match="Host already exists"):
        installer.create_host("orion")

    new = Path("hosts/atlas")
    write_host(new)
    installer.run("git", "add", "-N", new)
    popen = subprocess.Popen

    def extract(args, **kwargs):
        shell = shlex.split(args[-1])
        return popen(shell[-3:], env=os.environ | {"HOME": str(tmp_path)}, **kwargs)

    with installer.checkout_archive(new) as (_, clone, added):
        assert added
        monkeypatch.setattr(subprocess, "Popen", extract)
        installer.deliver_checkout("/target", "alice", clone)
        checkout = tmp_path / "Projects/stark"
        assert (checkout / ".git/index").is_file()
        assert (checkout / saved_host / "default.nix").read_text() == "{}\n"
        assert installer.valid_host(checkout / new)
        assert not (checkout / "private").exists()
        (checkout / "keep").touch()
        with pytest.raises(subprocess.CalledProcessError):
            installer.deliver_checkout("/target", "alice", clone)
        assert (checkout / "keep").exists()


@pytest.fixture
def probe_output(installer, monkeypatch):
    output = Mock()
    monkeypatch.setattr(installer.seed, "output", output)
    return output


def disk_usage(disk_fs=None, part_fs=None, mount=None, child="part"):
    return json.dumps(
        {
            "blockdevices": [
                {"path": "/dev/mock", "type": "disk", "fstype": disk_fs, "mountpoints": [None]},
                {"path": "/dev/mock1", "type": child, "fstype": part_fs, "mountpoints": [mount]},
            ]
        }
    )


@pytest.mark.parametrize(
    "child,mount", [("part", "/checkout"), ("part", "[SWAP]"), ("crypt", None)]
)
def test_busy_drive_is_ineligible(installer, probe_output, child, mount):
    installer.block_devices = lambda *_: [{"type": "disk", "size": 1}]
    probe_output.return_value = disk_usage(child=child, mount=mount)
    with pytest.raises(ValueError, match="mounts, active swap or dependent devices"):
        installer.check_target(Path("/dev/mock"))


@pytest.mark.parametrize("member", ["LVM2_member", "zfs_member"])
@pytest.mark.parametrize("where", ["disk", "part", "probe"])
def test_shared_storage_is_ineligible(installer, probe_output, member, where):
    installer.block_devices = lambda *_: [{"type": "disk", "size": 1}]
    usage = disk_usage(member if where == "disk" else None, member if where == "part" else None)
    signatures = [{"type": member}] if where == "probe" else []
    probe_output.side_effect = [usage, json.dumps({"signatures": signatures})]
    with pytest.raises(ValueError, match="LVM or ZFS member"):
        installer.check_target(Path("/dev/mock"))
    probe_output.assert_called_with(
        "sudo", "wipefs", "--json", "--output", "TYPE", "--", "/dev/mock", "/dev/mock1"
    )


def test_signature_probe_fails_closed(installer, probe_output):
    installer.block_devices = lambda *_: [{"type": "disk", "size": 1}]
    probe_output.side_effect = [disk_usage(), subprocess.CalledProcessError(1, "wipefs")]
    with pytest.raises(subprocess.CalledProcessError):
        installer.check_target(Path("/dev/mock"))


def test_disk_discovery_reports_each_rejected_drive(installer, capsys):
    aliases = {Path("/dev/a"): Path("/by-id/busy"), Path("/dev/b"): Path("/by-id/failed")}
    installer.disk_aliases = lambda: aliases
    installer.block_devices = lambda *_: [
        {"name": "/dev/a", "type": "disk"},
        {"name": "/dev/b", "type": "disk"},
        {"name": "/dev/c", "type": "disk"},
        {"name": "/dev/c1", "type": "part"},
    ]
    installer.check_target = Mock(
        side_effect=[ValueError("Active swap"), subprocess.CalledProcessError(1, "wipefs")]
    )
    with pytest.raises(ValueError, match="No eligible whole drives"):
        installer.choose_disk()
    busy, failed, missing = capsys.readouterr().err.splitlines()
    assert "Skipping /by-id/busy: Active swap" in busy
    assert "Skipping /by-id/failed:" in failed and "wipefs" in failed
    assert missing == "Skipping /dev/c: no persistent ID."


def test_lvm_discovery_requires_a_successful_report_without_pool(
    installer, monkeypatch, probe_output
):
    monkeypatch.setattr(installer.platform, "machine", lambda: "x86_64")
    installer.Path = Mock()
    monkeypatch.setattr(installer.os.path, "lexists", lambda _: False)
    groups = [{"vg_name": "other-pool"}]
    probe_output.return_value = json.dumps({"report": [{"vg": groups}]})
    installer.check_install_prerequisites()
    probe_output.assert_called_once_with("sudo", "vgs", "--reportformat", "json", "-o", "vg_name")

    groups.append({"vg_name": "pool"})
    probe_output.return_value = json.dumps({"report": [{"vg": groups}]})
    with pytest.raises(ValueError, match="volume group pool"):
        installer.check_install_prerequisites()
    probe_output.return_value = ""
    with pytest.raises(ValueError):
        installer.check_install_prerequisites()
    probe_output.side_effect = subprocess.CalledProcessError(5, "vgs")
    with pytest.raises(subprocess.CalledProcessError):
        installer.check_install_prerequisites()


@pytest.mark.parametrize(
    ("fault", "message"),
    [
        ("layout", "Target changed"),
        ("sizes", "Invalid install plan sizes"),
        ("small", "at least 84 GiB"),
        ("conflict", "atlas-luks"),
        ("script", "Missing executable Disko script"),
        ("manifest", "missing its persistence manifest"),
        ("mode", "Invalid directory mode"),
        ("path", "Invalid relative directory"),
        ("cancel", "Installation cancelled"),
        ("replaced", "identity changed"),
        ("member", "LVM or ZFS member"),
    ],
)
def test_refuses_unsafe_or_unconfirmed_erase(
    installer, tmp_path, monkeypatch, probe_output, fault, message, capsys
):
    disk = tmp_path / "disk"
    identity = {
        "type": "disk",
        "size": 84 * installer.GIB - (1 if fault == "small" else 0),
        "maj:min": "1:0",
        "disk-seq": 1,
        "model": "test",
        "serial": "123",
    }
    after_build = identity | {"disk-seq": 2} if fault == "replaced" else identity
    installer.block_devices = Mock(side_effect=[[identity], [after_build]])
    parent = "/dev/other" if fault == "conflict" else str(disk)
    part = {"path": "part2", "partlabel": "atlas-luks", "pkname": parent}
    if fault != "manifest":
        manifest = tmp_path / installer.MANIFEST
        manifest.parent.mkdir(parents=True)
        path = "/../srv" if fault == "path" else "/var/lib/nixos"
        manifest.write_text(json.dumps({path: "0788" if fault == "mode" else "0755"}))

    plan = {
        "target": "/dev/other" if fault == "layout" else str(disk),
        "system": tmp_path,
        "script": tmp_path / "missing" if fault == "script" else SCRIPT,
        "builds": ["system.drv^out", "disko.drv^out"],
        "sizesGiB": {"swap": 32, "esp": 5, "minimum": 37 if fault == "sizes" else 84},
        "labels": {"luks": "atlas-luks"},
    }

    partitions = json.dumps({"blockdevices": [part]})
    signatures = json.dumps({"signatures": [{"type": "ext4"}]})
    final = disk_usage(part_fs="zfs_member" if fault == "member" else "ext4")
    probe_output.side_effect = [disk_usage(), signatures, partitions, final, signatures]
    installer.run = Mock()
    installer.check_install_prerequisites = lambda: None
    prompt = Mock(return_value="no" if fault == "cancel" else "ERASE")
    monkeypatch.setattr("builtins.input", prompt)
    with pytest.raises(ValueError, match=message):
        installer.confirm_target("atlas", disk, identity, plan, tmp_path, "", tmp_path / "out")
    if fault in ("cancel", "replaced", "member"):
        prompt.assert_called_once_with(f"Type ERASE to erase {disk}: ")
        assert "EFI: 5 GiB; encrypted swap: 32 GiB" in capsys.readouterr().out
    else:
        prompt.assert_not_called()


@pytest.mark.parametrize(
    ("wrong", "message"),
    [
        ("root", "Wrong mount: /target"),
        ("home", "Wrong mount: /target/home"),
        ("nix", "Wrong mount: /target/nix"),
        ("other_pool", "Unexpected pool volume at /target/home"),
        ("boot", "/dev/vdb1 is not on the selected drive"),
        ("pool", "pool-root is not on the selected drive"),
        ("swap", "/dev/pool/swap is not on the selected drive"),
        ("unencrypted", "/dev/pool/swap is not on the selected drive"),
        ("inactive", "Expected active swap"),
    ],
)
def test_refuses_wrong_mounts_before_writing(installer, tmp_path, monkeypatch, wrong, message):
    pool = tmp_path / "pool-root"
    pool.touch()
    monkeypatch.setattr(installer.seed, "POOL_DEVICE", pool)
    esp = "/dev/vdb1" if wrong == "boot" else "/dev/vda1"
    mounts = {
        "/target": "tmpfs / tmpfs",
        "/target/home": f"btrfs /@home {pool}",
        "/target/nix": f"btrfs /@nix {pool}",
        "/target/boot": f"vfat / {esp}",
    }
    faults = {
        "root": {"/target": f"btrfs / {pool}"},
        "home": {"/target/home": mounts["/target/nix"]},
        "nix": {"/target/nix": mounts["/target/home"]},
        "other_pool": {"/target/home": f"btrfs /@home {SCRIPT}"},
    }
    mounts.update(faults.get(wrong, {}))
    selected = {"type": "disk", "maj:min": "252:0", "disk-seq": 1}
    other = {"type": "disk", "maj:min": "252:16", "disk-seq": 2}
    labels = {"ESP": "atlas-esp", "luks": "atlas-luks"}
    crypt = {"type": "crypt", "maj:min": "253:0"}
    luks = {"type": "part", "partlabel": labels["luks"]}
    swap = {"type": "lvm", "mountpoints": [None] if wrong == "inactive" else ["[SWAP]"]}
    # Even the other drive has plausible labels and the expected encryption stack.
    chains = {
        esp: [{"type": "part", "partlabel": labels["ESP"]}, other if wrong == "boot" else selected],
        str(pool): [{"type": "lvm"}, crypt, luks, other if wrong == "pool" else selected],
        installer.seed.SWAP_DEVICE: [swap, crypt, luks, other if wrong == "swap" else selected],
    }
    if wrong == "unencrypted":
        chains[installer.seed.SWAP_DEVICE].remove(crypt)

    def probe(args, **kwargs):
        if args[0] == "findmnt":
            return mounts[str(args[args.index("-M") + 1])]
        assert args[0] == "lsblk"
        return json.dumps({"blockdevices": chains[args[-1]]})

    monkeypatch.setattr(subprocess, "check_output", probe)
    installer.run = Mock()
    plan = {"script": "disko", "labels": labels}
    with pytest.raises(ValueError, match=message):
        installer.install_system(Path("/target"), "alice", tmp_path, None, "", plan, selected)
    installer.run.assert_any_call("sudo", "disko", "--yes-wipe-all-disks")
    for call in installer.run.call_args_list:
        assert "nixos-install" not in call.args
