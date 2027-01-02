{
  pkgs,
  inputs,
}: let
  system = pkgs.stdenv.hostPlatform.system;
  diskoPkg = inputs.disko.packages.${system}.disko;

  # Use writeShellScriptBin + python3Minimal + raw Prism source (zero buildPythonPackage /
  # zero gcc/stdenv / zero shellcheck) and rely on the NixOS live ISO's native tools
  # (nixos-install, ssh-keygen, cryptsetup, lsblk, umount, swapoff) to keep RAM usage minimal.
  installPath = pkgs.lib.makeBinPath [
    diskoPkg
    pkgs.dropbear
    pkgs.ssh-to-age
    pkgs.gitMinimal
  ];

  frostInstall = pkgs.writeShellScriptBin "frost-install" ''
    export PATH="${installPath}:$PATH"
    export PYTHONPATH="${inputs.prism}/src''${PYTHONPATH:+:$PYTHONPATH}"
    exec "${pkgs.python3Minimal}/bin/python3" "${./install.py}" "$@"
  '';

  recoverPath = pkgs.lib.makeBinPath [
    pkgs.btrfs-progs
    pkgs.coreutils
    pkgs.util-linux
    pkgs.findutils
  ];

  frostRecover = pkgs.writeShellScriptBin "frost-recover" ''
    export PATH="${recoverPath}:$PATH"
    exec "${pkgs.bash}/bin/bash" "${./recover.sh}" "$@"
  '';
in {
  inherit frostInstall frostRecover;
}
