# Client build: pull request (dev)

How `template_client_build.yml` builds a client for a pull request.
The other two flows: [main](main.md) and [release](release.md).

## When it runs

Only for a pull request that carries the dev label (`dev-label`, default `clients`).

| Event | Label on the pull request | Build |
| ----- | ------------------------- | ----- |
| the label is added | yes | runs |
| a new commit is pushed | yes | runs |
| a new commit is pushed | no | skipped |
| another label is added | yes or no | skipped |

The calling workflow listens to `pull_request` with the types `labeled` and `synchronize`.

## The version

```
<version the sources hold>-<short SHA of the commit>        1.5.0-3f2a9c1
```

- The first part is read with `version-command`, for example `yq .info.version ../../api/openapi.yaml; cat VERSION`: a line for every place the version is kept in, and the places have to agree. It is the version the last release wrote. A pull request never writes a version.
- The second part is the commit that was built, seven characters. A short SHA that is all digits gets longer until it has a letter, because `1.5.0-0123456` is no semantic version.
- Every commit gives a new version. Two builds of the same commit give the same one, and the second publish is skipped.
- It is a prerelease of `1.5.0`, so it sorts below `1.5.0`. Ask for it by its exact version, not by a range.

Without a `version-command` the version is the commit SHA, and for npm `0.0.0-sha-<sha>`.

## What happens

```
main:           A ── B                    the sources hold 1.5.0
                      \
pull request:          C ── D             built and published as 1.5.0-<sha of D>
```

| # | Step | What it does |
| - | ---- | ------------ |
| 1 | Gate | Skips the job without the dev label. |
| 2 | Checkout | The head branch of the pull request, not its merge commit. |
| 3 | Tools | The mise configuration of the repository. Read access to Artifact Registry. |
| 4 | Version | `version-command`, plus the SHA of the commit. |
| 5 | Build | `build-command`, with `VERSION`, `SHA` and `RELEASE=false`. It checks, generates, builds and tests the client, and writes no version. |
| 6 | Clean check | The checkout has to be as the commit has it, files that git ignores aside. A file that changed or appeared fails the build. |
| 7 | Publish | npm and Gradle: published under the version, npm on the dist-tag `dev`. Go: nothing is uploaded. |

The build commits nothing and pushes nothing. No tag is created and nothing reaches `main`.

## Generated sources that are committed

A Go client keeps its generated sources in the repository. When a pull request changes the spec and not the generated sources, step 5 generates them, step 6 sees files that differ from the commit, and the build fails with the list of those files.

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
| generated sources that are committed are out of date | the build fails at step 6 and lists the files: run the command, commit, push |
| the build writes a file that git does not ignore | the build fails at step 6: add the file to `.gitignore` |
| the command writes a version, although `RELEASE` is `false` | the build fails at step 6: write it only where `RELEASE` is `true` |
| the spec and the version file hold different versions | the build fails at step 4, nothing is built |
| `version-command` prints no semantic version | the build fails at step 4, nothing is published |
| the command commits or checks out something | the build fails at step 5 |
