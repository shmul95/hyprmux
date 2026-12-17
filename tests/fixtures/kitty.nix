# Golden copy of the relevant entries from hosts modules/home/kitty.nix.
{
  settings = { clear_all_shortcuts = "yes"; };
  keybindings = {
    "ctrl+shift+c" = "copy_to_clipboard";
    "ctrl+shift+v" = "paste_from_clipboard";
  };
}
