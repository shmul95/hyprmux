# nvim attrset not injected in Phase 1 (shmulvim HM hard-codes its nvf module
# list); wired in Phase 2 (D-C). Inert placeholder; programs.shmulvim untouched.
{ ... }: {
  flake.hyprmux.homeModules.nvim = { ... }: { };
}
