{
  flake.modules.homeManager.home = { config, ... }: {
    agentInstructionDirs.chatgpt = "${config.xdg.configHome}/codex";
  };

  apps.agents.chatgpt = { config, pkgs, ... }: {
    home.packages = [ pkgs.chatgpt ];
    home.sessionVariables.CODEX_HOME = config.agentInstructionDirs.chatgpt;
    systemd.user.tmpfiles.rules = [ "d ${config.home.sessionVariables.CODEX_HOME} 0700" ];
  };
}
