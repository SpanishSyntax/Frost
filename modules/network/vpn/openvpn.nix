{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.frost.network.vpn.openvpn;
in {
  options.frost.network.vpn.openvpn = {
    enable = lib.mkEnableOption "OpenVPN feature set";
    trustInterface = lib.mkEnableOption "Trust all inbound traffic on tun+ interfaces (only enable for private/self-hosted OpenVPN networks)";
  };

  config = lib.mkIf cfg.enable {
    networking.networkmanager.plugins = with pkgs; [
      networkmanager-openvpn
    ];

    environment.systemPackages = with pkgs; [
      openvpn
    ];

    # Outbound OpenVPN tunnels work under the stateful firewall without trusting
    # tun+. Only opt in when running a trusted private OpenVPN mesh/server.
    networking.firewall.trustedInterfaces = lib.mkIf cfg.trustInterface [
      "tun+"
    ];
  };
}
