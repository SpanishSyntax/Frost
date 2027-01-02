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

-- Frost Caelestia Hyprland Variable Overrides (Starter)
-- Uses upstream Caelestia keybinds by default; override any variable from hypr/variables.lua here.
return {
  cursorTheme = "Bibata-Modern-Classic",
  sleepGestureCmd = "systemctl suspend",
}
