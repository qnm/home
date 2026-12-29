{
  config,
  lib,
  pkgs,
  ...
}:
let
  root = "${config.home.homeDirectory}/.blood";

  installer = pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/anomalyco/blood/v0.0.26/tools/install/install.sh";
    hash = "sha256-J0pNy4t2PA9WURD3eqdk8msdRt0HHL7Vaezxle3orbM=";
  };

  path = lib.makeBinPath [
    pkgs.coreutils
    pkgs.curl
    pkgs.findutils
    pkgs.gawk
    pkgs.gnutar
    pkgs.gzip
  ];
in
{
  home.packages = [ pkgs.lld ];

  home.sessionPath = [ "${root}/bin" ];

  home.activation.blood = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if [ ! -x ${lib.escapeShellArg "${root}/bin/blood"} ]; then
      PATH=${path}:$PATH run ${pkgs.runtimeShell} ${installer} --root ${lib.escapeShellArg root} \
        || echo "blood: install failed, switch again to retry"
    fi
  '';
}
