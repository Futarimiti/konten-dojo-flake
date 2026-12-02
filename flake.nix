{
  description = "魂天道场 · 基于 Mortal v3 的本地日麻决策训练与实战平台";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs";
    flake-parts.url = "github:hercules-ci/flake-parts";
    konten-dojo = {
      url = "github:iqichen/konten-dojo";
      flake = false;
    };
    riichienv.url = "github:Futarimiti/riichienv-flake";
    mortal.url = "github:Futarimiti/mortal-flake";
    modelWeight = {
      url = "https://huggingface.co/haor/Mortal-S42/resolve/main/weights/s42-inference.pth";
      flake = false;
    };
  };

  outputs =
    inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } (
      { inputs, ... }:
      {
        perSystem =
          { system, pkgs, ... }:
          let
            python3 = pkgs.python314;
            riichienv = inputs.riichienv.packages.${system}.riichienv.override {
              inherit python3;
            };
            riichi' = inputs.mortal.packages.${system}.py-libriichi.overrideAttrs (old: {
              # konten-dojo (mortal_engine.py, class V4PlayerState) expects the
              # mjai Bot object to expose a `.state` attribute returning a
              # PlayerState:
              #
              #     @property
              #     def _rs(self):
              #         return self._bot.state
              #                          ^^^^^
              #
              # Every property in V4PlayerState (self_riichi_accepted,
              # akas_in_hand, ...) dereferences through `_rs`, so without
              # `.state` the server starts fine but crashes on the first
              # /api/state or /api/puzzle request with:
              #
              #     AttributeError: 'builtins.Bot' object has no attribute
              #     'state'
              #
              # Upstream libriichi (Equim-chan/Mortal) does NOT expose this. Its
              # Bot keeps a PlayerState internally but only binds `react()` to
              # Python. The `.state` getter is an shinkuan/Akagi modification
              # that ships ONLY in *their* pre-built wheels (which konten-dojo
              # uses in requirements.txt); their (v2 branch) libriichi/
              # directory contains only built artifacts, not source (why the
              # fuck would you distribute artifacts rather than source code on
              # an open-SOURCE platform are you stupid??? is this really how you
              # use github??) and cannot be vendored, and I am building
              # libriichi from source from upstream, so I re-apply the one-line
              # change myself, from
              #
              #     state: PlayerState,
              #
              # to
              #
              #     #[pyo3(get)]
              #     state: PlayerState,
              #
              # A `#[pyo3(get)]` on a `#[pyclass]-typed` field makes PyO3 hand
              # Python a fresh clone per access. That snapshot semantics is
              # exactly what konten-dojo needs: its `_rs` is a `@property` that
              # re-fetches `self._bot.state` on every attribute read, so it
              # never holds a reference across a `react()` call and never sees a
              # stale snapshot.
              #
              # Drop this patch when:
              # * upstream libriichi starts exposing `.state` itself, or
              # * konten-dojo is adapted to the stock react()-only API and stops
              #   touching bot.state in mortal_engine.py.
              #
              # Note that the multiline patterns are indent-sensitive. The
              # source code uses 4-space indent.
              postPatch =
                (old.postPatch or "")
                + "\n"
                + ''
                  substituteInPlace libriichi/src/mjai/bot.rs --replace-fail \
                    'agent: MortalBatchAgent,
                      state: PlayerState,' \
                    'agent: MortalBatchAgent,
                      #[pyo3(get)]
                      state: PlayerState,'
                '';
            });
          in
          {
            packages = rec {
              default = konten-dojo;
              konten-dojo = pkgs.callPackage ./konten-dojo.nix {
                inherit (inputs) modelWeight;
                inherit python3 riichienv;
                src = inputs.konten-dojo;
                version = "1.7.0";
                riichi = riichi';
              };
            };
          };

        systems = [
          "x86_64-linux"
          "aarch64-linux"
          "x86_64-darwin"
          "aarch64-darwin"
        ];
      }
    );

  nixConfig = {
    extra-substituters = [ "https://futarimiti.cachix.org" ];
    extra-trusted-public-keys = [
      "futarimiti.cachix.org-1:IGMsvnbRz4LniUy06SNfCVJfLxt6rV3c33//Fb75/2g=c"
    ];
  };
}
