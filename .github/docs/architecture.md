# Modules and profiles

[The flake](../../flake.nix) discovers [hosts](hosts.md) automatically.
It loads every `.nix` file under `modules/` unless the file or a parent
directory starts with `_`.

## Module layout

```text
modules/
├── core/              Host discovery, profiles and Home Manager
├── system/            Shared services, boot and storage
├── desktop/           Display, audio and font settings
├── apps/              App settings, file associations and window rules
├── personal.nix       Git identity, signing key and time zone
└── xdg.nix            XDG base directories and user folders
```

## Profiles

Each [profile](../../modules/core/profiles.nix) enables its applications
by default. Home Manager applies the settings for the login user.

<table>
  <thead>
    <tr>
      <th align="left" width="34%">Profile</th>
      <th align="left" width="1200">Includes</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td><code>profiles.<wbr>shell</code></td>
      <td>Command-line tools, including <code>stark</code></td>
    </tr>
    <tr>
      <td><code>profiles.<wbr>desktop</code></td>
      <td>The shell plus Hyprland and Noctalia</td>
    </tr>
    <tr>
      <td><code>profiles.<wbr>agents</code></td>
      <td><code>agent-run</code>, local skills and <a href="storage.md#agent-workspaces-and-caches">agent storage</a></td>
    </tr>
    <tr>
      <td><a href="identity.md"><code>profiles.<wbr>personal</code></a></td>
      <td>Login, time zone, Git identity and SSH commit signing</td>
    </tr>
  </tbody>
</table>

## Apps

To disable [LocalSend](../../modules/apps/localsend.nix) on one host, add
this to its `default.nix` and [rebuild](maintenance.md#rebuild).

```nix
apps.localsend = false;
```

Add packages that need no configuration to [`packages.nix`](../../modules/apps/packages.nix).
For other applications, use `modules/apps/NAME.nix` or `modules/apps/NAME/default.nix`.

Before deleting an application module, disable it and rebuild each affected
host so Home Manager removes its settings. Then remove the module and its overrides.
