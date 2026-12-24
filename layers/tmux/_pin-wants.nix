# Literal expectations for tmux-pin-render (written out from the plan contract;
# NOT derived from the renderer). Repeated slot lines are templates with the
# marker @N@ expanded over 0..9; @LIVE@ / @DEAD@ markers are the two probed
# liveness formats (typed out once below).
{ lib }:
let
  s = "'";
  nl = builtins.concatStringsSep "\n";
  slots = map toString (lib.range 0 9);
  each = tmpl: map (n: builtins.replaceStrings [ "@N@" ] [ n ] tmpl) slots;
  fmt = o: t: builtins.replaceStrings [ "@O@" ] [ o ] t;

  liveT = "#{&&:#{@O@},#{m:* #{@O@} *,#{S:#{W: #{window_id} }}}}";
  deadT = "#{&&:#{@O@},#{!:#{m:* #{@O@} *,#{S:#{W: #{window_id} }}}}}";

  # one conditional unset per slot
  pruneT = "if -F ${s}${deadT}${s} ${s}set -gu @hyprmux-pin-@N@${s}";
  pruneTop = builtins.concatStringsSep " \\; " (map (n: builtins.replaceStrings [ "@N@" "@O@" ] [ n "@hyprmux-pin-${n}" ] pruneT) slots);
  pruneBr = builtins.concatStringsSep " ; " (map (n: builtins.replaceStrings [ "@N@" "@O@" ] [ n "@hyprmux-pin-${n}" ] pruneT) slots);

  swapA = fmt "@hyprmux-swap-a" liveT;
  swapB = fmt "@hyprmux-swap-b" liveT;

  expiryTop = ''run-shell -b -d 2 'tmux if -F "##{&&:##{==:##{@hyprmux-cap},#{@hyprmux-cap}},##{m:hyprmux-*,##{L:##{?##{==:##{client_name},#{q:client_name}},##{client_key_table},}}}}" "switch-client -c #{q:client_name} -T root ; set -gqu @hyprmux-swap-a ; set -gqu @hyprmux-swap-b" 2>/dev/null${s}'';
  expiryBr = ''run-shell -b -d 2 'tmux if -F \"##{&&:##{==:##{@hyprmux-cap},#{@hyprmux-cap}},##{m:hyprmux-*,##{L:##{?##{==:##{client_name},#{q:client_name}},##{client_key_table},}}}}\" \"switch-client -c #{q:client_name} -T root ; set -gqu @hyprmux-swap-a ; set -gqu @hyprmux-swap-b\" 2>/dev/null${s}'';

  capSet = "set -gF @hyprmux-cap ${s}#{e|+:#{@hyprmux-cap},1}${s}";
  entryTop = tbl: hint: extra:
    "switch-client -T ${tbl} \\; ${pruneTop} \\; ${extra}${capSet} \\; display-message -d 2000 ${s}${hint}${s} \\; ${expiryTop}";
  entryBr = tbl: hint: extra:
    "switch-client -T ${tbl} ; ${pruneBr} ; ${extra}${capSet} ; display-message -d 2000 ${s}${hint}${s} ; ${expiryBr}";
  swapTop = "set -gqu @hyprmux-swap-a \\; set -gqu @hyprmux-swap-b \\; ";
  swapBr = "set -gqu @hyprmux-swap-a ; set -gqu @hyprmux-swap-b ; ";

  guard = ''if-shell -b ${s}[ -z "$HYPRLAND_INSTANCE_SIGNATURE" ]${s}'';

  jumpBody = n: ''if -F ${s}${fmt "@hyprmux-pin-${n}" liveT}${s} { run-shell -C ${s}switch-client -t #{@hyprmux-pin-${n}}${s} } { set -gqu @hyprmux-pin-${n} ; display-message -d 1500 ${s}pin: slot ${n} is empty${s} }'';

  swap2Tmpl = ''bind -T hyprmux-swap2 @N@ set -gF @hyprmux-swap-b ${s}#{@hyprmux-pin-@N@}${s} \; if -F ${s}#{&&:${swapA},#{&&:${swapB},#{!=:#{@hyprmux-swap-a},#{@hyprmux-swap-b}}}}${s} { run-shell -C ${s}swap-window -s #{@hyprmux-swap-a} -t #{@hyprmux-swap-b}${s} ; display-message -d 1500 ${s}swapped${s} ; set -gqu @hyprmux-swap-a ; set -gqu @hyprmux-swap-b } { display-message -d 1500 ${s}swap: need two different pinned slots${s} ; ${pruneBr} ; set -gqu @hyprmux-swap-a ; set -gqu @hyprmux-swap-b }'';

  entryPin = "bind -n M-n " + entryTop "hyprmux-pin" "pin: press slot 0-9" "";
  entrySwap = "bind -n M-s " + entryTop "hyprmux-swap" "swap: press two slots" swapTop;
  hook = "set-hook -g ${s}window-unlinked[77]${s} \"${pruneBr}\"";
in
{
  inherit entryPin entrySwap hook;

  guardedPin = "bind -n M-n ${guard} { " + entryBr "hyprmux-pin" "pin: press slot 0-9" "" + " }";
  guardedJump5 = "bind -n M-5 ${guard} { " + jumpBody "5" + " }";

  full = nl (
    [ "# hyprmux pin / jump / swap (generated)" entryPin ]
    ++ map (n: "bind -n M-${n} " + jumpBody n) slots
    ++ [ entrySwap ]
    ++ each "bind -T hyprmux-pin @N@ set -gF @hyprmux-pin-@N@ ${s}#{window_id}${s} \\; display-message -d 1500 ${s}pinned to @N@${s}"
    ++ [ "bind -T hyprmux-pin Any display-message -d 1000 ${s}cancelled${s}" ]
    ++ each "bind -T hyprmux-swap @N@ set -gF @hyprmux-swap-a ${s}#{@hyprmux-pin-@N@}${s} \\; switch-client -T hyprmux-swap2 \\; display-message -d 2000 ${s}swap: press second slot${s}"
    ++ [ "bind -T hyprmux-swap Any set -gqu @hyprmux-swap-a \\; display-message -d 1000 ${s}cancelled${s}" ]
    ++ each swap2Tmpl
    ++ [ "bind -T hyprmux-swap2 Any set -gqu @hyprmux-swap-a \\; set -gqu @hyprmux-swap-b \\; display-message -d 1000 ${s}cancelled${s}" hook ]
  ) + "\n";
}
