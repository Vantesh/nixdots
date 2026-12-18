# Secure Boot

Stark uses Lanzaboote to sign boot entries. Keep Secure Boot **off**
through [first boot](install.md#first-boot).

## Back up signing keys

Mount a separate encrypted drive at `/mnt/backup`. Check that it preserves
Unix permissions and that `/mnt/backup/sbctl` doesn’t already exist.

```sh
sudo cp -a /var/lib/sbctl /mnt/backup/
```

## Create or restore signing keys

For new keys, run `sudo sbctl create-keys` once and [back them up](#back-up-signing-keys).

To restore this machine’s existing keys instead, mount the backup and run

```sh
sudo cp -a /mnt/backup/sbctl/. /var/lib/sbctl/
```

## Enable Secure Boot

### Sign the boot entries

Set `boot.lanzaboote.enable = true;` in `hosts/HOSTNAME/default.nix`
and run [`stark switch`](maintenance.md#rebuild). **Stop if the rebuild fails.**

### Enroll the keys

If the firmware already trusts these keys, [skip to the final check](#final-check).

**Never clear all keys or reset the revocation database (`dbx`).**
Enter Setup Mode in the firmware settings. If there’s no Setup Mode
option, remove only the Platform Key (PK).

Boot NixOS and run `sudo sbctl status`. **Stop unless Setup Mode is enabled.**
Enroll your keys alongside the Microsoft and built-in firmware keys.

```sh
sudo sbctl enroll-keys --microsoft --firmware-builtin
```

### Final check

Turn on Secure Boot in the firmware settings without resetting the keys.
Reboot and run `sudo sbctl status`. Verify that Secure Boot is enabled.

## TPM unlock

With Secure Boot enabled and `tpm2-device=auto` set for `cryptroot`,
you can bind disk unlock to the Secure Boot policy (PCR 7).

**Keep the LUKS passphrase slot.** Firmware or Secure Boot changes may
require manual unlock.

Run `lsblk -o NAME,PATH,FSTYPE`. Find the `crypto_LUKS` partition directly
above `cryptroot` and replace `LUKS_PARTITION` below with its full `PATH`:

```sh
sudo systemd-cryptenroll --tpm2-device=auto --tpm2-pcrs=7 LUKS_PARTITION
```

If automatic unlock fails, enter the passphrase. Check `sudo sbctl status`
and `sudo bootctl status` before running the enrollment command again.
