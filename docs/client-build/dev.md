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

- The first part is read with `version-command`, for example `yq .info.version ../../api/openapi.yaml`. It is the version the last release wrote. A pull request never writes a version.
- The second part is the commit that was built, seven characters. A short SHA that is all digits gets longer until it has a letter, because `1.5.0-0123456` is no semantic version.
- Every commit gives a new version. Two builds of the same commit give the same one, and the second publish is skipped.
- It is a prerelease of `1.5.0`, so it sorts below `1.5.0`. Ask for it by its exact version, not by a range.

Without a `version-command` the version is the commit SHA, and for npm `0.0.0-sha-<sha>`.

## What happens

```
main:           A ── B                    the sources hold 1.5.0
                      \
pull request:          C ── D ── R        R = "Regenerate client go", pushed by the build
                                 │
                                 └ built and published as 1.5.0-<sha of R>
```

| # | Step | What it does |
| - | ---- | ------------ |
| 1 | Gate | Skips the job without the dev label. |
| 2 | Checkout | The head branch of the pull request, not its merge commit. |
| 3 | Tools | The mise configuration of the repository, then `prepare-command`. Read access to Artifact Registry. |
| 4 | Check | `check-command`: exit 0 means the client is up to date. Without one the client is regenerated every time. |
| 5 | Regenerate | `gen-command`, with `RELEASE=false` and no `VERSION`. It writes no version. |
| 6 | Commit | What changed in `generated-paths` is committed as `Regenerate client <name>` and pushed to the pull request branch. Nothing changed: no commit. |
| 7 | Version | `version-command`, plus the SHA of the commit after step 6. |
| 8 | Build | `build-command`, with `VERSION`, `SHA` and `RELEASE=false`. |
| 9 | Publish | npm and Gradle: published under the version, npm on the dist-tag `dev`. Go: nothing is uploaded. |

No tag is created and nothing reaches `main`.

## Using the build

| Client | How |
| ------ | --- |
| npm | `npm install <package>@1.5.0-3f2a9c1`, or `<package>@dev` for the newest dev build |
| Gradle | the exact version `1.5.0-3f2a9c1` |
| Go | `go get <module>@<sha>`; Go makes its own version from the commit |

## What can go wrong

| Case | Result |
| ---- | ------ |
| `check-command` fails and there is no `gen-command` | the build fails: the client is out of date |
| the branch gained other commits while the build ran | the build fails; the run of the newer commit builds that state |
| two clients of a matrix regenerate at the same time | the second commit goes on top of the first; their `generated-paths` must not overlap in what they change |
| the branch takes no push | the build fails when the sources differ: regenerate locally and push |
| `version-command` prints no semantic version | the build fails at the version step, nothing is published |

A regeneration commit pushed with `GITHUB_TOKEN` starts no workflow, so the pull request shows no checks for it. With the credentials of a GitHub App (`client-id`, `private-key`) it does.
