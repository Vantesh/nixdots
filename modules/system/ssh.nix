{
  flake.modules = {
    nixos.system = { options, lib, ... }: {
      services.openssh = {
        hostKeys = lib.mkDefault (
          map (key: key // { path = "/persist${key.path}"; }) options.services.openssh.hostKeys.default
        );
        settings = {
          PasswordAuthentication = false;
          KbdInteractiveAuthentication = false;
          PermitRootLogin = "no";
        };
      };
    };

    homeManager.shell = {
      programs.ssh = {
        enable = true;
        enableDefaultConfig = false;
        settings = {
          "*" = {
            AddKeysToAgent = "yes";
            HashKnownHosts = "no";
            Compression = "yes";
            ConnectionAttempts = 5;
            ServerAliveInterval = 60;
          };
          "github.com".User = "git";
          "gitlab.com".User = "git";
        };
      };
    };
  };
}
