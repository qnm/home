{ pkgs, lib, ... }:
let
  workOrg = import ./workorg.nix;
  https = "https://github.com/${workOrg}/";
  ssh = "git@github.com:${workOrg}/";
  gitConfig =
    name: urls:
    pkgs.writeText name (
      lib.generators.toGitINI {
        include.path = "${pkgs.git}/etc/gitconfig";
        url = urls;
      }
    );
  fetchPush = gitConfig "claude-git-fetch-push" {
    ${https}.insteadOf = [
      https
      ssh
    ];
  };
  fetchOnly = gitConfig "claude-git-fetch-only" {
    ${https}.insteadOf = [
      https
      ssh
    ];
    ${ssh}.pushInsteadOf = https;
  };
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
          command = "GHTOKEN_WORK_ORG=${workOrg} GHTOKEN_GIT_FETCH_PUSH=${fetchPush} GHTOKEN_GIT_FETCH_ONLY=${fetchOnly} ${ghtoken}/bin/claude-ghtoken";
        }
      ];
    }
  ];
}
