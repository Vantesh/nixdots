<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset=".github/assets/stark-dark-animated.svg">
    <img src=".github/assets/stark-light-animated.svg" width="240" alt="Stark">
  </picture>
</p>

<p align="center">
  <em>Proof that declarative systems have a heart.</em>
</p>

A NixOS flake for desktops and headless systems.

## Hosts

<table>
  <thead>
    <tr>
      <th align="left" width="34%">Host</th>
      <th align="left" width="600">Machine</th>
      <th align="left" width="600">Role</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td><a href="hosts/jarvis/default.nix"><code>jarvis</code></a></td>
      <td>Dell Precision 5530</td>
      <td>Primary workstation</td>
    </tr>
  </tbody>
</table>

## Documentation

<table>
  <thead>
    <tr>
      <th align="left" width="34%">Guide</th>
      <th align="left" width="1200">Description</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td><a href=".github/docs/install.md">Installation</a></td>
      <td>Install Stark from USB and complete the first boot.</td>
    </tr>
    <tr>
      <td><a href=".github/docs/hosts.md">Hosts</a></td>
      <td>Add a machine or reuse a saved configuration.</td>
    </tr>
    <tr>
      <td><a href=".github/docs/architecture.md">Modules and profiles</a></td>
      <td>Choose profiles and configure individual applications.</td>
    </tr>
    <tr>
      <td><a href=".github/docs/identity.md">Login and Git identity</a></td>
      <td>Set up a login, Git signing and SSH keys.</td>
    </tr>
    <tr>
      <td><a href=".github/docs/maintenance.md">Maintenance</a></td>
      <td>Rebuild the system, update dependencies and prune old generations.</td>
    </tr>
    <tr>
      <td><a href=".github/docs/storage.md">Storage</a></td>
      <td>See what survives a reboot and how Stark handles swap and encryption.</td>
    </tr>
    <tr>
      <td><a href=".github/docs/secureboot.md">Secure Boot</a></td>
      <td>Manage signing keys and enable TPM disk unlock.</td>
    </tr>
    <tr>
      <td><a href=".github/docs/recovery.md">Recovery</a></td>
      <td>Boot a previous generation or recover files from a live USB.</td>
    </tr>
  </tbody>
</table>

<p align="center">
  <sub>Built in a cave, with a box of flakes.</sub>
</p>
