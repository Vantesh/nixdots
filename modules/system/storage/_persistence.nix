pins:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  device = config.fileSystems."/home".device;
  mountOptions = import ./_mounts.nix;
  inherit (config.preservation.preserveAt."/persist") directories files;
  state = lib.importJSON ../../../installer/state.json;
  mutable = state.requiredMutable ++ state.optionalMutable;
  mutableArgs = lib.escapeShellArgs mutable;
  save = pkgs.writeShellScript "save-accounts" ''
    set -eu
    export PATH=${
      lib.makeBinPath [
        pkgs.coreutils
        pkgs.diffutils
        pkgs.util-linux
      ]
    }
    test "$(findmnt -nr -M /persist -o FSROOT)" = /@persist
    test -s /persist/.required
    exec 9>/persist/.lock
    flock 9
    mkdir -p /persist/var/lib/systemd
    for name in ${mutableArgs}; do
      test ! -L "/$name"
      test -e "/$name" || continue
      test -f "/$name" && test -s "/$name" || exit 1
      if test -f "/persist/$name" && test ! -L "/persist/$name" &&
         test "$(stat -c %u:%g:%a "/$name")" = "$(stat -c %u:%g:%a "/persist/$name")" &&
         cmp -s "/$name" "/persist/$name"; then
        continue
      fi
      tmp=$(mktemp "/persist/$name.XXXXXX")
      cp -p "/$name" "$tmp"
      mv -T "$tmp" "/persist/$name"
    done
    declare -A required
    while IFS= read -r name; do required["$name"]=1; done < /persist/.required
    test -z "$name"
    additions=()
    for name in ${lib.escapeShellArgs (mutable ++ state.optionalPersistent)}; do
      if test -s "/persist/$name" && test -z "''${required[$name]-}"; then
        additions+=("$name")
      fi
    done
    if (( ''${#additions[@]} )); then
      tmp=$(mktemp /persist/.required.XXXXXX)
      trap 'rm -f "$tmp"' EXIT
      cat /persist/.required > "$tmp"
      printf '%s\n' "''${additions[@]}" >> "$tmp"
      mv -T "$tmp" /persist/.required
    fi
  '';
in
{
  imports = [ pins.preservation.nixosModules.default ];
  config = {
    fileSystems = {
      "/home".neededForBoot = true;
      "/persist" = {
        inherit device;
        fsType = "btrfs";
        options = mountOptions ++ [ "subvol=@persist" ];
        neededForBoot = true;
      };
      "/var/tmp" = {
        inherit device;
        fsType = "btrfs";
        options = mountOptions ++ [ "subvol=@tmp" ];
        neededForBoot = true;
      };
    };
    preservation = {
      enable = true;
      preserveAt."/persist" = {
        directories = [
          {
            directory = "/var/lib/nixos";
            inInitrd = true;
          }
          # Enrolled keys must survive restoration before signing is enabled.
          {
            directory = "/var/lib/sbctl";
            mode = "0700";
          }
          {
            directory = "/var/lib/systemd/timers";
            inInitrd = true;
          }
        ];
        files = [
          {
            file = "/etc/machine-id";
            inInitrd = true;
          }
          # systemd updates the seed in place, including after the account watcher stops.
          {
            file = "/var/lib/systemd/random-seed";
            mode = "0600";
            inInitrd = true;
          }
        ];
      };
    };
    # Seed the same directories that this host will mount at boot.
    environment.etc."stark/persistence.json".text = builtins.toJSON (
      lib.listToAttrs (map (d: lib.nameValuePair d.directory d.mode) directories)
    );
    # Replace only systemd's two age rules. Keep its private-directory exclusions.
    environment.etc."tmpfiles.d/tmp.conf".text = ''
      d /tmp 1777 root root 3d
      d /var/tmp 1777 root root 30d
    '';
    boot.initrd.systemd = {
      storePaths = [ "${pkgs.util-linux}/bin/findmnt" ];
      targets.initrd.unitConfig.RequiresMountsFor = map (path: "/sysroot${path}") (
        map (f: f.file) (builtins.filter (f: f.inInitrd) files)
        ++ map (d: d.directory) (builtins.filter (d: d.inInitrd) directories)
      );
      # All persistent mounts are below sysroot, which no longer waits for the pool.
      services.systemd-hibernate-resume = {
        requiredBy = [ "sysroot.mount" ];
        before = [ "sysroot.mount" ];
        serviceConfig.RemainAfterExit = true;
      };
      services.restore-identity = {
        unitConfig.DefaultDependencies = false;
        requiredBy = [
          "initrd.target"
          "systemd-tmpfiles-setup-sysroot.service"
        ];
        before = [
          "initrd.target"
          "systemd-tmpfiles-setup-sysroot.service"
        ];
        requires = [ "sysroot-persist.mount" ];
        after = [ "sysroot-persist.mount" ];
        serviceConfig = {
          Type = "oneshot";
          StandardError = "journal+console";
        };
        script = ''
          set -eu
          cd /sysroot
          fail() {
            echo "Persistent identity check failed: $1" >&2
            exit 1
          }
          check_file() {
            test -f "persist/$1" && test -s "persist/$1" || fail "Missing persistent $1"
            test "$(realpath "persist/$1")" = "/sysroot/persist/$1" || fail "Unsafe path: $1"
          }
          test "$(${pkgs.util-linux}/bin/findmnt -nr -M /sysroot/persist -o FSROOT)" = /@persist ||
            fail "Expected @persist at /sysroot/persist"
          check_file .required
          declare -A checked
          while IFS= read -r name; do
            check_file "$name"
            checked["$name"]=1
          done < persist/.required
          test -z "$name" || fail "Truncated .required"
          for name in ${lib.escapeShellArgs (state.requiredMutable ++ state.requiredPersistent)}; do
            test "''${checked[$name]-}" = 1 || fail "Missing $name in .required"
          done
          [[ $(cat persist/etc/machine-id) =~ ^[0-9a-f]{32}$ ]] || fail "Invalid machine-id"
          test "$(stat -c %u persist/etc/shadow)" = 0 || fail "Unsafe shadow owner"
          case "$(stat -c %a persist/etc/shadow)" in
            ${lib.concatStringsSep "|" state.shadowModes}) ;;
            *) fail "Unsafe shadow permissions" ;;
          esac
          mkdir -p etc var/lib/systemd
          for name in ${mutableArgs}; do
            if test -f "persist/$name"; then
              cp -p --remove-destination "persist/$name" "$name"
            fi
          done
        '';
      };
    };

    # passwd replaces shadow by rename, so a file bind mount would break it.
    security.pam.services.passwd.rules.password = {
      unix.control = lib.mkForce "requisite";
      persist = {
        order = config.security.pam.services.passwd.rules.password.unix.order + 1;
        control = "required";
        modulePath = "${pkgs.pam}/lib/security/pam_exec.so";
        args = [
          "seteuid"
          (toString (
            pkgs.writeShellScript "persist-password" ''
              # nixos-install runs passwd in a chroot before the seed step.
              test -e /run/booted-system || exit 0
              exec ${save}
            ''
          ))
        ];
      };
    };
    systemd = {
      # A failed bind mount must not silently send writes to disposable root.
      targets.local-fs.unitConfig.RequiresMountsFor = map (d: d.directory) directories;
      paths.save-accounts = {
        wantedBy = [ "multi-user.target" ];
        pathConfig.PathChanged = map (name: "/${name}") mutable;
      };
      suppressedSystemUnits = [ "systemd-machine-id-commit.service" ];
      services.save-accounts = {
        wantedBy = [ "multi-user.target" ];
        after = [ "systemd-random-seed.service" ];
        serviceConfig = {
          Type = "oneshot";
          ExecStart = save;
        };
      };
    };
  };
}
