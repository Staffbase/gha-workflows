# Client build: release

How `template_client_build.yml` releases the clients.
The other two flows: [pull request (dev)](dev.md) and [main](main.md). The commands it calls: [tasks](tasks.md).

## When it runs

When the calling workflow passes a `version`, for example `1.5.0`. That is what makes a build a release. The workflow that releases the service decides the number and passes it without the leading `v`.

One version for everything: the release of the service, the version in the spec and every client have the same number. All clients of the repository are released in one run.

## The version

The `version` input, as it is: `1.5.0`.

A release is the only build that writes a version. It writes it into the sources, so that every build after it reads it from there:

| Where | Written by | Read by |
| ----- | ---------- | ------- |
| the spec, `info.version` | `build-command` | `version-command`, the generators |
| a file of the client, like `VERSION`, `package.json` or `gradle.properties` | `build-command` | `version-command`, the package manager, code that uses the client |
| the module path of a Go client, `/v2` from major version 2 on | `build-command` | Go |

The version has to be in the spec and in the file of the client, both. `version-command` prints it once for each, and a release cannot do without that command: nothing else shows that the version is in the sources. Every reader in that command has to print a version or fail: `cat VERSION` prints nothing for an empty file, and a release that wrote its version into the spec only would pass. So `grep . VERSION`, which fails when there is nothing to print.

## What happens

The tag of the release exists before the client is built. So what the release writes cannot be part of the release commit `X`: it becomes a commit `Y` on top of it.

```
before:   main:  A ── B ── X                    the sources hold 1.4.0
                           └ tag of the release, v1.5.0

after:    main:  A ── B ── X ── Y               the sources hold 1.5.0
                           │    └ tag of the client, sdk/go/v1.5.0
                           └ tag of the release, v1.5.0
```

| # | Job | Step | What it does |
| - | --- | ---- | ------------ |
| 1 | Build Client | Checkout | The commit of the release, `X`, by its SHA. |
| 2 | | Released already? | Is the tag of the client, `<working-directory>/v1.5.0`, on the remote? Not there: go on. On `X` or on a commit made from `X`: the client is out, steps 3 to 7 are skipped for it, and the checkout goes to the commit the tag names, as if the build had just made it. On another commit: the release stops, the version was used for other code. |
| 3 | | Tools | The mise configuration of the repository. Read access to Artifact Registry. |
| 4 | | Build | `build-command`, once, as the release: `RELEASE=true`, `VERSION=1.5.0`. It writes the version into the spec and into the file of the client, and generates, builds and tests. |
| 5 | | Commit | `Y`: `Release client <name> 1.5.0`, on top of `X`, with everything the command changed. Not pushed. |
| 6 | | Verify | `Y` has to hold `1.5.0` in every place `version-command` prints. Otherwise `Y` is undone and the release stops. |
| 7 | | Tag check | The name of the tag has to be one git can take next to the tags that exist. |
| 8 | | Save | `Y` and what the build left and git ignores are saved for the publish job. A client that is out already is saved the same way: its commit, and no files. A build that failed is saved as failed, so that a run that is repeated does not count what an earlier attempt built. |
| 9 | Clients Ready | | Are all clients built, or out already? If one is missing, the release stops here: nothing is published, tagged or pushed for any client. |
| 10 | Publish Client | Restore | A fresh checkout of `X` and the tools of its mise configuration, then `Y` and what the build saved, which is looked at before it reaches the checkout. Nothing is built again. |
| 11 | | Publish | First the tag of the client is asked again: on `Y` means the client is out, and nothing is published. Otherwise npm and Gradle: published as `1.5.0`. npm puts a stable version on `latest`. Go: nothing is uploaded. |
| 12 | | Tag | The tag of the client is pushed and names `Y`. For Go this is the publish. A tag that is there already is left as it is. |
| 13 | Land Clients | | The commits `Y` of all clients are brought onto the branch the release was cut from (`release-branch`, default: the default branch), with one push. |

Steps 1 to 8 and 10 to 12 run once per client, each client in a job of its own. The build job can neither publish nor push: it only reads.

Steps 1 to 9 leave nothing behind when they fail, for any client: no client is published before all of them are built. The order of 11 to 13 is on purpose: the tag says the version is out, so it comes after the publish, and the branch comes last, so a branch that refuses the push cannot stop a release.

### Running a release again

A release that failed for one client is run again, the whole run or its failed jobs. The clients that are out must not break it, and must not be built twice.

The tag of a client is pushed last, after its publish. So the tag on the remote is the record that the client is out. Step 2 asks for it before anything is built, and step 11 before anything is published. Nothing else is kept or passed between the jobs to say so:

| The tag of the client | The client | In the rerun |
| --------------------- | ---------- | ------------ |
| is not on the remote | was not released, or failed before its tag | built, published and tagged. A version the registry has from the first run is skipped by the publish. |
| names `Y`, the commit the first run made on `X`, or `X` itself | is out | nothing is built: the job goes on with `Y` as the first run made it. Step 11 finds the tag and publishes nothing, step 12 finds it in place. `Y` still goes to step 13, which finds it on the branch or brings it there. |
| names another commit | is out with other code | the release stops: use a new version |

A second build of a client does not have to arrive at the same commit `Y` for that: it does not happen.

### Why the command runs once

