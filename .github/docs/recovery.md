# Recovery

> *“Oh, it’s good to be back.”*<br>
> — Tony Stark, *Iron Man 2* (2010)

**Do not run `./install` for recovery. Both modes erase the drive.**

**Stop if the system might be hibernated.** Swap may contain the saved
session. Don’t switch generations, open the pool or recreate swap.

<table>
  <thead>
    <tr>
      <th align="left" width="34%">Problem</th>
      <th align="left" width="1200">Recovery procedure</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td>The latest generation fails to boot.</td>
      <td><a href="#select-a-working-generation">Boot the last working generation</a>.</td>
    </tr>
    <tr>
      <td>Boot reports missing persistent files, or every generation fails.</td>
      <td><a href="#inspect-from-a-live-usb">Inspect the drive from USB</a>.</td>
    </tr>
    <tr>
      <td>Home Manager replaced a file.</td>
      <td><a href="#restore-a-file-home-manager-replaced">Restore the backup</a>.</td>
    </tr>
    <tr>
      <td>A generation prune stopped halfway through.</td>
      <td><a href="#recover-an-interrupted-prune">Recover the saved links</a>.</td>
    </tr>
  </tbody>
</table>

## Select a working generation

Hold **Space** as systemd-boot starts and select a working generation.
With Secure Boot enabled, choose an entry signed with a trusted key.

If NixOS is running, find the entry ID with `sudo bootctl list`.
`sudo bootctl set-oneshot ID` selects it for the next boot only.
[Save any logs](storage.md#before-rebooting) before rebooting.

## Inspect from a live USB

Boot a minimal NixOS USB. If you need [Python or Disko](#optional-recovery-tools),
get them while you’re online. Do the inspection offline.
**Run the commands in order. Stop on any error.**

### Identify the drive

```sh
lsblk -o NAME,PATH,MODEL,SERIAL,SIZE,FSTYPE,UUID,MOUNTPOINTS
```

Compare the drive model, serial number and `crypto_LUKS` partition UUID with
the [details saved on first boot](install.md#first-boot). **Stop if the match
is uncertain, the drive is in use or the system might be hibernated.**

Run `sudo vgs` before opening LUKS. **Stop if it fails or lists `pool`,
even if inactive.** The encrypted partition contains a group with that name.

### Open the encrypted partition read-only

Use the `PATH` of the matching `crypto_LUKS` partition for `LUKS_PARTITION`.
Do not use the whole drive.

```sh
sudo cryptsetup open --readonly LUKS_PARTITION inspect
sudo lvs -o vg_name,lv_name,devices
```

Find `pool/root` in the `lvs` output (`VG` = `pool`, `LV` = `root`).
**Continue only if `Devices` on that row points to `/dev/mapper/inspect`.**

### Inspect and back up files

Mount the top-level Btrfs volume read-only with log replay disabled.

```sh
sudo lvchange -ay pool/root
sudo mount --mkdir -o ro,rescue=nologreplay,subvolid=5 /dev/pool/root /mnt/inspect
sudo btrfs subvolume list /mnt/inspect
sudo cat /mnt/inspect/@persist/.required
```

Check each path in `.required` for missing or empty files under
`/mnt/inspect/@persist`. **Do not remove entries to bypass boot checks.**

The [other subvolumes](storage.md#what-survives-a-reboot) are also under
`/mnt/inspect`. Saved generations are in `@nix/var/nix/profiles`.

**Copy important files to another drive before attempting repairs.**

### Close the pool

Change out of `/mnt/inspect` in every terminal before unmounting:

```sh
sudo umount /mnt/inspect
sudo lvchange -an pool/root pool/swap
sudo cryptsetup close inspect
```

## Optional recovery tools

For Python and Disko, run this from the repository while still online.

```sh
nix --extra-experimental-features 'nix-command flakes' shell .#recovery
```

## Recover an interrupted prune

During pruning, `.stark-prune` holds links to the generations selected for
removal. Those links protect the generations from garbage collection.

1. **Stop if a prune is still running.** Let it finish. Otherwise, run
   `cd /nix/var/nix/profiles` and `sudo ls -la .stark-prune`. Keep the
   saved links until recovery succeeds.
2. Use `readlink` to compare each saved `system-N-link` with the link of the
   same name in the current directory. Skip identical links. **Stop on any
   conflict or unexpected file.** Restore only missing links, for example:
   `sudo ln -PT .stark-prune/system-2-link system-2-link`.
3. Check `stark gen`, run `sudo ./system/bin/switch-to-configuration boot`
   and verify the default and fallback entries with `sudo bootctl list` before
   rebooting. On failure, keep the saved links.
4. Run `sudo flock -s /nix/var/nix/gc.lock true` to wait for any Nix garbage
   collection to finish. Only after it succeeds, remove each verified duplicate
   (for example, `sudo rm .stark-prune/system-2-link`). Then run
   `sudo rmdir .stark-prune`.

## Restore a file Home Manager replaced

1. Look for numbered backups alongside the file: `name.backup.1`, `name.backup.2` and so on.
2. Remove the file from the Home Manager configuration and [rebuild](maintenance.md#rebuild).
3. Restore the backup only if there’s no file or symlink at the original path.
