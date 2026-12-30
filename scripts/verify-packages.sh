#!/usr/bin/env bash
# Build and run tests/package-smoke against the packages in artifacts/packages (run scripts/pack.sh first).
# The DotKtX.AndroidX.* packages are restored into a fresh cache, so an older copy of the same version
# is never tested; other packages are reused read-only from the global cache.
set -euo pipefail
REPO="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
cd "$REPO"
runtime_packages=("$REPO"/artifacts/packages/DotKtX.AndroidX.Compose.Runtime.[0-9]*.nupkg)
if (( ${#runtime_packages[@]} != 1 )) || [[ ! -f "${runtime_packages[0]}" ]]; then
  echo 'Expected exactly one Compose Runtime package.' >&2
  exit 1
fi
runtime_assets="$(unzip -Z1 "${runtime_packages[0]}")"
hook='tools/hotreload/DotKtX.Compose.HotReload.dll'
for asset in "$hook" tools/hotreload/KeyedEditRegion.kt.in buildTransitive/DotKtX.AndroidX.Compose.Runtime.targets; do
  if ! grep -Fxq "$asset" <<<"$runtime_assets"; then
    echo "Compose Runtime package is missing $asset." >&2
    exit 1
  fi
done
if [[ "$(grep -E '(^|/)DotKtX\.Compose\.HotReload\.dll$' <<<"$runtime_assets")" != "$hook" ]]; then
  echo 'The Compose Hot Reload hook must be present only in tools/hotreload.' >&2
  exit 1
fi
CACHE="$(mktemp -d "${TMPDIR:-/tmp}/dotktx-compose-packages.XXXXXX")"
CACHE="$(cd "$CACHE" && pwd -P)"
trap 'rm -rf "${CACHE:?}"' EXIT
mkdir -p "$CACHE/fallback" "$CACHE/packages"
GLOBAL_PACKAGES="$(DOTNET_CLI_UI_LANGUAGE=en dotnet nuget locals global-packages --list | sed -n 's/^global-packages: //p')"
for directory in "$GLOBAL_PACKAGES"/*; do
  name="$(basename "$directory")"
  case "$name" in dotktx.androidx.*) continue ;; esac
  ln -s "$directory" "$CACHE/fallback/$name"
done
export NUGET_HTTP_CACHE_PATH="$CACHE/http"
export RestorePackagesPath="$CACHE/packages"
export RestoreFallbackFolders="$CACHE/fallback"
project="$REPO/tests/package-smoke/package-smoke.ktproj"
mkdir -p "$REPO/artifacts/verification"
log="$REPO/artifacts/verification/package-smoke.build.log"
if ! dotnet build "$project" --configuration Release --nologo -t:Rebuild >"$log" 2>&1; then
  grep -E "error|warning NU" "$log" | sort -u | head -40; echo "FAILED (full log: $log)"; exit 1
fi
# Exercise the restored provider directly, including when the bootstrap SDK
# predates automatic collection. Live edits are covered by DotKt's paired probe.
cp "$project" "$CACHE/caller.kt"
dotnet msbuild "$project" -nologo -v:q -p:TargetFramework=net10.0 -p:DotKtComposeKeyedRegions=true \
  "-p:DotKtComposeKeyedRegionSource=$CACHE/caller.kt" \
  '-t:DotKtXMaterializeComposeKeyedRegion;DotKtXRegisterComposeHotReloadAdapter' \
  -getItem:DotKtHotReloadAdapter,DotKtCompilerPlugin,KotlinCompile,DotKtHotReloadPluginOption > "$CACHE/adapter.json"
cmp "$project" "$CACHE/caller.kt"
jq -e '.Items | .DotKtHotReloadAdapter as [$hook] |
  (.DotKtHotReloadAdapter | length) == 1 and ($hook.UnsupportedReason // "") == "" and
  .DotKtCompilerPlugin[0].FullPath == $hook.CompilerPlugin and $hook.DebuggerNotifications == "true" and
  any(.KotlinCompile[]; .FullPath == $hook.OrderedEditSource) and
  any(.DotKtHotReloadPluginOption[]; .Value == "-OptimizeNonSkippingGroups")' "$CACHE/adapter.json" >/dev/null
test -f "$(jq -er '.Items.DotKtHotReloadAdapter[0].FullPath' "$CACHE/adapter.json")"
# A stability rule file is an input, not just a string in the compiler response.
# Exercise repeated options, including case-only siblings with a literal semicolon.
relative_config="$REPO/artifacts/verification/relative stability;rules.conf"
case_sibling_config="$REPO/artifacts/verification/relative Stability;rules.conf"
absolute_config="$CACHE/absolute stability.conf"
touch "$relative_config" "$case_sibling_config" "$absolute_config"
dotnet msbuild "$project" -nologo -v:q -p:Configuration=Release -p:TargetFramework=net10.0 \
  "-p:TestAbsoluteStabilityConfig=$absolute_config" -t:DotKtComputeCompileOptions \
  -getItem:CustomAdditionalCompileInputs > "$CACHE/inputs.json"
if ! jq -e --arg relative "$relative_config" --arg sibling "$case_sibling_config" --arg absolute "$absolute_config" '
  [.Items.CustomAdditionalCompileInputs[].FullPath] |
    index($relative) != null and index($sibling) != null and index($absolute) != null and
    all(.[]; test("/(relative [sS]tability|rules\\.conf|reports output|metrics output|not a Compose input)$") | not)
' "$CACHE/inputs.json" >/dev/null; then
  echo 'Compose Compiler did not register exactly the stability paths from its compiler options.' >&2
  jq '.Items.CustomAdditionalCompileInputs' "$CACHE/inputs.json" >&2
  exit 1
fi
for framework in net8.0 net10.0; do
  actual="$REPO/artifacts/verification/package-smoke-$framework.actual.txt"
  dotnet run --project "$project" --configuration Release --framework $framework --no-build --no-restore -p:UseAppHost=false >"$actual" 2>&1 || { tail -n 20 "$actual"; exit 1; }
  diff -u "$REPO/tests/compose-smoke/expected.txt" "$actual"
  echo "PASS package-smoke $framework"
done
