# Client build: release

How `template_client_build.yml` releases a client.
The other two flows: [pull request (dev)](dev.md) and [main](main.md).

## When it runs

When the calling workflow passes a `version`, for example `1.5.0`. That is what makes a build a release. The workflow that releases the service decides the number and passes it without the leading `v`.

One version for everything: the release of the service, the version in the spec and every client have the same number.

## The version

The `version` input, as it is: `1.5.0`.

A release is the only build that writes a version. It writes it into the sources, so that every build after it reads it from there:

| Where | Written by | Read by |
| ----- | ---------- | ------- |
| the spec, `info.version` | `gen-command` | `version-command`, the generators |
| a version file of the client, like `version.go` or `version.ts` | `gen-command`, usually the generator | code that uses the client |
| the module path of a Go client, `/v2` from major version 2 on | `gen-command` | Go |

## What happens

The tag of the release exists before the client is built. So what the release writes cannot be part of the release commit `X`: it becomes a commit `Y` on top of it.

```
before:   main:  A ── B ── X                    the sources hold 1.4.0
                           └ tag of the release, v1.5.0

after:    main:  A ── B ── X ── Y               the sources hold 1.5.0
                           │    └ tag of the client, sdk/go/v1.5.0
                           └ tag of the release, v1.5.0
```

| # | Step | What it does |
| - | ---- | ------------ |
| 1 | Checkout | The commit of the release, `X`. |
| 2 | Tools | The mise configuration of the repository, then `prepare-command`. Read access to Artifact Registry. |
| 3 | Compare | `version-command` prints `1.4.0`, the release is `1.5.0`: the client is regenerated, whatever `check-command` would say. |
| 4 | Regenerate | `gen-command`, with `RELEASE=true` and `VERSION=1.5.0`. It writes the version. |
| 5 | Verify | `version-command` has to print `1.5.0` now, and a file in `generated-paths` has to have changed. Otherwise the release stops here, before anything is built. |
| 6 | Commit | `Y`: `Release client <name> 1.5.0`, on top of `X`. Not pushed yet. |
| 7 | Tag check | The tag of the client, `<working-directory>/v1.5.0`, must be free or already name `Y`. |
| 8 | Build | `build-command`, with `VERSION=1.5.0`, `SHA` and `RELEASE=true`. |
| 9 | Publish | npm and Gradle: published as `1.5.0`. npm puts a stable version on `latest`. Go: nothing is uploaded. |
| 10 | Tag | The tag of the client is pushed and names `Y`. For Go this is the publish. |
| 11 | Land | `Y` is brought onto the branch the release was cut from (`release-branch`, default: the default branch). |

Steps 1 to 8 leave nothing behind when they fail. The order of 9 to 11 is on purpose: the tag says the version is out, so it comes after the publish, and the branch comes last, so a branch that refuses the push cannot stop a release.

### A gen command that writes the version

```yml
      version-command: yq '.info.version' ../../api/openapi.yaml
      gen-command: |
        if [ "$RELEASE" = true ]; then
          yq -i ".info.version = \"$VERSION\"" ../../api/openapi.yaml
        fi
        go generate ./...
      # the spec and the client: everything the release writes has to be listed
      generated-paths: api/openapi.yaml sdk/go
```

The generator reads the spec, so the version file of the client follows from it.

Before the first release:

- The sources already hold a version that `version-command` can print, for example `info.version: 0.0.0` in the spec.
- Every path in `generated-paths` matches a file. A version file the release is going to write is committed once by hand.

### Why the client has a tag of its own

- The tag of the release names `X`. The client was built from `Y`.
- Go finds a module in a subdirectory only through a tag `<directory>/v<version>`.
- It is pushed after the publish, so a release that failed halfway has no tag, and a rerun finds the tag at its commit and has nothing left to do.

### How the commit reaches the branch

