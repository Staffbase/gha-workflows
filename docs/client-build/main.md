# Client build: main

How `template_client_build.yml` builds a client for a push to the main branch.
The other two flows: [pull request (dev)](dev.md) and [release](release.md).

## When it runs

Always, for every push to the branch. No label is needed: the label gate only applies to pull requests.

The calling workflow listens to `push` on its main branch. A path filter there can limit it to pushes that touch the specs or the clients.

## The version

```
<version the sources hold>-<short SHA of the commit>        1.5.0-8c41d07
```

The same rule as for a [pull request](dev.md#the-version): the version of the last release, read with `version-command`, plus the commit. A build of `main` never writes a version either. Only a [release](release.md) does.

So between two releases every commit of `main` has the version of the release behind it:

```
main:   X ── Y ── C ── D ── X' ── Y' ── E
             │    │    │          │     │
             │    │    │          │     └ 1.6.0-<sha of E>
             │    │    │          └ release 1.6.0 wrote 1.6.0
             │    │    └ 1.5.0-<sha of D>
             │    └ 1.5.0-<sha of C>
             └ release 1.5.0 wrote 1.5.0
```

`Y` and `Y'` are the commits of the releases, see [release](release.md). They reach `main` as a push, so they are built like any other commit: `1.5.0-<sha of Y>`.

## What happens

| # | Step | What it does |
| - | ---- | ------------ |
| 1 | Checkout | The branch. |
| 2 | Tools | The mise configuration of the repository, then `prepare-command`. Read access to Artifact Registry. |
| 3 | Check | `check-command`: exit 0 means the client is up to date. |
| 4 | Regenerate | `gen-command`, with `RELEASE=false` and no `VERSION`. It writes no version. |
| 5 | Commit | Normally nothing: the pull request build already committed the regenerated sources. What still differs is committed as `Regenerate client <name>` and pushed to the branch. |
| 6 | Version | `version-command`, plus the SHA of the commit. |
| 7 | Build | `build-command`, with `VERSION`, `SHA` and `RELEASE=false`. |
| 8 | Publish | npm and Gradle: published under the version, npm on the dist-tag `dev`. Go: nothing is uploaded. |

No tag is created.

npm builds of `main` and of pull requests share the dist-tag `dev` by default. A caller that wants to tell them apart passes its own:

```yml
      dist-tag: ${{ github.event_name == 'push' && 'main' || '' }}
```

## Using the build

| Client | How |
| ------ | --- |
| npm | `npm install <package>@1.5.0-8c41d07` |
| Gradle | the exact version `1.5.0-8c41d07` |
| Go | `go get <module>@<sha>`, or `go get <module>@main` |

For Go the version comes from git, not from the build: Go takes the newest client tag that is an ancestor of the commit and counts from there. That works because a release puts its commit, and with it the tag of the client, on `main`.

## What can go wrong

| Case | Result |
| ---- | ------ |
| the sources differ and the branch is protected | the build fails: the push is refused. Regenerate in a pull request. |
| the sources differ and the branch gained a commit while the build ran | the build fails; the run of the newer commit builds that state |
| `version-command` prints no semantic version | the build fails at the version step, nothing is published |
| the last release did not reach the branch | the builds keep the version of the release before, until its commit is merged, see [release](release.md#what-can-go-wrong) |
