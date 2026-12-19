# mkScript Flake

A Nix flake utility that creates runnable shell commands from your project scripts, automatically detecting the correct interpreter based on the file extension.

It will create a nix package with `writeShellScriptBin`.

It ensures your scripts always execute relative to root of your Git repository, so you can run them from any subdirectory without breaking relative paths.

## Supported Languages

Out of the box: `.sh`, `.zsh`, `.fish`, `.py`, `.js`, `.ts` (via deno), `.coffee`, `.ls` (LiveScript), `.raku`, `.clj`, `.janet`, `.hy`, `.fnl`, `.ml` (OCaml), `.hs`, `.kts` (Kotlin), `.groovy`, `.cr`, `.hx`, `.swift`, `.nu`, `.elv`, `rkt`, `.rb`, `.pl`, `.lua`, `.php`, `.awk`, `.lisp`, `.cl`.

## Basic Usage

In your project's `flake.nix`:

```Nix
{
    inputs = {
        nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
        mk-script.url = "github:givikuna/nix-mkScript";
    };

    outputs = { self, nixpkgs, mk-script }:
    let
        system = "x86_64-linux";
        pkgs = nixpkgs.legacyPackages.${system};

        mkScript = mk-script.lib.mkScript pkgs {};
    in {
        devShells.${system}.default = pkgs.mkShell {
            buildInputs = [
                (mkScript "format" "scripts/format.py")
                (mkScript "clean" "scripts/clean.sh")
            ];
        };
    };
}
```

## Overriding and Adding Interpreters

You can override default interpreters or add new ones by passing `customInterpreters`:

```Nix
let
    mkScript = mk-script.lib.mkScript pkgs {
        customInterpreters = {
            # overriding
            "py" = "${pkgs.python311}/bin/python3.11";

            # adding a new language
            "go" = "${pkgs.go}/bin/go run";
        };
    };
in {
    ...
}
```

## Usage with `flake-parts`

```nix
{
    description = "Some project using flake-parts";

    inputs = {
        nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
        flake-parts.url = "github:hercules-ci/flake-parts";

        mk-script.url = "github:givikuna/nix-mkScript";
    };

    outputs = inputs@{ flake-parts, nixpkgs, mk-script, ... }:
        flake-parts.lib.mkFlake { inherit inputs; } {
            systems = [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" "x86_64-darwin" ];

            perSystem = { pkgs, system, ... }:
                let
                    mkScript = mk-script.lib.mkScript pkgs {};
                in
                {
                    devShells.default = pkgs.mkShell {
                        packages = [
                            (mkScript "build-docs" "scripts/build.py")
                            (mkScript "lint" "scripts/lint.nu")
                        ];
                    };
                };
    };
}
```

## Usage with `flake-utils`

```Nix
{
    description = "Some project using flake-utils";

    inputs = {
        nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
        flake-utils.url = "github:numtide/flake-utils";

        mk-script.url = "github:givikuna/nix-mkScript";
    };

    outputs = { self, nixpkgs, flake-utils, mk-script }:
        flake-utils.lib.eachDefaultSystem (system:
            let
                pkgs = nixpkgs.legacyPackages.${system};
                mkScript = mk-script.lib.mkScript pkgs {};
            in
            {
                devShells.default = pkgs.mkShell {
                    packages = [
                        (mkScript "build-docs" "scripts/build.py")
                        (mkScript "lint" "scripts/lint.nu")
                    ];
                };
            });
}
```

## Shebang Parsing

For scripts without an extension, `mkScript` will read the shebang to know what it does.

Because Nix requires pure evaluation you must in `src = ./.;` to give permissions to read files during eval.

```Nix
let
    mkScript = mk-script.lib.mkScript pkgs {
        src = ./.;
    };
in
pkgs.mkShell {
    buildInputs = [
        (mkScript "deploy" "scripts/deploy")
    ];
}
```

## Env Variable Injection

You can hardcode specific environment variables into the scripts.

```Nix
let
    mkScript = mk-script.lib.mkScript pkgs {
        env = {
            DEBUG = "1";
            DATABASE_URL = "postgres://localhost:5432/dev";
            GREETING = "wazzup";
        };
    };
in
pkgs.mkShell {
    buildInputs = [
        (mkScript "start" "scripts/start.js")
    ];
}
```

## Execute from Non-Root

By default `mkScript` resolves scripts dynamically against the root of your current git repo at runtime.

But sometimes, this isn't ideal.
Say if you're doing a global installation, or whatever else.

You can disable the root execution by passing in a flag:

```Nix
let
    mkScript = mk-script.lib.mkScript pkgs {
        executeFromRoot = false;
        src = ./.;
    };
in
pkgs.mkShell {
    buildInputs = [
        (mkScript "deploy" "scripts/deploy")
    ];
}
```

## Language Specific

### Common Lisp

If there is a need for a third-party Lisp library (available in `nixpkgs`), one can override the customInterpreters as follows:

```Nix
{
mkScript = mk-script.lib.mkScript pkgs {
    customInterpreters = {
        "lisp" =
            "${pkgs.sbcl.withPackages (ps: [ ps.alexandria ps.cl-ppcre ])}/bin/sbcl --script";
    };
};
}
```

Now, you have access to `alexandria` or `cl-ppcre` or else.
