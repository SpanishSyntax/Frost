{
  pkgs,
  inputs,
}: let
  system = pkgs.stdenv.hostPlatform.system;
  diskoPkg = inputs.disko.packages.${system}.disko;
  prismPkg = inputs.prism.packages.${system}.default;
  pythonEnv = pkgs.python3.withPackages (_: [prismPkg]);

  frostInstall = pkgs.writeShellApplication {
    name = "frost-install";
    runtimeInputs = [
      pythonEnv
      diskoPkg
      pkgs.cryptsetup
      pkgs.git
      pkgs.dropbear
      pkgs.ssh-to-age
      pkgs.openssh
      pkgs.nixos-install-tools
      pkgs.coreutils
      pkgs.util-linux
    ];
    text = ''
      exec "${pythonEnv}/bin/python3" "${./install.py}" "$@"
    '';
  };

  frostRecover = pkgs.writeShellApplication {
    name = "frost-recover";
    runtimeInputs = [
      pkgs.btrfs-progs
      pkgs.coreutils
      pkgs.util-linux
      pkgs.findutils
    ];
    text = builtins.readFile ./recover.sh;
  };
in {
  inherit frostInstall frostRecover;
}
