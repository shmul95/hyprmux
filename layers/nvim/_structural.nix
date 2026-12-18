# Pure renderer: structural table actions with nvim bindings -> nvf module
# attrset, by ownership. Returns { } when no structural action produces an
# active nvim binding (always the case for the real default table); callers
# append the module only when non-empty so the default output stays
# byte-identical. Non-structural actions (focus via smart-splits) keep their
# own renderers (_render.nix / _smart-splits.nix).
#
# Guard semantics (D6 / LAYER-03): an inner layer that is not the owner maps
# the key but skips the action when an outer layer is present at runtime. nvim
# is innermost, so the guard or-joins one term per outer env from own.guardEnvs
# (`and` binds tighter than `or` in Lua: "any outer env present -> return").
{ lib, own, enabled, actions }:
let
  structural = lib.filterAttrs (_: a: (a.class or "static") == "structural") actions;
  binds = lib.filter (b: b.layer == "nvim")
    (own.activeBindings enabled structural);

  term = e: "vim.env.${e} ~= nil and vim.env.${e} ~= \"\"";

  keymap = b:
    let
      a = actions.${b.action};
      body = "vim.cmd([[${a.cmd.nvim}]])";
      action =
        if b.mode == "own" then "function() ${body} end"
        else "function() if ${lib.concatStringsSep " or " (map term (own.guardEnvs enabled a "nvim"))} then return end ${body} end";
    in
    {
      mode = b.context;
      key = b.key;
      lua = true;
      silent = true;
      desc = "hyprmux ${b.action} [${b.mode}]";
      inherit action;
    };
in
if binds == [ ] then { }
else { vim.keymaps = map keymap binds; }