| The branch since the release | What happens |
| ---------------------------- | ------------ |
| unchanged | the branch moves forward to `Y` |
| gained commits | `Y` is merged with a merge commit |
| already has `Y` | nothing, a rerun |
| the release was cut from another branch | nothing lands |

`Y` is never squashed or rebased. That would make a new commit, and the tag of the client would name one the branch does not have. Go would then count the versions of the branch from an older tag.

The push uses the token of the checkout. A protected branch takes it only from an identity that may bypass the protection, so a release passes the credentials of such a GitHub App (`client-id`, `private-key`). The push is a push to the branch like any other: it starts the [main build](main.md).

### Several clients

A matrix releases every client from the same commit `X`, each in its own job. Each job makes its own commit, and each client tag names its own:

```
X ──── Y-go ───────── M1 ──── M2        main
 ├──── Y-typescript ──┘       │
 └──── Y-java ────────────────┘
```

The first job moves the branch forward, the others merge. All of them write the same version into the spec, which merges cleanly because the change is the same.

## After the release

```
main:  A ── B ── X ── Y ── C
                      │    └ 1.5.0-<sha of C>
                      └ release 1.5.0
```

Every build of `main` and of a pull request now reads `1.5.0`.

## A major version of a Go client

From major version 2 on, Go wants the module path to end in `/v2`, in `go.mod` and in every import of the module's own packages. Nobody knows before the release whether it is a major, so the release writes it:

```yml
      gen-command: |
        if [ "$RELEASE" = true ]; then
          yq -i ".info.version = \"$VERSION\"" ../../api/openapi.yaml
          major="${VERSION%%.*}"
          if [ "$major" -ge 2 ]; then
            old="$(go list -m)"
            new="$(printf %s "$old" | sed -E 's#/v[0-9]+$##')/v${major}"
            go mod edit -module "$new"
            OLD="$old" NEW="$new" find . -name '*.go' -exec perl -pi -e 's#"\Q$ENV{OLD}\E(/|")#"$ENV{NEW}$1#g' {} +
          fi
        fi
        go generate ./...
```

| Release | What the release writes | Consumer |
| ------- | ----------------------- | -------- |
| `1.4.1`, `1.5.0` | the version | `go get <module>@v1.5.0` |
| `2.0.0` | the version and `/v2` | `go get <module>/v2@v2.0.0`, imports change to `/v2` |
| `2.0.1`, `2.1.0` | the version; `/v2` is already on the branch | `go get <module>/v2@v2.1.0` |
| `1.5.1` after `2.0.0`, from a branch of the old line | the version | `go get <module>@v1.5.1` |

Because `Y` lands on the branch, `main` has `/v2` right after the release of `2.0.0`, and `go get <module>/v2@<sha>` works for every commit after it.

A fix release of an older line is cut from its own branch. It is published and tagged like any release, and lands nothing on `main`: `main` is ahead of it. To keep the sources of that branch current, pass it as `release-branch`.

## What can go wrong

| Case | Result | What to do |
| ---- | ------ | ---------- |
| `gen-command` does not write the version | fails at step 5, nothing is built or published | write `VERSION` where `version-command` reads it |
| the version file is not in `generated-paths` | fails at step 5 | add it |
| the tag of the client names another commit | fails at step 7: the version was used for other code | release a new version |
| the build or the publish fails | no tag, nothing on the branch | fix and rerun |
| the run is repeated | the same commit `Y` again, the publish is skipped, the tag and the branch already have it | nothing |
| the branch refuses the push | the job fails at step 11; the client is published and tagged | give the checkout a token that may bypass the protection and rerun, or merge the tag of the client by hand, with a merge commit |
| `Y` conflicts with what the branch gained | the job fails at step 11, the branch is left alone | merge the tag of the client by hand and resolve the conflict |

The commit `Y` takes its dates from `X`, so a rerun arrives at the same commit and finds its tag. A generator whose output differs from run to run breaks that: the rerun stops at step 7.

Until `Y` is on the branch, the builds of the branch keep the version of the release before.
