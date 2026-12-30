# Publishing to NuGet.org

In GitHub, create the `release` environment, restrict it to `v*` and
`compiler-v*` tags, and set the Actions variable `NUGET_USER` to the NuGet.org
profile name of the publishing account (not its email). Protect release tags
and use environment approvals as appropriate.

On NuGet.org, create a [Trusted Publishing policy][policy] for repository
`tmyt/dotktx.compose`, workflow file `release.yml`, and environment `release`.
Limit the policy to these IDs: `DotKtX.AndroidX.Compose.Compiler`,
`DotKtX.AndroidX.Annotation`, `DotKtX.AndroidX.Collection`,
`DotKtX.AndroidX.Compose.Runtime.Annotation`, and `DotKtX.AndroidX.Compose.Runtime`.
Allow new package creation only if needed for these IDs' first public release;
otherwise allow only new versions. No stored API key is needed.

Use an unpublished package version and push the matching tag:

- `compiler-v<version>` publishes only the compiler plugin package. If its
  packaging changes without an upstream JAR update, update the package
  `Version` in `src/Compiler/Compiler.proj` separately (for example with a
  fourth numeric component), keeping the upstream JAR version unchanged.
- `v<version>` publishes the other four packages at their shared version,
  omitting any `+` build metadata from the tag. The smoke project runs against
  the compiler package attached to the matching GitHub Release. Publish the
  compiler tag first.

Both tag types rebuild and test all five packages, but neither publishes the
other tag's package set. For manual dispatch, select a release tag, not a
branch. Pull requests verify and pack without publishing. The release workflow attaches the original packages to GitHub after NuGet.org accepts them.

## Release order and retries

Release DotKt, AtomicFU and Coroutines before the compiler and runtime. Release Compose UI after the runtime. The release workflow uses pinned GitHub assets for PRs and tags without waiting for NuGet indexing.

After a partial upload, use **Re-run failed jobs** on the original run. Do not dispatch again or
rebuild: the publish job must reuse the original `unsigned-nupkgs` artifact.

[policy]: https://learn.microsoft.com/en-us/nuget/nuget-org/trusted-publishing#github-actions-setup
