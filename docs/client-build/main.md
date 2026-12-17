# Client build: main

How `template_client_build.yml` builds the clients for a push to the main branch.
The other two flows: [pull request (dev)](dev.md) and [release](release.md). The commands it calls: [tasks](tasks.md).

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

| # | Job | Step | What it does |
| - | --- | ---- | ------------ |
| 1 | Build Client | Checkout | The commit that was pushed, by its SHA. |
| 2 | | Tools | The mise configuration of the repository. Read access to Artifact Registry. |
| 3 | | Version | `version-command`, plus the SHA of the commit. |
| 4 | | Build | `build-command`, with `VERSION`, `SHA` and `RELEASE=false`. It writes no version. |
| 5 | | Clean check | The checkout has to be as the commit has it, files that git ignores aside. |
| 6 | | Save | What the build left and git ignores is saved for the publish job. |
| 7 | Clients Ready | | Are all clients built? If one is missing, nothing is published for any of them. |
| 8 | Publish Client | Restore | A fresh checkout of the same commit, with what the build saved. |
| 9 | | Publish | npm and Gradle: published under the version, npm on the dist-tag `dev`. Go: nothing is uploaded. |

Steps 1 to 6 and 8 to 9 run once per client, each client in a job of its own.

The build commits nothing and pushes nothing, so a protected branch is no obstacle. No tag is created.

npm builds of `main` and of pull requests share the dist-tag `dev` by default. A client can name its own with `dist-tag` in its entry of `clients`.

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
| generated sources that are committed are out of date, for example after a pull request of a client without a `check-command` | the build fails at step 5 and lists the files. Regenerate in a pull request. A release from that commit would commit the regenerated sources with the version, unreviewed: release commits whose builds are green |
| one client fails to build | step 7 finds it missing: no client of this run is published |
| the spec and the version file hold different versions | the build fails at step 3, nothing is built |
| `version-command` prints no semantic version | the build fails at step 3, nothing is published |
| a client with an `ecosystem` has no `version-command` | the build fails before step 1, nothing is published: pass it |
| the last release did not reach the branch | the builds keep the version of the release before, until its commit is merged, see [release](release.md#what-can-go-wrong) |
