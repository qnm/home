{ pkgs, ... }:
let
  heavylock = pkgs.writeShellApplication {
    name = "claude-heavylock";
    runtimeInputs = [
      pkgs.flock
      pkgs.gnugrep
      pkgs.coreutils
    ];
    text = ''
      functions=${./heavylock/heavylock.sh}
    ''
    + builtins.readFile ./heavylock/session-start.sh;
  };
in
{
  programs.claude-code.settings.sandbox.filesystem.allowWrite = [ "~/.cache/claude-heavy.lock" ];

  programs.claude-code.settings.hooks.SessionStart = [
    {
      hooks = [
        {
          type = "command";
          command = "${heavylock}/bin/claude-heavylock";
        }
      ];
    }
  ];
}
