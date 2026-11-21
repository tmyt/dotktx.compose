#!/usr/bin/env bash
# Run from any working directory; additional arguments are passed to dotnet pack.
# Packages are not published yet.
set -euo pipefail
REPO="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
cd "$REPO"
for project in Annotation RuntimeAnnotation Collection Runtime; do
  dotnet pack "$REPO/src/$project/$project.ktproj" --configuration Release "$@"
done
