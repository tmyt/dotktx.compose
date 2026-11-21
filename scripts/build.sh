#!/usr/bin/env bash
# Run from any working directory; additional arguments are passed to dotnet build.
set -euo pipefail
REPO="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
cd "$REPO"
for project in Annotation RuntimeAnnotation Collection Runtime; do
  dotnet build "$REPO/src/$project/$project.ktproj" --configuration Release "$@"
done
