disk: rootMountPoint: ramGiB: host:
let
  inherit (host) lib;
  swapGiB =
    if host.config.systemd.sleep.settings.Sleep.AllowHibernation then ramGiB else lib.min 8 ramGiB;
  installation = host.extendModules {
    specialArgs.install = true;
    modules = [
      {
        disko = {
          rootMountPoint = lib.mkForce rootMountPoint;
          devices = {
            disk.main.device = lib.mkForce disk;
            lvm_vg.pool.lvs.swap.size = "${toString swapGiB}G";
          };
        };
        # Enrolled keys can only be restored after the new pool exists.
        boot.lanzaboote.enable = lib.mkForce false;
      }
    ];
  };
  inherit (installation) config;
  inherit (config.system.build) toplevel destroyFormatMount;
  inherit (config.disko) devices;
  partitions = devices.disk.main.content.partitions;
  sizeGiB =
    size:
    let
      match = builtins.match "([1-9][0-9]*)G" size;
    in
    if match == null then
      throw "Expected a positive whole GiB size: ${size}"
    else
      builtins.fromJSON (builtins.head match);
  # The installer's label conflict check must cover the devices Disko will format.
  usesLabel = p: p.device == "/dev/disk/by-partlabel/${p.label}" && p.content.device == p.device;
  volumes = devices.lvm_vg.pool.lvs.root.content.subvolumes;
  installMounts = {
    "@home" = "/home";
    "@nix" = "/nix";
    "@persist" = null;
    "@tmp" = null;
  };
in
# Disko erases every disk in its input.
assert builtins.attrNames devices.disk == [ "main" ] || throw "Expected only disk.main";
assert devices.disk.main.content.device == disk && config.disko.rootMountPoint == rootMountPoint;
assert usesLabel partitions.ESP && usesLabel partitions.luks;
assert !config.boot.lanzaboote.enable;
assert devices.nodev."/".fsType == "tmpfs" && devices.nodev."/".mountpoint == "/";
assert lib.mapAttrs (_: v: v.mountpoint) volumes == installMounts;
{
  inherit (config.stark) user;
  substituters = config.nix.settings.extra-substituters or [ ];
  keys = config.nix.settings.extra-trusted-public-keys or [ ];
  target = devices.disk.main.device;
  system = toplevel.outPath;
  script = lib.getExe destroyFormatMount;
  builds = [
    "${toplevel.drvPath}^out"
    "${destroyFormatMount.drvPath}^out"
  ];
  sizesGiB = rec {
    esp = sizeGiB partitions.ESP.size;
    swap = sizeGiB devices.lvm_vg.pool.lvs.swap.size;
    minimum = esp + swap + 47; # Btrfs and disk overhead.
  };
  labels = lib.mapAttrs (_: p: p.label) partitions;
}