A release runs the command as the release and commits what it changed. It does not run it as any other build first, to see whether the sources of `X` were up to date. That question is asked before the release: every pull request is [checked](dev.md#the-check), and every commit of the branch is [built](main.md) with `RELEASE=false` and has to leave the checkout as the commit has it.

`Y` is made by the build and seen by no review. Cut from a commit whose build is green, it holds the version of the release and what follows from it. Cut from a commit whose build did not pass, it also holds whatever the command regenerated. So release commits whose builds are green.

The command writes the version itself, into the spec and into the file of the client: the workflow only calls it. It gets `VERSION`, `SHA` and `RELEASE` as environment variables, which a mise task, a script or a make target sees without anything being passed on. It writes only where `RELEASE` is `true`.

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

The version is read by a task of the repository, here a mise task. It prints one line for every place, and nothing else:

```toml
[tasks."client:go:version"]
description = "Prints the version of the Go client, once for each place it is kept in"
dir = "{{config_root}}/sdk/go"
quiet = true
run = '''
yq '.info.version' ../../api/openapi.yaml
grep . VERSION
'''
```

| Client | Second line of the task, which reads the file of the client |
| ------ | ----------------------------------------------------------- |
| Go | `grep . VERSION` |
| npm | `jq -r '.version' package.json` |
| Gradle | `sed -n 's/^version=//p' gradle.properties \| grep .` |

The build is a task too. The same task runs on a laptop, where `RELEASE` is not set:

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
      clients: |
        - name: go
          working-directory: sdk/go
          build-command: mise run client:go
          version-command: mise run client:go:version
```

All tasks of a client in one file, and how to run them before a push: [tasks](tasks.md).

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
- The file of the client is committed, and so are generated sources that are meant to be: the builds before the first release already leave nothing new behind.

### Why the client has a tag of its own

- The tag of the release names `X`. The client was built from `Y`.
- Go finds a module in a subdirectory only through a tag `<directory>/v<version>`.
- It is pushed after the publish, so a release that failed halfway has no tag, and a rerun that finds the tag knows the client is out and leaves it alone.

### How the commits reach the branch

Every client is released from the same commit `X`, and each build makes its own commit `Y`, which the tag of its client names. The last job brings all of them onto the branch with one push:

```
X ──── Y-go ───────── M1 ──── M2        main
 ├──── Y-typescript ──┘       │
 └──── Y-java ────────────────┘
```

| The branch since the release | What happens |
| ---------------------------- | ------------ |
| unchanged | the branch moves forward to the first `Y`, the others are merged with a merge commit each |
| gained commits | every `Y` is merged with a merge commit |
| already has a `Y` | nothing for that one, a rerun |
| the release was cut from another branch | nothing lands |

One push, so the branch moves once: it never holds the new version for one client and the old one for another, and the workflows of the branch start once. All clients write the same version into the spec, which merges cleanly because the change is the same.

A `Y` is never squashed or rebased. That would make a new commit, and the tag of the client would name one the branch does not have. Go would then count the versions of the branch from an older tag.

The push uses the token of the checkout. A protected branch takes it only from an identity that may bypass the protection, so a release passes the credentials of such a GitHub App (`client-id`, `private-key`). The push is a push to the branch like any other: it starts the [main build](main.md).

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
| a client has no `version-command` | its build fails at the inputs; step 9 stops the release | pass it |
| a client in the repository root, released from the tag `v1.5.0` | fails at the inputs: the tag of the client would be the tag of the release | give the client a `tag-prefix`, for example `client/v`; a Go module in the root is released from a tag of another name |
| the release would commit `.npmrc`, `.netrc`, `.env`, `.env.*` or `gha-creds-*.json` | fails after step 4, nothing is committed | let git ignore the file, or do not change it in a release |
| the tag of the client names a commit of other code | fails at step 2: the version was used before | release a new version |
| the sources are out of date at `X`, so its build on the branch is red | the release goes through, and `Y` holds what the command regenerated next to the version | release commits whose builds are green |
| the command writes no version, or only into one of the places | fails at step 6, `Y` is undone | write `VERSION` in every place `version-command` reads |
| the release changes a file inside a submodule | fails after step 4, nothing is committed | write the version into files of the repository itself |
| the version is written to a file that git ignores | fails at step 6: `Y` does not hold it | commit the file |
| one client fails in steps 1 to 8 | step 9 finds it missing: no client is published, tagged or brought to the branch | fix it and release again, under the same version |
| a client is published and its tag cannot be pushed | the tag step tries three times, then fails. The client is out without its tag | run the failed job again, not all jobs: it brings back the build that was published and tags its commit. A run of all jobs builds again, and tags the commit of that build |
| the publish of one client fails | that client has no tag; the other clients are out. Nothing is brought to the branch: step 13 does not run, or fails without a push, because the commit of that client is not on the remote | fix and run again: the clients that are out are skipped at step 2 |
| the run is repeated | step 2 finds the tags: nothing is built, published or tagged, and the branch already has the commits | nothing |
| the branch refuses the push | the job fails at step 13; the clients are published and tagged | give the checkout a token that may bypass the protection and rerun, or merge the tags of the clients by hand, with a merge commit each |
| a `Y` conflicts with what the branch gained | the job fails at step 13, the branch is left alone | merge the tags of the clients by hand and resolve the conflict |

The commit `Y` takes its dates from `X`, so a client that is built again, because its first run died before the tag, arrives at the same commit when its generator gives the same output.

Until the commits are on the branch, the builds of the branch keep the version of the release before.
