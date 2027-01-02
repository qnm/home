{ lib, pkgs, ... }:
{
  home.packages = [ pkgs.hunk ];
  home.file.".config/rex/hunk" = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
    source = ./hunk;
  };
}
