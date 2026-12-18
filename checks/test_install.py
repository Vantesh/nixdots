import json
from importlib.machinery import SourceFileLoader
from pathlib import Path
from types import ModuleType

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
