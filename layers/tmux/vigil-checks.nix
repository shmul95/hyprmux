# vigil takeover: with tshmux off, hyprmux carries tshmux's vigil cascade. The stub
# below mirrors the real contract (tshmux: vigil-tmux.enable = mkDefault (enable &&
# vigil.enable); vigil: run-shell into programs.tshmux.extraConfig only while tshmux
# is on), so no vigil or tshmux input is needed.
{ self, inputs, ... }:
{
  perSystem = { pkgs, lib, ... }:
    let
      vigilPkg = pkgs.writeTextDir "share/tmux-plugins/vigil/vigil.tmux" "";
      line = ''run-shell "${vigilPkg}/share/tmux-plugins/vigil/vigil.tmux"'';
      stub = { config, ... }: {
        options.programs.tshmux = {
          enable = lib.mkOption { type = lib.types.bool; default = false; };
          extraConfig = lib.mkOption { type = lib.types.lines; default = ""; };
          vigil.enable = lib.mkOption { type = lib.types.bool; default = true; };
        };
        options.programs."vigil-tmux" = {
          enable = lib.mkOption { type = lib.types.bool; default = false; };
          package = lib.mkOption { type = lib.types.package; default = vigilPkg; };
        };
        config.programs."vigil-tmux".enable =
          lib.mkDefault (config.programs.tshmux.enable && config.programs.tshmux.vigil.enable);
        config.programs.tshmux.extraConfig =
          lib.mkIf (config.programs."vigil-tmux".enable && config.programs.tshmux.enable) (lib.mkAfter "${line}\n");
      };
      hm = extra: (inputs.home-manager.lib.homeManagerConfiguration {
        inherit pkgs;
        modules = [
          self.homeManagerModules.default
          { home = { username = "u"; homeDirectory = "/home/u"; stateVersion = "24.11"; }; }
          { programs.hyprmux.enable = true; }
        ] ++ extra;
      }).config;
      cases = {
        # tshmux off, vigil wanted: hyprmux enables vigil and injects its line
        takeover = hm [ stub ];
        # suite switch off: no vigil
        vigilOff = hm [ stub { programs.tshmux.vigil.enable = false; } ];
        # an explicit user value beats hyprmux's cascade
        userOff = hm [ stub { programs."vigil-tmux".enable = false; } ];
        # bridge off: hyprmux leaves vigil alone
        noBridge = hm [ stub { programs.hyprmux.tmux.bridgeLegacyExtraConfig = false; } ];
        # no vigil in the evaluation at all
        plain = hm [ ];
      };
      enableFailures =
        lib.optional (!cases.takeover.programs."vigil-tmux".enable) "takeover: vigil-tmux.enable must be true"
        ++ lib.optional cases.vigilOff.programs."vigil-tmux".enable "vigilOff: vigil-tmux.enable must be false"
        ++ lib.optional cases.userOff.programs."vigil-tmux".enable "userOff: explicit false must win"
        ++ lib.optional cases.noBridge.programs."vigil-tmux".enable "noBridge: vigil-tmux must keep tshmux's cascade (false)";
      conf = c: c.home.file.".tmux.conf".source;
    in
    {
      checks.tmux-vigil-takeover = pkgs.runCommand "tmux-vigil-takeover" { } ''
        set -u
        fail() { echo "FAIL: $*" >&2; exit 1; }
        ${lib.optionalString (enableFailures != [ ]) ''
          fail ${lib.escapeShellArg (lib.concatStringsSep "; " enableFailures)}
        ''}
        n() { grep -cF ${lib.escapeShellArg line} "$1" || true; }
        [ "$(n ${conf cases.takeover})" = 1 ] || fail "takeover: expected exactly one vigil line"
        [ "$(grep -v '^$' ${conf cases.takeover} | tail -1)" = ${lib.escapeShellArg line} ] \
          || fail "takeover: vigil line must be the last line (where tshmux put it)"
        for c in ${conf cases.vigilOff} ${conf cases.userOff} ${conf cases.noBridge} ${conf cases.plain}; do
          [ "$(n "$c")" = 0 ] || fail "vigil line present where it must not be: $c"
        done
        echo ok > $out
      '';
    };
}
