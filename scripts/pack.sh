#!/usr/bin/env bash
# Pack the runtime graph and, unless --runtime-only, the compiler plugin.
# --no-build reuses the Release build produced by verify.sh.
set -euo pipefail
REPO="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
cd "$REPO"
OUT="$REPO/artifacts/packages"
rm -f "$OUT"/DotKtX.AndroidX.*.nupkg
compiler=true
build=true
while (( $# )); do
  case "$1" in
    --runtime-only) compiler=false ;;
    --no-build) build=false ;;
    *) break ;;
  esac
  shift
done
if $build; then
  bash "$REPO/scripts/build.sh" -t:Rebuild -m:1 "$@"
fi
if $compiler; then
  dotnet pack "$REPO/src/Compiler/Compiler.proj" --configuration Release --no-build --no-restore -o "$OUT"
fi
for project in Annotation RuntimeAnnotation Collection Runtime; do
  dotnet pack "$REPO/src/$project/$project.ktproj" --configuration Release --no-build --no-restore -m:1 -o "$OUT"
done
ls "$OUT"/DotKtX.AndroidX.*.nupkg
