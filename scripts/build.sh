#!/usr/bin/env bash
# Run from any working directory; additional arguments are passed to dotnet build.
set -euo pipefail
REPO="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
cd "$REPO"
# Runtime references all three libraries.
exec dotnet build "$REPO/src/Runtime/Runtime.ktproj" --configuration Release "$@"
