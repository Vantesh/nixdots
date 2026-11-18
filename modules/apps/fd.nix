{
  flake.modules.homeManager.shell = {
    programs.fd = {
      enable = true;
      ignores = [
        "**/*.app/*"
        ".git"
        "PKG-INFO"
        "node_modules/*"
        ".vscode"
      ];
    };
  };
}
