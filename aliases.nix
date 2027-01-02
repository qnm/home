{ ... }:
{
  home.shellAliases = {
    "hm-switch" = "home-manager switch -b backup --flake .#qnm@$(hostname)";
  };
}
