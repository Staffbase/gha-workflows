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
| the spec, `info.version` | `build-command` | `version-command`, the generators |
| a file of the client, like `VERSION`, `package.json` or `gradle.properties` | `build-command` | `version-command`, the package manager, code that uses the client |
| the module path of a Go client, `/v2` from major version 2 on | `build-command` | Go |

The version has to be in the spec and in the file of the client, both. `version-command` prints it once for each, and a release cannot do without that command: nothing else shows that the version is in the sources.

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
| 2 | Tools | The mise configuration of the repository. Read access to Artifact Registry. |
| 3 | First run | `build-command` as any other build of `X`: `RELEASE=false`, `VERSION=1.4.0-<sha of X>`. It has to leave the checkout as `X` has it. Sources that are out of date stop the release here, before it wrote anything. |
| 4 | Second run | `build-command` as the release: `RELEASE=true`, `VERSION=1.5.0`. It writes the version into the spec and into the file of the client, and generates again. |
| 5 | Commit | `Y`: `Release client <name> 1.5.0`, on top of `X`, with everything the second run changed. Not pushed yet. |
| 6 | Verify | `Y` has to hold `1.5.0` in every place `version-command` prints. Otherwise `Y` is undone and the release stops. |
| 7 | Tag check | The tag of the client, `<working-directory>/v1.5.0`, must be free or already name `Y`. |
| 8 | Publish | npm and Gradle: published as `1.5.0`. npm puts a stable version on `latest`. Go: nothing is uploaded. |
| 9 | Tag | The tag of the client is pushed and names `Y`. For Go this is the publish. |
| 10 | Land | `Y` is brought onto the branch the release was cut from (`release-branch`, default: the default branch). |

Steps 1 to 7 leave nothing behind when they fail. The order of 8 to 10 is on purpose: the tag says the version is out, so it comes after the publish, and the branch comes last, so a branch that refuses the push cannot stop a release.

### Why the command runs twice

`Y` is made by the build and seen by no review. It may hold the version of the release and what follows from it, and nothing else. The first run shows that: a build of `X` that leaves the checkout alone has sources that are up to date, so what the second run changes is what the version changes. Sources that were out of date when the release was cut would otherwise go into `Y` and into the published client.

So a command writes only where `RELEASE` is `true`, and a release takes two builds.

### How the version and the command look

The version of the last release, here `1.4.0`, stands in the spec and in one file of the client. The paths are examples: the workflow reads none of them, the two commands of the caller do.

The spec, `api/openapi.yaml` (an AsyncAPI spec keeps it in the same key):

```yml
info:
  title: Example API
  version: 1.4.0
```

The file of a Go client, `sdk/go/VERSION`:

```text
1.4.0
```

The file of an npm client, `sdk/typescript/package.json`:

```json
{
  "name": "@<your-scope>/<your-package>",
  "version": "1.4.0"
}
```

The file of a Gradle client, `sdk/kotlin/gradle.properties`:

```properties
version=1.4.0
```

| Client | `version-command`, run in the directory of the client |
| ------ | ----------------------------------------------------- |
| Go | `yq '.info.version' ../../api/openapi.yaml; cat VERSION` |
| npm | `yq '.info.version' ../../api/openapi.yaml; jq -r '.version' package.json` |
| Gradle | `yq '.info.version' ../../api/openapi.yaml; sed -n 's/^version=//p' gradle.properties` |

The command is one task of the repository, here a mise task. The same task runs on a laptop, where `RELEASE` is not set:

```toml
[tasks."client:go"]
description = "Generates, builds and tests the Go client. A release also writes its version"
dir = "{{config_root}}/sdk/go"
run = '''
#!/usr/bin/env bash
set -euo pipefail

if [ "${RELEASE:-false}" = true ]; then
  yq -i ".info.version = \"${VERSION}\"" ../../api/openapi.yaml
  printf '%s\n' "${VERSION}" > VERSION
fi
go generate ./...
go build ./... && go vet ./... && go test ./...
'''
```

```yml
      build-command: mise run client:go
      version-command: yq '.info.version' ../../api/openapi.yaml; cat VERSION
```

An npm client writes its file with `npm pkg set "version=${VERSION}"`, a Gradle client with `sed -i.bak "s/^version=.*/version=${VERSION}/" gradle.properties && rm gradle.properties.bak`.

The commit `Y` of release `1.5.0` then changes exactly these lines, and what is generated from them:

```diff
 # api/openapi.yaml
-  version: 1.4.0
+  version: 1.5.0
 # sdk/go/VERSION
-1.4.0
+1.5.0
```

Before the first release:

- The sources already hold a version in every place `version-command` prints, for example `0.0.0`.
- The file of the client is committed, and so are generated sources that are meant to be: the first run of a release leaves nothing new behind.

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

From major version 2 on, Go wants the module path to end in `/v2`, in `go.mod` and in every import of the module's own packages. Nobody knows before the release whether it is a major, so the release writes it, in the task of the client:

```bash
if [ "${RELEASE:-false}" = true ]; then
  yq -i ".info.version = \"${VERSION}\"" ../../api/openapi.yaml
  printf '%s\n' "${VERSION}" > VERSION
  major="${VERSION%%.*}"
  if [ "${major}" -ge 2 ]; then
    old="$(go list -m)"
    new="$(printf %s "$old" | sed -E 's#/v[0-9]+$##')/v${major}"
    go mod edit -module "$new"
    OLD="$old" NEW="$new" find . -name '*.go' -exec perl -pi -e 's#"\Q$ENV{OLD}\E(/|")#"$ENV{NEW}$1#g' {} +
  fi
fi
go generate ./...
go build ./... && go vet ./... && go test ./...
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
| there is no `version-command` | fails at the inputs, nothing runs | pass it |
| the sources are out of date at `X` | fails at step 3, nothing is written | regenerate in a pull request and release that commit |
| the spec and the file of the client hold different versions at `X` | fails before step 3 | bring them in line in a pull request |
| the command writes no version, or only into one of the places | fails at step 6, `Y` is undone, nothing is published | write `VERSION` in every place `version-command` reads |
| the version is written to a file that git ignores | fails at step 6: `Y` does not hold it | commit the file |
| the tag of the client names another commit | fails at step 7: the version was used for other code | release a new version |
| the publish fails | no tag, nothing on the branch | fix and rerun |
| the run is repeated | the same commit `Y` again, the publish is skipped, the tag and the branch already have it | nothing |
| the branch refuses the push | the job fails at step 10; the client is published and tagged | give the checkout a token that may bypass the protection and rerun, or merge the tag of the client by hand, with a merge commit |
| `Y` conflicts with what the branch gained | the job fails at step 10, the branch is left alone | merge the tag of the client by hand and resolve the conflict |

The commit `Y` takes its dates from `X`, so a rerun arrives at the same commit and finds its tag. A generator whose output differs from run to run cannot be released: its first run already leaves the sources changed, and the release stops at step 3.

Until `Y` is on the branch, the builds of the branch keep the version of the release before.
