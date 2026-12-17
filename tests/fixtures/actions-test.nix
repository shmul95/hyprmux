# Test-only fixture actions. NEVER imported by default outputs; used by the
# ownership/conflict/guard checks. Function of the marker path.
{ marker ? "/tmp/hyprmux-fixture-marker" }:
{
  fixtureCreate = {
    class = "structural";
    level = "window";
    bindings = {
      nvim = [ { key = "<A-F9>"; context = "n"; } ];
      tmux = [ { key = "M-F9"; context = "root"; } ];
      hyprland = [ { key = "ALT, F9"; context = "global"; } ];
    };
    cmd = {
      tmux = ''run-shell "echo hit >> ${marker}"'';
      nvim = "lua vim.g.fixture_hit = (vim.g.fixture_hit or 0) + 1";
    };
  };

  fixtureNav = {
    class = "nav";
    level = "pane";
    bindings = {
      nvim = [ { key = "<A-F10>"; context = "n"; } ];
      tmux = [ { key = "M-F10"; context = "root"; } ];
    };
  };

  # Deliberate clash, kept apart so `fixtures // {}` never includes it by accident.
  clash = {
    clashA = {
      class = "structural";
      level = "window";
      bindings.tmux = [ { key = "M-F8"; context = "root"; } ];
      cmd.tmux = "display-message clashA";
    };
    clashB = {
      class = "structural";
      level = "window";
      bindings.tmux = [ { key = "M-F8"; context = "root"; } ];
      cmd.tmux = "display-message clashB";
    };
  };
}
