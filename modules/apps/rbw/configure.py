"""Set rbw preferences without replacing local account settings."""

import json
import os
import stat
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

path = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config") / "rbw/config.json"
if path.is_symlink():
    sys.exit(f"Refusing to replace symlink: {path}")
old = path.read_text() if path.exists() else "{}"
data = json.loads(old)
if not isinstance(data, dict):
    sys.exit("rbw config must be a JSON object")
data.pop("system_auth", None)
data.update(pinentry=sys.argv[1], lock_timeout=3600)
new = json.dumps(data, indent=2) + "\n"
if old == new and stat.S_IMODE(path.stat().st_mode) == 0o600:
    sys.exit(0)
path.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
with TemporaryDirectory(dir=path.parent) as directory:
    tmp = Path(directory) / path.name
    tmp.write_text(new)
    tmp.chmod(0o600)
    tmp.replace(path)
