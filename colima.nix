{ pkgs, lib, ... }:
let
  noQemu = pkgs.emptyDirectory;
  colimaVz = pkgs.colima.override {
    qemu = noQemu;
    lima-full = pkgs.lima.override { qemu = noQemu; };
  };
  colimaNoSave = pkgs.writeShellApplication {
    name = "colima";
    text = ''
      if [ "''${1:-}" = start ]; then
        shift
        exec ${lib.getExe colimaVz} start --save-config=false "$@"
      fi
      exec ${lib.getExe colimaVz} "$@"
    '';
  };
  colima = pkgs.symlinkJoin {
    name = "colima";
    paths = [
      colimaNoSave
      colimaVz
    ];
    meta.mainProgram = "colima";
  };
in
lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
  home.packages = with pkgs; [
    docker
    docker-compose
    docker-buildx
  ];

  home.sessionVariables = {
    DOCKER_HOST = "unix://$HOME/.colima/default/docker.sock";
    TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE = "/var/run/docker.sock";
  };

  services.colima = {
    enable = true;
    package = colima;
    profiles.default = {
      isActive = true;
      isService = false;
      settings = {
        cpu = 6;
        memory = 8;
        disk = 100;
        rootDisk = 20;
        arch = "aarch64";
        runtime = "docker";
        hostname = "colima";
        autoActivate = true;
        network.mode = "shared";
        vmType = "vz";
        portForwarder = "ssh";
        rosetta = true;
        binfmt = true;
        mountType = "virtiofs";
        mountInotify = true;
        sshConfig = true;
      };
    };
  };
}
