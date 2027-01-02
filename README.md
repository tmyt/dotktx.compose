# DotKtX Compose (experimental)

A CLR port of the Compose runtime for DotKt, aiming to make DotKtX.UI a true Compose-based UI library.
Sources come from `JetBrains/compose-multiplatform-core` tag **v1.11.1** (`73ac8497`), built with
`DotKt.Sdk.Mpp` **0.9.45**. The stock Kotlin Compose compiler plugin
(`kotlin-compose-compiler-plugin-embeddable` **2.5.0**, matching DotKt.Toolchain's embedded compiler)
runs inside kotc through `DotKtCompilerPlugin`.

Assembly and package names are `DotKtX.` followed by the Kotlin root package in PascalCase,
as Xamarin does for the same libraries (`Xamarin.AndroidX.Collection`). Like `kotlinx` and
`androidx`, the X marks libraries released outside the platform on their own cadence: `DotKt.*`
is reserved for the SDK, while these follow upstream and Kotlin language-version updates. The names
are set in `Directory.Build.props` (`DotKtX*Name`).

| Directory | Upstream module | Assembly / package |
|---|---|---|
| `src/Annotation` | `annotation/annotation` | `DotKtX.AndroidX.Annotation` |
| `src/Collection` | `collection/collection` | `DotKtX.AndroidX.Collection` |
| `src/RuntimeAnnotation` | `compose/runtime/runtime-annotation` | `DotKtX.AndroidX.Compose.Runtime.Annotation` |
| `src/Runtime` | `compose/runtime/runtime` | `DotKtX.AndroidX.Compose.Runtime` |
| `src/Compiler` | Kotlin Compose compiler plugin | `DotKtX.AndroidX.Compose.Compiler` |

`DotKtX.AndroidX.Compose.Compiler` ships the unmodified plugin JAR with `buildTransitive` targets that
register it with kotc. It is versioned with the plugin, which must match the Kotlin compiler embedded
in DotKt.Toolchain; the targets fail the build when `$(DotKtKotlinVersion)` differs. A change to the
package alone, such as its targets, takes a fourth version component (`2.5.0.1`). The runtime
package depends on it, so referencing `DotKtX.AndroidX.Compose.Runtime` is enough to compile
`@Composable` code.

The libraries target `net8.0` and run on .NET 8 or newer. Packages built from this source use a
direct `DotKt.Stdlib` version floor where referenced; published versions and transitive dependencies may still
impose exact pins. DotKt 0.9.x does not guarantee a stable ABI. `DotKtX.Coroutines` and
`DotKtX.AtomicFU` remain pinned where referenced.

## Install

Add the runtime from NuGet.org to a DotKt SDK **0.9.45** project:

```xml
<ItemGroup>
  <PackageReference Include="DotKtX.AndroidX.Compose.Runtime" Version="[0.1.10]" />
</ItemGroup>
```

## Hot Reload

With a matching DotKt SDK that supports `DotKtHotReloadAdapter`, run
`dotnet watch` on a .NET 10 Debug app. The Runtime package registers its
development hook automatically. No separate adapter package, build step,
or startup-hook setting is needed. The hook is not an app dependency.

The UI host owns each live Recomposer and its dispatcher. Before composing,
it can read `DotKt.Watch.Compose.Attach` from `AppContext` as a
`Func<Recomposer, Action<Action>, IDisposable>`, register that Recomposer
with its UI-thread enqueue callback, and dispose the returned registration
at shutdown. A missing callback means the host should run normally. Look
for `watch: Compose recomposer registered.` during a development launch.
Registration uses the single Compose tooling observer slot. Do not attach
another composition observer on the same compositions during a session:
the last observer replaces the previous one.
Register only once per Recomposer. The dispatcher must enqueue work for a
later UI turn, never run it inline, and throw if it cannot queue the work.
The adapter requests recomposition; it does not create windows or run the UI loop.

Most layouts need no special API. For explicit stable child keys, set
`<DotKtComposeKeyedRegions>true</DotKtComposeKeyedRegions>` in the executable
project. It includes the `dotkt.compose.KeyedEditRegion` and `KeyedChild`
helpers in all configurations of that app, not in referenced libraries.

The package builds the hook against its own Runtime at pack time. Its
`buildTransitive` target selects the matching compiler plugin, configures
watch-only options and supplies the Kotlin group and optional keyed-region
contracts. The compiler owns edit safety, not the recomposition policy.

## Status

| Step | State |
|---|---|
| androidx.annotation, runtime-annotation | build |
| androidx.collection (≈33k lines) | builds |
| Compose runtime (≈55k lines) compiled with the Compose compiler plugin | builds |
| Running compositions (`tests/compose-smoke`) | passes |
| Consumer code against the separately built runtime DLL | works (DotKtX.Compose.UI.WinUI in `../dotktx.compose.ui` references it as a project) |

`tests/compose-smoke` compiles the runtime sources together with the test program into one assembly.
It drives a `Recomposer` with a `BroadcastFrameClock`, a custom `AbstractApplier` over a small node
tree, `remember`, `key`, `mutableStateOf`-triggered recomposition and a local `by` delegate.

## Source sets

`commonMain` is the common fragment. `nonAndroidMain`, `nonJvmMain` (runtime) and `nonJvmMain`,
`jbMain` (collection, annotation) contain only `actual` declarations and form the CLR fragment
together with `clrMain`. The runtime's Native actuals that were not portable are rewritten for the CLR:

| File | CLR implementation |
|---|---|
| `internal/System.clr.kt` | `identityHashCode` via `RuntimeHelpers.GetHashCode` |
| `internal/WeakReference.clr.kt` | `System.WeakReference` |
| `internal/Thread.clr.kt` | managed thread ID / name instead of a Native `@ThreadLocal` counter |

The remaining copied `*.native.kt` files (synchronization via AtomicFU, frame clock, snapshot IDs,
`ComposableLambda`) compile unchanged.

## Compiler plugin

`eng/ComposeCompilerPlugin.targets` downloads the Compose plugin (SHA-256 pinned) into
`artifacts/compiler-plugin/` and registers it with `DotKtCompilerPlugin` for the builds in this
repository and in `../dotktx.compose.ui`. `src/Compiler` packs the same JAR.

Third-party components (ported sources, the vendored kotlinx.collections.immutable, the Compose
compiler JAR) are listed in `THIRD-PARTY-NOTICES.md`, packed into every package with `LICENSE.txt`.
Update it whenever a component, its version, or its bundling changes.

## Source changes from upstream

`commonMain` sources match upstream unchanged.

## Build and verify

Requires .NET SDK 10 or 11, Java 21+ on `PATH`, and network access to Maven Central
for the first build. Running the tests also requires the .NET 8 runtime.

```bash
bash scripts/build.sh                 # the four libraries
bash scripts/verify.sh --build-only   # + single-assembly compose-smoke
bash scripts/verify.sh                # + run
bash scripts/pack.sh                  # rebuild and pack all five packages into artifacts/packages
bash scripts/verify-packages.sh       # compose-smoke against the packages, from a fresh package cache, on .NET 8 and .NET 10
```

A full runtime build takes 2–3 minutes. `upstream/` is a sparse reference clone and is not needed to
build.
