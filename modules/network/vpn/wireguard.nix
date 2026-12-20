{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.frost.network.vpn.wireguard;
in {
  options.frost.network.vpn.wireguard = {
    enable = lib.mkEnableOption "WireGuard feature set";
    trustInterface = lib.mkEnableOption "Trust all inbound traffic on wg+ interfaces (only enable for private/self-hosted WireGuard meshes)";
  };

  config = lib.mkIf cfg.enable {
    boot.kernelModules = ["wireguard"];

    environment.systemPackages = with pkgs; [
      wireguard-tools
    ];

    # Outbound WireGuard tunnels work under the stateful firewall without trusting
    # wg+. For specific private tunnels, prefer frost.network.stack.firewall.trustedInterfaces.
    networking.firewall.trustedInterfaces = lib.mkIf cfg.trustInterface [
      "wg+"
    ];
  };
}
