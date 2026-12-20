{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.frost.network.vpn.eduvpn;
in {
  options.frost.network.vpn.eduvpn = {
    enable = lib.mkEnableOption "eduVPN system integration";
    trustInterface = lib.mkEnableOption "Trust all inbound traffic on eduVPN tunnel interfaces (not recommended on shared campus networks)";
  };

  config = lib.mkIf cfg.enable {
    # 1. WireGuard kernel support
    boot.kernelModules = ["wireguard"];

    # 2. System-wide tooling and D-Bus integration
    environment.systemPackages = with pkgs; [
      eduvpn-client
      wireguard-tools
    ];

    # 3. Do not trust shared institutional VPN interfaces by default; outbound
    # traffic and return packets are handled by NixOS's stateful firewall.
    networking.firewall.trustedInterfaces = lib.mkIf cfg.trustInterface [
      "wg-eduvpn+"
      "tun-eduvpn+"
    ];

    frost.system.storage.impermanence.directories = [
      "/var/lib/eduvpn-common"
    ];
  };
}
