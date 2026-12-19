{
  description = "A utility to create script wrappers in nix flakes";

  inputs = {
    gvpkgs.url = "github:givikuna/gvpkgs";
  };

  outputs = { self, gvpkgs }: {
    lib = {
      mkScript =
        pkgs:
        {
          customInterpreters ? { },
          env ? { },
          src ? null,
          executeFromRoot ? true,
        }:
        command-name: file-path:
        let
          system = pkgs.stdenv.hostPlatform.system;

          fileName = baseNameOf file-path;
          extMatch = builtins.match ".+\\.([^.]+)$" fileName;
          rawExt = if extMatch != null then builtins.head extMatch else null;
          ext = if rawExt != null then pkgs.lib.toLower rawExt else null;

          livescriptPkg =
            if pkgs ? livescript then
              pkgs.livescript
            else if gvpkgs.packages ? ${system} && gvpkgs.packages.${system} ? livescript then
              gvpkgs.packages.${system}.livescript
            else
              throw "mkScript: livescript is not available for '${system}' (gvpkgs supports x86_64-linux, aarch64-linux, aarch64-darwin).";

          crystalRunner = pkgs.writeShellScript "mkscript-crystal-run" ''
            target="$1"
            shift
            exec ${pkgs.crystal}/bin/crystal run "$target" -- "$@"
          '';

          haxeRunner = pkgs.writeShellScript "mkscript-haxe-run" ''
            target="$1"
            shift
            exec ${pkgs.haxe}/bin/haxe \
              -cp "$(${pkgs.coreutils}/bin/dirname "$target")" \
              --run "$(${pkgs.coreutils}/bin/basename "$target" .hx)" \
              "$@"
          '';

          defaultInterpreters = {
            # Shells
            "sh" = "${pkgs.bash}/bin/bash";
            "zsh" = "${pkgs.zsh}/bin/zsh";
            "fish" = "${pkgs.fish}/bin/fish";
            "elv" = "${pkgs.elvish}/bin/elvish";
            "nu" = "${pkgs.nushell}/bin/nu";

            # General-purpose scripting
            "py" = "${pkgs.python3}/bin/python3";
            "js" = "${pkgs.nodejs}/bin/node";
            "ts" = "${pkgs.deno}/bin/deno run";
            "coffee" = "${pkgs.coffeescript}/bin/coffee";
            "ls" = "${livescriptPkg}/bin/lsc";
            "rb" = "${pkgs.ruby}/bin/ruby";
            "pl" = "${pkgs.perl}/bin/perl";
            "raku" = "${pkgs.rakudo}/bin/raku";
            "lua" = "${pkgs.lua}/bin/lua";
            "php" = "${pkgs.php}/bin/php";
            "awk" = "${pkgs.gawk}/bin/awk -f";
            "tcl" = "${pkgs.tcl}/bin/tclsh";
            "jl" = "${pkgs.julia}/bin/julia";
            "dart" = "${pkgs.dart}/bin/dart run";

            # Lisps & functional
            "rkt" = "${pkgs.racket}/bin/racket";
            "lisp" = "${pkgs.sbcl}/bin/sbcl --script";
            "cl" = "${pkgs.sbcl}/bin/sbcl --script";
            "scm" = "${pkgs.guile}/bin/guile";
            "clj" = "${pkgs.clojure}/bin/clojure -M";
            "janet" = "${pkgs.janet}/bin/janet";
            "hy" = "${pkgs.hy}/bin/hy";
            "fnl" = "${pkgs.fennel}/bin/fennel";
            "ml" = "${pkgs.ocaml}/bin/ocaml";
            "hs" = "${pkgs.ghc}/bin/runghc";

            # JVM & compiled-as-script
            "kts" = "${pkgs.kotlin}/bin/kotlinc -script";
            "groovy" = "${pkgs.groovy}/bin/groovy";
            "cr" = "${crystalRunner}";
            "hx" = "${haxeRunner}";
            "swift" = "${pkgs.swift}/bin/swift";
          };

          interpreters = defaultInterpreters // customInterpreters;

          shebangMap = {
            sh = interpreters.sh;
            bash = interpreters.sh;
            zsh = interpreters.zsh;
            fish = interpreters.fish;
            elvish = interpreters.elv;
            nu = interpreters.nu;
            python = interpreters.py;
            python3 = interpreters.py;
            node = interpreters.js;
            deno = interpreters.ts;
            coffee = interpreters.coffee;
            lsc = interpreters.ls;
            ruby = interpreters.rb;
            perl = interpreters.pl;
            raku = interpreters.raku;
            lua = interpreters.lua;
            php = interpreters.php;
            awk = interpreters.awk;
            gawk = interpreters.awk;
            tclsh = interpreters.tcl;
            julia = interpreters.jl;
            dart = interpreters.dart;
            racket = interpreters.rkt;
            sbcl = interpreters.lisp;
            guile = interpreters.scm;
            clojure = interpreters.clj;
            janet = interpreters.janet;
            hy = interpreters.hy;
            fennel = interpreters.fnl;
            ocaml = interpreters.ml;
            runghc = interpreters.hs;
            runhaskell = interpreters.hs;
            kotlinc = interpreters.kts;
            groovy = interpreters.groovy;
            crystal = interpreters.cr;
            swift = interpreters.swift;
          };

          parseShebang =
            let
              targetPath = src + "/${file-path}";
              content = builtins.readFile targetPath;
              firstLine = pkgs.lib.removeSuffix "\r" (builtins.head (pkgs.lib.splitString "\n" content));
              shebangMatch = builtins.match "^#![ \t]*(.*)$" firstLine;
              shebangRaw = if shebangMatch != null then builtins.head shebangMatch else "";
              tokens = builtins.filter (t: t != "") (
                pkgs.lib.splitString " " (pkgs.lib.replaceStrings [ "\t" ] [ " " ] shebangRaw)
              );
              cmd =
                if tokens == [ ] then
                  ""
                else if baseNameOf (builtins.head tokens) == "env" then
                  let
                    candidates = builtins.filter (t: !(pkgs.lib.hasPrefix "-" t) && !(pkgs.lib.hasInfix "=" t)) (
                      builtins.tail tokens
                    );
                  in
                  if candidates != [ ] then baseNameOf (builtins.head candidates) else ""
                else
                  baseNameOf (builtins.head tokens);
            in
            if cmd != "" && shebangMap ? ${cmd} then
              shebangMap.${cmd}
            else
              throw "mkScript: unsupported shebang '${shebangRaw}' in ${file-path}. Add a customInterpreter or use a standard extension.";

          interpreter =
            if rawExt != null && interpreters ? ${rawExt} then
              interpreters.${rawExt}
            else if ext != null && interpreters ? ${ext} then
              interpreters.${ext}
            else if rawExt != null then
              throw "mkScript: unsupported extension '.${rawExt}' in ${file-path}. Add it via customInterpreters."
            else if src != null then
              parseShebang
            else
              throw "mkScript: no extension found for ${file-path}. To enable shebang parsing, pass 'src = ./.;' in the mkScript config.";

          envLines = pkgs.lib.concatStringsSep "\n" (
            pkgs.lib.mapAttrsToList (k: v: "export ${k}=${pkgs.lib.escapeShellArg (toString v)}") env
          );

          targetResolution =
            if executeFromRoot then
              ''
                ROOT_DIR=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
                TARGET="$ROOT_DIR/${file-path}"
              ''
            else if src != null then
              ''
                TARGET="${src}/${file-path}"
              ''
            else
              ''
                TARGET="${file-path}"
              '';
        in
        pkgs.writeShellApplication {
          name = command-name;
          text = ''
            ${envLines}

            ${targetResolution}

            if [ ! -f "$TARGET" ]; then
              echo "error: mkScript cannot find $TARGET" >&2
              exit 1
            fi

            exec ${interpreter} "$TARGET" "$@"
          '';
        };
    };
  };
}
