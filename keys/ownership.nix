# Pure ownership and conflict core (D2, D3, D4).
# Interpretation: D2 says only the outermost layer "binds" a structural action;
# D6 needs inner layers to carry a guarded runtime fallback when the outer layer
# is only conditionally present. Both hold: the owner binds unconditionally,
# inner enabled layers with bindings bind guarded. With hyprland off the owner
# is tmux and tmux is unguarded (LAYER-02).
{ lib, ... }: {
  flake.hyprmux.lib =
    let
      layerOrder = [ "nvim" "tmux" "hyprland" ];
      runtimeEnv = { tmux = "TMUX"; hyprland = "HYPRLAND_INSTANCE_SIGNATURE"; };
      defaultLayers = { nvim = true; tmux = true; kitty = true; hyprland = false; };
      # nav/static layers: kitty is static, outside the structural chain.
      allLayers = layerOrder ++ [ "kitty" ];

      rank = layer: lib.lists.findFirstIndex (l: l == layer) (-1) layerOrder;
      classOf = a: a.class or "static";

      bindingsOf = a:
        lib.mapAttrs (_: v: if builtins.isList v then v else [ v ]) (a.bindings or { });

      hasB = enabled: a: layer:
        (enabled.${layer} or false) && ((bindingsOf a).${layer} or [ ]) != [ ];

      ownersOf = enabled: a:
        if classOf a == "structural" then
          let outer = lib.filter (l: hasB enabled a l) (lib.reverseList layerOrder);
          in lib.take 1 outer
        else lib.filter (l: hasB enabled a l) allLayers;

      ownerOf = enabled: a:
        let o = if classOf a == "structural" then ownersOf enabled a else [ ];
        in if o == [ ] then null else builtins.head o;

      bindMode = enabled: a: layer:
        if !(hasB enabled a layer) then "none"
        else if classOf a != "structural" then "own"
        else
          let o = ownerOf enabled a; in
          if o == layer then "own"
          else if o != null && rank layer >= 0 && rank layer < rank o then "guarded"
          else "none";

      guardEnvs = enabled: a: layer:
        map (l: runtimeEnv.${l})
          (lib.filter (l: rank l > rank layer && hasB enabled a l && runtimeEnv ? ${l}) layerOrder);

      activeBindings = enabled: actions:
        lib.concatMap
          (name:
            let a = actions.${name}; in
            lib.concatMap
              (layer:
                let mode = bindMode enabled a layer; in
                lib.optionals (mode != "none")
                  (map (b: { action = name; inherit layer mode; inherit (b) context key; })
                    (bindingsOf a).${layer}))
              allLayers)
          (lib.sort (x: y: x < y) (builtins.attrNames actions));

      conflicts = enabled: actions:
        let
          act = activeBindings enabled actions;
          groups = builtins.groupBy (b: "${b.layer}\u0000${b.context}\u0000${b.key}") act;
        in
        lib.concatMap
          (k:
            let
              g = groups.${k};
              names = lib.unique (map (b: b.action) g);
              first = builtins.head g;
              extra = builtins.length names - 2;
            in
            lib.optional (builtins.length names >= 2) {
              inherit (first) layer context key;
              actions = lib.take 2 names;
              message =
                "hyprmux: key conflict in layer '${first.layer}', context '${first.context}', key '${first.key}': actions '${builtins.elemAt names 0}' and '${builtins.elemAt names 1}'"
                + lib.optionalString (extra > 0) " (and ${toString extra} more)";
            })
          (builtins.attrNames groups);

      assertNoConflicts = enabled: actions:
        let c = conflicts enabled actions; in
        if c == [ ] then actions
        else builtins.throw (lib.concatStringsSep "\n" (map (x: x.message) c));

      unowned = enabled: actions:
        lib.filter
          (n: classOf actions.${n} == "structural" && ownerOf enabled actions.${n} == null
            && !(actions.${n}.optionalOwner or false))
          (builtins.attrNames actions);
    in
    {
      inherit layerOrder runtimeEnv defaultLayers bindingsOf ownersOf ownerOf
        bindMode guardEnvs activeBindings conflicts assertNoConflicts unowned;
    };
}
