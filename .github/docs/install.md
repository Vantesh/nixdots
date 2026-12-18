# Installing Stark

> [!WARNING]
> **Back up your data before installing Stark.** Installation erases all
> partitions on the selected drive. I am not responsible for data loss
> if you do not back up your data.

Stark requires an x86-64 machine with UEFI, an internet connection and
52 GiB of disk space plus [swap](storage.md#swap-and-hibernation).

## Install from USB

Disable Secure Boot and boot the [NixOS USB drive](https://nixos.org/download/)
in UEFI mode. Connect to the internet and run `sudo vgs`.

**Stop if `sudo vgs` fails or lists `pool`, even if inactive.** The installer
uses that volume group name. Disconnect any unrelated drive containing
`pool` before retrying.

If needed, run `nix-shell -p python3 git` to get Python and Git.

```sh
git clone https://github.com/Vantesh/stark.git
cd stark
./install --help
```

### Pick a host

<table>
  <thead>
    <tr>
      <th align="left" width="34%">Installation</th>
      <th align="left" width="1200">Command</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td>New desktop</td>
      <td><code>./install --new</code></td>
    </tr>
    <tr>
      <td><a href="hosts.md#saved-hosts">Saved host</a> or retry after host creation</td>
      <td><code>./install --host HOSTNAME</code></td>
    </tr>
    <tr>
      <td>Headless system or SSH on first boot</td>
      <td><a href="hosts.md#custom-host">Create a host</a>, then use the saved host command.</td>
    </tr>
  </tbody>
</table>

### Check the drive

The installer skips drives with LVM or ZFS signatures on the disk or any
partition. **Removing a volume group or pool can erase data on other drives.**

After the build, verify the drive’s **ID, model, serial number and size**.
Press **Enter** to cancel or type `ERASE` to partition the drive. There is
no further confirmation. Reinstalling removes the previous TPM unlock token.

Keep the LUKS passphrase for manual unlock.

## First boot

Boot from the installed drive with Secure Boot **off**.

```sh
lsblk -o NAME,PATH,MODEL,SERIAL,SIZE,FSTYPE,UUID,MOUNTPOINTS
```

For [recovery](recovery.md#identify-the-drive), save the drive model and
serial number **off this machine**, along with the UUID of the `crypto_LUKS`
partition immediately above `cryptroot`.

The installed checkout is in `~/Projects/stark`. For a new host,
[commit the generated files](hosts.md#saving-a-new-host).

If you use Secure Boot, [create or restore the signing keys](secureboot.md#create-or-restore-signing-keys)
**before the first rebuild**.
