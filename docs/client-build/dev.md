# Client build: pull request (dev)

How `template_client_build.yml` checks and builds the clients for a pull request.
The other two flows: [main](main.md) and [release](release.md). The commands it calls: [tasks](tasks.md).

## When it runs

A pull request without the dev label (`dev-label`, default `clients`) is checked. With the label, the clients are built and published.

| Event | Label on the pull request | Check | Build and publish |
| ----- | ------------------------- | ----- | ----------------- |
| opened, or a new commit is pushed | no | runs | skipped |
| the label is added | yes | skipped | runs |
| a new commit is pushed | yes | skipped | runs |
| another label is added | no | runs | skipped |
| another label is added | yes | skipped | skipped |

The calling workflow listens to `pull_request` with the types `opened`, `reopened`, `labeled` and `synchronize`.

## The check

Every client that has a `check-command` runs it, in a job of its own. The command answers one question: are the committed sources of the client still what the spec gives?

- It is a command of the repository, like the build: a mise task, a script, a make target.
- It runs with the tools of the repository and read access to Artifact Registry, with `RELEASE=false`.
- It has to leave the checkout as the commit has it, files that git ignores aside. So it fails in one of two ways: by its own exit code, or by the files it left changed. A check that only regenerates the client is enough: generated sources that are out of date show up as changed files, and the job lists them.
- Nothing is published, tagged or pushed.

```toml
[tasks."client:go:check"]
description = "Fails when the committed Go client is not what the spec gives"
dir = "{{config_root}}/sdk/go"
run = "go generate ./..."
```

A client without a `check-command` is not checked. Its sources are then only looked at by a build: with the label, on the main branch, or at a release.

## The version

```
<version the sources hold>-<short SHA of the commit>        1.5.0-3f2a9c1
```

- The first part is read with `version-command`, for example `mise run client:go:version`, a [task of the repository](tasks.md#the-version-task) that prints a line for every place the version is kept in. The places have to agree. It is the version the last release wrote. A pull request never writes a version.
- The second part is the commit that was built, seven characters. A short SHA that is all digits gets longer until it has a letter, because `1.5.0-0123456` is no semantic version.
- Every commit gives a new version. Two builds of the same commit give the same one, and the second publish is skipped.
- It is a prerelease of `1.5.0`, so it sorts below `1.5.0`. Ask for it by its exact version, not by a range.

A client that is published, one with an `ecosystem`, has to have a `version-command`. Without it the build fails before it starts: there is no version to publish under, and none is made up.

## What happens

```
main:           A ── B                    the sources hold 1.5.0
                      \
pull request:          C ── D             built and published as 1.5.0-<sha of D>
```

With the dev label, for every client:

| # | Job | Step | What it does |
| - | --- | ---- | ------------ |
| 1 | Build Client | Checkout | The commit of the pull request by its SHA, not its merge commit. |
| 2 | | Tools | The mise configuration of the repository. Read access to Artifact Registry. |
| 3 | | Version | `version-command`, plus the SHA of the commit. |
| 4 | | Build | `build-command`, with `VERSION`, `SHA` and `RELEASE=false`. It checks, generates, builds and tests the client, and writes no version. |
| 5 | | Clean check | The checkout has to be as the commit has it, files that git ignores aside. A file that changed or appeared fails the build. |
| 6 | | Save | What the build left and git ignores is saved for the publish job. |
| 7 | Clients Ready | | Are all clients built? If one is missing, nothing is published for any of them. |
| 8 | Publish Client | Restore | A fresh checkout of the same commit, with what the build saved. Nothing is built again. |
| 9 | | Publish | npm and Gradle: published under the version, npm on the dist-tag `dev`. Go: nothing is uploaded. |

The build commits nothing and pushes nothing. No tag is created and nothing reaches `main`.

## Generated sources that are committed

A Go client keeps its generated sources in the repository. When a pull request changes the spec and not the generated sources, the check (or with the label, step 4) generates them, sees files that differ from the commit, and fails with the list of those files.

Run the same command on a laptop, commit what it changed and push. The next build passes, and the regenerated sources are part of the review.

Generated sources that are not committed, because the published package carries them, are in `.gitignore`, like every other file a build writes.

## Using the build

| Client | How |
| ------ | --- |
| npm | `npm install <package>@1.5.0-3f2a9c1`, or `<package>@dev` for the newest dev build |
| Gradle | the exact version `1.5.0-3f2a9c1` |
| Go | `go get <module>@<sha>`; Go makes its own version from the commit |

## What can go wrong

| Case | Result |
| ---- | ------ |
| generated sources that are committed are out of date | the check fails, or with the label the build at step 5, and lists the files: run the command, commit, push |
| the build writes a file that git does not ignore | the build fails at step 5: add the file to `.gitignore` |
| the command writes a version, although `RELEASE` is `false` | the build fails at step 5: write it only where `RELEASE` is `true` |
| the spec and the version file hold different versions | the build fails at step 3, nothing is built |
| `version-command` prints no semantic version | the build fails at step 3, nothing is published |
| a client with an `ecosystem` has no `version-command` | the build fails before step 1, nothing is published: pass it |
| the command commits or checks out something | the build fails at step 4 |
| one client fails to build | step 7 finds it missing: no client of this run is published |
| the build writes a secret into a file that git ignores | the file would be saved in step 6, in an artifact every reader of the repository can download. `.npmrc`, `.netrc`, `.env`, `.env.*` and `gha-creds-*.json` are never saved; name any other such file in `exclude` |
