# Pure renderer: structural table actions with tmux bindings -> tmux config
# text, by ownership. Returns "" when no structural action produces a tmux bind
# (always the case for the real default table). Non-structural actions (focus)
# keep their own renderer (_render.nix). Actions carrying a `renderer` attribute
# (pin, pinJump, swap -> layers/tmux/_pin.nix) are skipped here, so the default
# render stays the empty string.
{ lib, own, enabled, actions }:
let
  structural = lib.filterAttrs (_: a: (a.class or "static") == "structural" && !(a ? renderer)) actions;
  binds = lib.filter (b: b.layer == "tmux")
    (own.activeBindings enabled structural);
  tbl = ctx: if ctx == "root" then "-n" else "-T ${ctx}";
  # Plain concatenation, not an indented string: `''[ -z "$${e}" ]''` leaves a
  # literal `$${e}` (the $$ pair suppresses the interpolation) and `''${e}`
  # drops the dollar entirely. We need `[ -z "$ENV" ]`.
  guardTest = envs:
    lib.concatMapStringsSep " && " (e: "[ -z \"$" + e + "\" ]") envs;
  line = b:
    let
      a = actions.${b.action};
      cmd = a.cmd.tmux;
      envs = own.guardEnvs enabled a "tmux";
    in
    if b.mode == "own" then "bind ${tbl b.context} ${b.key} ${cmd}"
    else "bind ${tbl b.context} ${b.key} if-shell -b '${guardTest envs}' { ${cmd} }";
  anyGuarded = lib.any (b: b.mode == "guarded") binds;
in
if binds == [ ] then ""
else
  lib.concatStringsSep "\n"
    ([ "# hyprmux structural binds (generated)" ]
      ++ lib.optional anyGuarded "set -ga update-environment HYPRLAND_INSTANCE_SIGNATURE"
      ++ map line binds)
  + "\n"
