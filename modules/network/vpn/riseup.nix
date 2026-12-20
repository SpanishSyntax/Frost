{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.frost.network.vpn.riseup;
in {
  options.frost.network.vpn.riseup = {
    enable = lib.mkEnableOption "RiseupVPN (LEAP Bitmask) system integration";
  };

  config = lib.mkIf cfg.enable {
    # Install system-wide so polkitd loads $out/share/polkit-1/actions/se.leap.bitmask.policy
    # (Home Manager profiles are not linked into /run/current-system/sw/share/polkit-1).
    environment.systemPackages = with pkgs; [
      riseup-vpn
    ];

    # RiseupVPN invokes its store-patched bitmask-root helper via pkexec to manage
    # OpenVPN and its outbound kill-switch / DNS leak rules.
    security.polkit = {
      enable = true;
      enablePkexecWrapper = true;
    };

    # Intentionally do NOT add tun+ to networking.firewall.trustedInterfaces:
    # NixOS's stateful nftables firewall already permits outbound and established
    # return traffic over the tunnel while blocking unsolicited inbound packets
    # from the shared public exit VPN.
  };
}
