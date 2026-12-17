{
  flake.modules.nixos.system = { config, lib, ... }: {
    config = lib.mkIf config.virtualisation.docker.rootless.enable {
      virtualisation.docker.rootless = {
        setSocketVariable = true;
        daemon.settings.hosts = [ "fd://" ];
      };

      systemd.user = {
        services.docker = {
          wantedBy = lib.mkForce [ ];
          requires = [ "docker.socket" ];
          after = [ "docker.socket" ];
        };
        sockets.docker = {
          wantedBy = [ "sockets.target" ];
          unitConfig.ConditionUser = "!root";
          socketConfig = {
            ListenStream = "%t/docker.sock";
            SocketMode = "0600";
          };
        };
      };
    };
  };
}
