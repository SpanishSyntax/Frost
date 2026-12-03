{
  config,
  pkgs,
  lib,
  ...
}: let
  cfg = config.frost.home.apps.network.transfer.streamrip;

  flac-verify = pkgs.writeShellApplication {
    name = "flac-verify";
    runtimeInputs = [pkgs.flac];
    text = ''
      shopt -s nullglob
      files=("$@")
      if [ "''${#files[@]}" -eq 0 ]; then
        files=(*.flac)
      fi

      for f in "''${files[@]}"; do
        [ -f "$f" ] || continue
        rate=$(metaflac --show-sample-rate "$f")
        bps=$(metaflac --show-bps "$f")
        echo "$f -> ''${bps}-bit / ''${rate} Hz"
      done
    '';
  };
in {
  options.frost.home.apps.network.transfer.streamrip = {
    enable = lib.mkEnableOption "streamrip Studio FLAC Downloader";
  };

  config = lib.mkIf cfg.enable {
    home.packages = [
      pkgs.streamrip
      pkgs.flac
      pkgs.sox
      flac-verify
    ];
  };
}
