#!/usr/bin/env bash
# Rebuild and pack every package into artifacts/packages; additional arguments are passed to dotnet build.
set -euo pipefail
REPO="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
cd "$REPO"
OUT="$REPO/artifacts/packages"
rm -f "$OUT"/DotKtX.AndroidX.*.nupkg
dotnet pack "$REPO/src/Compiler/Compiler.proj" --configuration Release -o "$OUT"
# Rebuild so that no package carries a stale assembly.
dotnet build "$REPO/src/Runtime/Runtime.ktproj" --configuration Release -t:Rebuild -m:1 "$@"
for project in Annotation RuntimeAnnotation Collection Runtime; do
  dotnet pack "$REPO/src/$project/$project.ktproj" --configuration Release --no-build --no-restore -m:1 -o "$OUT"
done
ls "$OUT"/DotKtX.AndroidX.*.nupkg
