# Pure renderer: keymap table -> kitty settings/keybindings.
{ lib, actions }:
let s = actions.kittyStrip; in
{
  settings = lib.optionalAttrs s.clearAll { clear_all_shortcuts = "yes"; };
  keybindings = {
    ${s.copy} = "copy_to_clipboard";
    ${s.paste} = "paste_from_clipboard";
  };
}
