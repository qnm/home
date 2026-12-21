{ pkgs, ... }:
let
  ghtoken = pkgs.writeShellApplication {
    name = "claude-ghtoken";
    runtimeInputs = [
      pkgs.gnugrep
      pkgs.coreutils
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
          command = "${ghtoken}/bin/claude-ghtoken";
        }
      ];
    }
  ];
}
