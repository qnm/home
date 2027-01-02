# macOS-only home-manager settings, imported by `darwinConfigurations.robMBP`
# in flake.nix.
{ lib, pkgs, ... }:
let
  conda = "/opt/homebrew/Caskroom/miniconda/base";
in
{
  programs._1password-shell-plugins.plugins = [ pkgs.awscli2 ];

  programs.zsh = {
    profileExtra = ''
      eval "$(/opt/homebrew/bin/brew shellenv zsh)"
    '';

    initContent = lib.mkBefore ''
      if [[ $(uname -m) == 'arm64' ]]; then
        eval "$(/opt/homebrew/bin/brew shellenv)"
      fi

      typeset -U path
      path=(${conda}/bin ${conda}/condabin $path)
      conda() {
        unfunction conda
        eval "$(${conda}/bin/conda shell.zsh hook)"
        conda "$@"
      }
    '';
  };

  programs.fish = {
    functions.conda = {
      description = "Load conda on first use";
      body = ''
        functions --erase conda
        ${conda}/bin/conda shell.fish hook | source
        conda $argv
      '';
    };

    shellInit = lib.mkBefore ''
      if test -d /opt/homebrew
          /opt/homebrew/bin/brew shellenv | source
      end
      fish_add_path --global --path --move --prepend ${conda}/bin ${conda}/condabin
    '';
  };

  programs.ghostty.settings = {
    macos-titlebar-style = "transparent";
    window-colorspace = "display-p3";
  };

  home.sessionVariables = {
    NODE_OPTIONS = "--dns-result-order=ipv4first";
  };

  # Link apps instead of copying.
  targets.darwin.linkApps.enable = true;
}
