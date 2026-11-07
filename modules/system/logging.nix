{
  flake.modules.nixos.system = {
    services.journald.settings.Journal = {
      Storage = "volatile";
      RuntimeMaxUse = "256M";
    };
  };
}
