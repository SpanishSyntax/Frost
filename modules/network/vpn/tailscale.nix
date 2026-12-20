{
  config,
  lib,
  ...
}: let
  cfg = config.frost.network.vpn.tailscale;
in {
  options.frost.network.vpn.tailscale = {
    enable = lib.mkEnableOption "Tailscale feature set";
    port = lib.mkOption {
      type = lib.types.port;
      default = 41641;
      description = "The UDP port on which Tailscale listens.";
    };
    openFirewall = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to open the Tailscale UDP port in the firewall.";
    };
    trustInterface = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to trust inbound traffic on tailscale0 (private tailnet mesh).";
    };
  };

  config = lib.mkIf cfg.enable {
    services.tailscale = {
      enable = true;
      port = cfg.port;
    };

    networking.firewall = {
      trustedInterfaces = lib.mkIf cfg.trustInterface ["tailscale0"];
      allowedUDPPorts = lib.mkIf cfg.openFirewall [cfg.port];
    };

    frost.system.storage.impermanence.directories = [
      "/var/lib/tailscale"
    ];
  };
}
