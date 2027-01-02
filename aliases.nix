{ lib, pkgs, ... }:
{
  home.shellAliases = {
    "hm-switch" = "home-manager switch -b backup --flake .#qnm@$(hostname)";
  }
  // lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
    # https://github.com/ollama/ollama/issues/2934
    "unload-nvidia" = "sudo rmmod nvidia_uvm && sudo modprobe nvidia_uvm";
  };
}
