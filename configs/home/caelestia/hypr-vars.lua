-- Suppress Caelestia's non-systemd/Arch autostart execs in `hyprland/execs.lua`.
-- `hyprland.lua` loads `hypr-vars` before `hyprland.execs`; on NixOS + UWSM,
-- GNOME Keyring is unlocked via PAM (`pam_gnome_keyring.so`) and Polkit is
-- managed by Frost's `frost-polkit-agent.service`.
pcall(function()
  if type(hl) == "table" and type(hl.exec_cmd) == "function" and not hl._frost_exec_wrapped then
    local orig_exec_cmd = hl.exec_cmd
    local blocked_cmds = {
      ["gnome-keyring-daemon --start --components=secrets"] = true,
      ["/usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1"] = true,
    }
    hl.exec_cmd = function(cmd, ...)
      if blocked_cmds[cmd] then
        return
      end
      return orig_exec_cmd(cmd, ...)
    end
    hl._frost_exec_wrapped = true
  end
end)

return {
  -- Touchpad
  touchpadScrollFactor = 0.8,

  -- Gaps
  windowGapsIn = 5,
  windowGapsOut = 10,
  singleWindowGapsOut = 10,

  -- Misc
  cursorTheme = "Bibata-Modern-Classic",
  sleepGestureCmd = "systemctl suspend",
  specialWsCloseAny = false,

  -- Workspaces
  kbMoveWinToWs = "SUPER + SHIFT",
  kbMoveWinToWsSilent = "SUPER + ALT",
  kbMoveWinToWsGroup = "CTRL + SUPER + SHIFT",
  kbMoveWinToWsSpecial = { "SUPER + SHIFT + S", "CTRL + SUPER + SHIFT + Up" },
  kbNextWs = { "SUPER + mouse_down", "CTRL + SUPER + Right", "SUPER + Page_Down" },
  kbPrevWs = { "SUPER + mouse_up", "CTRL + SUPER + Left", "SUPER + Page_Up" },

  -- Apps (Super + W is bound to the browser special workspace in hypr-user.lua)
  kbBrowser = "",
  kbFileExplorer = "SUPER + E",

  -- Utilities
  kbScreenshot = "SUPER + SHIFT + Print",
  kbScreenshotRegion = { "Print", "SUPER + SHIFT + ALT + Print" },

  -- Launcher
  kbLauncher = "SUPER + Return",
}
