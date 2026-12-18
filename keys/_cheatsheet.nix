# Pure cheat-sheet renderer (D5 / TABLE-04): { lib, own }: enabled: actions: string.
# Deterministic markdown: LF endings, exactly one trailing newline, no timestamps,
# so the committed golden (tests/fixtures/cheatsheet-default.md) stays stable.
# Row order = own.activeBindings order. Owner column: nav => `chain`,
# structural => owning layer (own.ownerOf), static => `-`. Class/level may be
# absent on an action; they render as `-`. `|` in cell values is escaped.
{ lib, own }:
enabled: actions:
let
  # Display order for the Enabled-layers line.
  displayOrder = [ "nvim" "tmux" "hyprland" "kitty" ];

  esc = lib.replaceStrings [ "|" ] [ "\\|" ];

  headers = [ "Action" "Level" "Class" "Owner" "Layer" "Context" "Key" "Mode" ];
  dashes = n: lib.concatStringsSep "" (lib.genList (_: "-") n);
  header = "| " + lib.concatStringsSep " | " headers + " |";
  separator = "|" + lib.concatStringsSep "|" (map (h: dashes (builtins.stringLength h + 2)) headers) + "|";

  ownerCol = a:
    let
      class = a.class or "static";
      o = own.ownerOf enabled a;
    in
    if class == "nav" then "chain"
    else if class == "structural" && o != null then o
    else "-";

  row = b:
    let a = actions.${b.action}; in
    "| " + lib.concatStringsSep " | " [
      (esc b.action)
      (esc (a.level or "-"))
      (esc (a.class or "-"))
      (ownerCol a)
      (esc b.layer)
      (esc b.context)
      (esc b.key)
      b.mode
    ] + " |";

  bindings = own.activeBindings enabled actions;

  body =
    if bindings == [ ]
    then [ "_No active bindings._" ]
    else [ header separator ] ++ map row bindings;

  enabledLine =
    "Enabled layers: "
    + lib.concatStringsSep ", " (lib.filter (l: enabled.${l} or false) displayOrder);
in
lib.concatStringsSep "\n" ([ "# hyprmux cheat-sheet" "" enabledLine "" ] ++ body) + "\n"
