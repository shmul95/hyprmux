# Pure renderer: pin / pinJump / swap actions -> tmux config text (generated).
# Returns "" when the tmux layer has no pin/pinJump/swap binding (tmux off).
# Shapes were probed on tmux 3.8 (05-RESEARCH "Code Examples"). Only window ids
# and #{q:client_name} are ever spliced into shell text (D16).
{ lib, own, enabled, actions }:
let
  arm = import ./_arm.nix { inherit lib; };
  pinActs = lib.filterAttrs (n: _: builtins.elem n [ "pin" "pinJump" "swap" ]) actions;
  binds = lib.filter (b: b.layer == "tmux") (own.activeBindings enabled pinActs);
  guardTest = envs:
    lib.concatMapStringsSep " && " (e: "[ -z \"$" + e + "\" ]") envs;
in
if binds == [ ] then ""
else
  assert actions ? pin;
  let
    p = actions.pin;
    inherit (p) prefixMs cancelMs hintMs slots hookIndex hints;
    ms = toString;
    popt = s: "@hyprmux-pin-" + s;
    live = o: "#{&&:#{" + o + "},#{m:* #{" + o + "} *,#{S:#{W: #{window_id} }}}}";
    dead = o: "#{&&:#{" + o + "},#{!:#{m:* #{" + o + "} *,#{S:#{W: #{window_id} }}}}}";
    # conditional unset of every dead slot (the jump prunes only its own slot)
    prune = sep: lib.concatMapStringsSep sep
      (s: "if -F '" + dead (popt s) + "' 'set -gu " + popt s + "'") slots;
    anyGuarded = lib.any (b: b.mode == "guarded") binds;

    # Entry / jump line: own at the top level (backslash-semicolon separators,
    # bare quotes), guarded inside braces (plain semicolons, escaped quotes).
    # Parse trap: never a separator after an `{ } { }` pair, cleanup goes
    # inside both branches.
    mkLine = b: bodyFn:
      let
        guarded = b.mode == "guarded";
        sep = if guarded then " ; " else " \\; ";
        q = if guarded then "\\\"" else "\"";
        body = bodyFn sep q;
        envs = own.guardEnvs enabled actions.${b.action} "tmux";
      in
      if guarded
      then "bind -n " + b.key + " if-shell -b '" + guardTest envs + "' { " + body + " }"
      else "bind -n " + b.key + " " + body;

    # Single-user trade-off (extends T-04-04): @hyprmux-cap is server-global, so a
    # second client entering a capture invalidates the first one's expiry. The
    # key-table guard (probed on 3.8: #{L:} loops clients) makes a stale job a
    # no-op unless THIS client is still in a hyprmux-* table (WR-01).
    expiry = q:
      "run-shell -b -d " + arm.seconds prefixMs
      + " 'tmux if -F " + q + "##{&&:##{==:##{@hyprmux-cap},#{@hyprmux-cap}},##{m:hyprmux-*,##{L:##{?##{==:##{client_name},#{q:client_name}},##{client_key_table},}}}}" + q + " "
      + q + "switch-client -c #{q:client_name} -T root ; set -gqu @hyprmux-swap-a ; set -gqu @hyprmux-swap-b" + q
      + " 2>/dev/null'";

    entry = tbl: hint: extra: sep: q:
      lib.concatStringsSep sep (
        [ ("switch-client -T " + tbl) (prune sep) ]
        ++ extra
        ++ [
          "set -gF @hyprmux-cap '#{e|+:#{@hyprmux-cap},1}'"
          ("display-message -d " + ms prefixMs + " '" + hint + "'")
          (expiry q)
        ]);

    # jump touches only its own slot, so it prunes only that slot (D4: pin and
    # swap entries and the hook prune all ten)
    jumpBody = n:
      "if -F '" + live (popt n) + "' { run-shell -C 'switch-client -t #{" + popt n + "}' } { set -gqu "
      + popt n + " ; display-message -d " + ms hintMs + " '" + hints.emptyPrefix + n + hints.emptySuffix + "' }";

    line = b:
      if b.action == "pin" then mkLine b (sep: q: entry "hyprmux-pin" hints.pin [ ] sep q)
      else if b.action == "swap" then
        mkLine b (sep: q:
          entry "hyprmux-swap" hints.swap
            [ "set -gqu @hyprmux-swap-a" "set -gqu @hyprmux-swap-b" ] sep q)
      else mkLine b (_: _: jumpBody (lib.removePrefix "M-" b.key));

    slotLines = tbl: f: map (n: "bind -T " + tbl + " " + n + " " + f n) slots;
    cleanup = " ; set -gqu @hyprmux-swap-a ; set -gqu @hyprmux-swap-b";
    swap2 = n:
      "set -gF @hyprmux-swap-b '#{" + popt n + "}' \\; if -F '#{&&:" + live "@hyprmux-swap-a"
      + ",#{&&:" + live "@hyprmux-swap-b" + ",#{!=:#{@hyprmux-swap-a},#{@hyprmux-swap-b}}}}' { run-shell -C 'swap-window -s #{@hyprmux-swap-a} -t #{@hyprmux-swap-b}' ; display-message -d "
      + ms hintMs + " '" + hints.swapped + "'" + cleanup + " } { display-message -d " + ms hintMs + " '"
      + hints.swapFail + "' ; " + prune " ; " + cleanup + " }";
    cancelMsg = "display-message -d " + ms cancelMs + " '" + hints.cancelled + "'";
  in
  lib.concatStringsSep "\n" (
    [ "# hyprmux pin / jump / swap (generated)" ]
    ++ lib.optional anyGuarded "set -ga update-environment HYPRLAND_INSTANCE_SIGNATURE"
    ++ map line binds
    ++ slotLines "hyprmux-pin" (n:
      "set -gF " + popt n + " '#{window_id}' \\; display-message -d " + ms hintMs + " '" + hints.pinnedPrefix + n + "'")
    ++ [ ("bind -T hyprmux-pin Any " + cancelMsg) ]
    ++ slotLines "hyprmux-swap" (n:
      "set -gF @hyprmux-swap-a '#{" + popt n + "}' \\; switch-client -T hyprmux-swap2 \\; display-message -d "
      + ms prefixMs + " '" + hints.swapSecond + "'")
    ++ [ ("bind -T hyprmux-swap Any set -gqu @hyprmux-swap-a \\; " + cancelMsg) ]
    ++ slotLines "hyprmux-swap2" swap2
    ++ [ ("bind -T hyprmux-swap2 Any set -gqu @hyprmux-swap-a \\; set -gqu @hyprmux-swap-b \\; " + cancelMsg) ]
    ++ [ ("set-hook -g 'window-unlinked[" + ms hookIndex + "]' \"" + prune " ; " + "\"") ]
  ) + "\n"
