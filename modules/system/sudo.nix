{
  flake.modules.nixos.system = {
    security.sudo-rs = {
      enable = true;
      execWheelOnly = true;
      extraConfig = "Defaults passwd_timeout=0, passwd_tries=5, timestamp_timeout=10";
    };
  };
}
