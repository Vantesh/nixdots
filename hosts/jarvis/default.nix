{
  config,
  profiles,
  pkgs,
  ...
}:
{
  imports = [
    profiles.desktop
    profiles.personal
    profiles.agents
    ./monitors.nix
    ./power.nix
  ];

  system.stateVersion = "27.05";

  nix = {
    daemonCPUSchedPolicy = "batch";
    settings = {
      max-jobs = 2;
      cores = 4;
    };
  };

  boot = {
    kernelPackages = pkgs.linuxPackages_latest;
    zswap.maxPoolPercent = 20;

    loader.timeout = 1;
    lanzaboote.enable = true;

    initrd.luks.devices.cryptroot.crypttabExtraOpts = [ "tpm2-device=auto" ];
  };

  systemd.services.nix-daemon.serviceConfig.CPUWeight = 50;
}
