-- Frost Caelestia Hyprland User Configuration (Starter)
-- Customize keyboard layouts, monitors, window rules, or bindings here or in your fleet repository.

hl.config({
  input = {
    kb_layout = "us",
    follow_mouse = 1,
  },
})

-- Native Caelestia shell bottom-drawer path pickers (Enter: primary action, Shift+Enter: alternate)
local term_cmd = 'caelestia app terminal'
local editor_cmd = 'ed=$(xdg-mime query default text/plain 2>/dev/null); if [ -n "$ed" ]; then gtk-launch "$ed" "$1"; else caelestia app editor "$1"; fi'

hl.unbind("SUPER + C")
hl.unbind("SUPER + SHIFT + C")
hl.bind(
  "SUPER + C",
  hl.dsp.exec_cmd(
    string.format(
      [[caelestia shell ipc pathpicker pick dirs "Open directory in editor (Shift+Enter: terminal)..." code '%s' '%s']],
      editor_cmd,
      term_cmd
    )
  ),
  { description = "Open directory in editor" }
)
hl.bind(
  "SUPER + SHIFT + C",
  hl.dsp.exec_cmd(
    string.format(
      [[caelestia shell ipc pathpicker pick files "Open file in editor (Shift+Enter: terminal)..." description '%s' '%s']],
      editor_cmd,
      term_cmd
    )
  ),
  { description = "Open file in editor" }
)
hl.bind(
  "SUPER + O",
  hl.dsp.exec_cmd(
    [[caelestia shell ipc pathpicker pick all "Open file or dir (Shift+Enter: choose app)..." open_in_new 'xdg-open "$1"' 'p="$1"; mime=$(xdg-mime query filetype "$p"); out=$(wormhole --appchooser --mime "$mime" --url "file://$p") || exit 0; json=$(printf "%s\n" "$out" | tail -n 1); choice=$(printf "%s" "$json" | jq -r ".choice // empty"); remember=$(printf "%s" "$json" | jq -r ".remember // false"); [ -z "$choice" ] && exit 0; [ "$remember" = "true" ] && [ -n "$mime" ] && xdg-mime default "$choice" "$mime"; gtk-launch "$choice" "$p"']]
  ),
  { description = "Open dir/file (xdg-open / Wormhole AppChooser)" }
)

-- Special workspaces: reuse upstream Caelestia's `fn.toggle` + `~/.config/caelestia/cli.json`
local fn = require("utils.functions")

hl.window_rule({
  match = { class = "^firefox$", initial_title = "^Mozilla Firefox$" },
  workspace = "special:browser",
})

-- Keep Picture-in-Picture windows popped out of `special:*` workspaces so they stay pinned on normal workspaces
local function keep_pip_off_special(win)
  if not win or not win.title then return end
  if not win.title:match("^Picture[- ]in[- ][Pp]icture$") then return end
  if win.workspace and win.workspace.name and win.workspace.name:sub(1, 8) == "special:" then
    hl.dispatch(hl.dsp.window.move({ window = win, workspace = "e+0", follow = false }))
  end
end
hl.on("window.open", keep_pip_off_special)
hl.on("window.title", keep_pip_off_special)

-- Browser special workspace (Super + W)
hl.unbind("SUPER + W")
hl.bind("SUPER + W", fn.toggle("browser"), { description = "Toggle browser workspace (Firefox)" })
