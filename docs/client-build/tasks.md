# Client build: the tasks of a client

What `template_client_build.yml` calls in the repository of the client, shown as mise tasks.
The three flows that call them: [pull request (dev)](dev.md), [main](main.md) and [release](release.md).

## The three commands

The workflow runs three commands of a client and looks inside none of them. Each is one task of the repository. A script or a make target does the same job: the workflow only runs what `clients` names.

| Task | Input of the client | When it runs | What it has to do |
| ---- | ------------------- | ------------ | ----------------- |
| `client:go` | `build-command` | a pull request with the label, the main branch, a release | generate, build and test the client; at a release also write the version |
| `client:go:check` | `check-command` | every pull request | leave the checkout as the commit has it |
| `client:go:version` | `version-command` | before every build | print the version the sources hold, and nothing else |

```yml
      clients: |
        - name: go
          working-directory: sdk/go
          build-command: mise run client:go
          check-command: mise run client:go:check
          version-command: mise run client:go:version
```

The names are free. `client:<name>`, `client:<name>:check` and `client:<name>:version` keep the tasks of one client next to each other in `mise tasks`.

## The files

The paths are examples: the workflow reads none of them, the tasks do.

```text
mise.toml               the tools and the tasks
api/openapi.yaml        the spec, the version in info.version
sdk/go/VERSION          the file of the client, the version alone
sdk/go/                 the client
```

## mise.toml

```toml
[tools]
go = "latest"
yq = "latest"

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

[tasks."client:go:check"]
description = "Fails when the committed Go client is not what the spec gives"
dir = "{{config_root}}/sdk/go"
run = "go generate ./..."

[tasks."client:go:version"]
description = "Prints the version of the Go client, once for each place it is kept in"
dir = "{{config_root}}/sdk/go"
quiet = true
run = '''
yq '.info.version' ../../api/openapi.yaml
grep . VERSION
'''
```

- Every tool a task calls stands in `[tools]`. The workflow installs them before it reads the version.
- `dir` says where the task runs, so it does not matter where it is called from. The workflow calls it in the `working-directory` of the client, and mise finds the `mise.toml` of the repository from there.
- The workflow gives every command `VERSION`, `SHA` and `RELEASE` as environment variables. A task sees them without anything being passed on.

## The version task

```text
$ mise run client:go:version
1.4.0
1.4.0
```

- One line for every place the version is kept in: the spec and the file of the client. The places have to agree, otherwise the build fails before it starts.
- The standard output holds these lines and nothing else: no heading, no log line, no task it depends on that prints. mise writes its own line about the task to the standard error, where the workflow does not read; `quiet = true` leaves that one out too.
- A place that is missing fails the task: mise stops at the first line that fails.
- It only reads. The version is written by the build of a release and by nothing else, see [release](release.md#how-the-version-and-the-command-look).

The same task for the other clients reads their file:

| Client | File of the client | Lines of the version task |
| ------ | ------------------ | ------------------------- |
| Go | `VERSION` | `yq '.info.version' ../../api/openapi.yaml`<br>`grep . VERSION` |
| npm | `package.json` | `yq '.info.version' ../../api/openapi.yaml`<br>`jq -r '.version' package.json` |
| Gradle | `gradle.properties` | `yq '.info.version' ../../api/openapi.yaml`<br>`sed -n 's/^version=//p' gradle.properties \| grep .` |

And the build of a release writes it: `npm pkg set "version=${VERSION}"` for npm, `sed -i.bak "s/^version=.*/version=${VERSION}/" gradle.properties && rm gradle.properties.bak` for Gradle.

## On a laptop

The tasks are the ones the workflow runs, so a build can be tried before it is pushed:

```bash
mise run client:go:version   # 1.4.0, twice
mise run client:go:check     # then git status: no changed file
mise run client:go           # RELEASE is not set: no version is written
```

What a release would commit, without releasing anything:

```bash
RELEASE=true VERSION=1.5.0 mise run client:go
git diff --stat              # the spec, the file of the client, and what is generated from them
git restore .
```
