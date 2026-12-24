{ pkgs, ... }:
let
  ghtoken = pkgs.writeShellApplication {
    name = "claude-ghtoken";
    runtimeInputs = [
      (pkgs.callPackage ./workorg.nix { })
      pkgs.gnugrep
      pkgs.coreutils
      pkgs.fnox
    ];
    text = builtins.readFile ./ghtoken/ghtoken.sh;
  };
in
{
  programs.claude-code.settings.hooks.SessionStart = [
    {
      hooks = [
        {
          type = "command";
          command = "GHTOKEN_SYSTEM_GITCONFIG=${pkgs.git}/etc/gitconfig ${ghtoken}/bin/claude-ghtoken";
        }
      ];
    }
  ];
}
