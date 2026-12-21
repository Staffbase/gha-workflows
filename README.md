# Reusable Workflows from the Enthusiasts 🎉

The repository contains all general workflows which can be used for every workflow in another repository.
If you want to have more information you can take a look at the [GitHub documentation][reusable-workflows].

If you want to use a template workflow you can copy the following template and adapt it to your specific use case.
You can find all possible template workflows in the directory `.github/workflows` with the name `template_*.yml`.

```yml
name: <your name>

permissions: {}

on: ...

jobs:
  <action name>:
    uses: Staffbase/gha-workflows/.github/workflows/template_*.yml@ce2265959db16544b074bd89b18cd7ec9110da8b # v21.0.0
    permissions: ... # see individual examples below
    with: ...
```

## Example Configurations 🔧

In this section you can find examples of how to use template workflows. For more information, please take a look at the templates.

### Auto-Merge Dependabot

<details>
<summary>The action can be used to auto-merge dependabot PRs.</summary>

This workflow triggers on PRs created by dependabot. It uses the provided GitHub App (e.g. the [staffbase-actions](https://github.com/apps/staffbase-actions) app) to approve the PR and enables auto-merge (`gh pr merge --auto`). The PR merges automatically once all required status checks pass.

The GitHub App must be configured as an `exempt` bypass actor in the applicable ruleset. With `exempt`, the bot's approval satisfies the code-owner review requirement and the repo-level "Allow auto-merge" setting is not required.

At Staffbase, [staffbase-actions](https://github.com/apps/staffbase-actions) is configured as `exempt` bypass actor org-wide.

> **`force` input (default: `false`):** Setting `force: true` switches from `--auto` to `--admin`, which bypasses all branch protection rules. This is a legacy escape hatch. Most repos should **not** set it.

```yml
name: Enable Dependabot Auto-Merge

permissions: {}

on:
  pull_request:

jobs:
  dependabot:
    uses: Staffbase/gha-workflows/.github/workflows/template_automerge_dependabot.yml@ce2265959db16544b074bd89b18cd7ec9110da8b # v21.0.0
    permissions: {}
    with:
      # optional: merge strategy (accepted values: rebase, merge, squash. default: squash)
      strategy: squash
      # optional: comma-separated list of updates to accept (available types: major, minor, patch. default: minor,patch)
      update-types: major,minor,patch
      # optional: allow updates from semver 0.X.X versions; grouped updates are blocked if any dependency is 0.X.X (default: false)
      include-pre-release: true
      # optional: merge Docker updates that change only the image digest and keep the tag (default: true)
      allow-digest-updates: false
    secrets:
      # client id of the GitHub App for authentication
      client_id: ${{ <your-client-id> }}
      # private key of the GitHub App
      private_key: ${{ <your-private-key> }}
```

</details>

### AutoDev

<details>
<summary>The action can be used to merge labeled pull requests into a branch.</summary>

```yml
name: Autodev

permissions: {}

on:
  push:
    branches-ignore:
      - dev
  pull_request:
    types: [labeled, unlabeled, closed]

jobs:
  autodev:
    uses: Staffbase/gha-workflows/.github/workflows/template_autodev.yml@ce2265959db16544b074bd89b18cd7ec9110da8b # v21.0.0
    permissions:
      contents: read
    with:
      # optional: base branch from which the history originates, default: main
      base: master
      # optional: name of the dev branch, default: dev
      branch: your dev branch
      # optional: update status comment, default: false
      # if you want to change the message, please adapt 'success_comment' and/or 'failure_comment'
      comments: true
      # optional: update status label, default: false
      # if you want to change the labels, please adapt 'success_label' and/or 'failure_label'
      labels: true
      # optional: label which should trigger the action, default: dev
      label: deploy
      # optional: resolve merge conflicts with Mergiraf, set to false to use plain Git and skip its download, default: true
      mergiraf: false
      # optional: path relative to the repo root for the merge results JSON (default: '', disabled)
      results_file: generated/autodev-results.json
      # optional: name of the user which does the commit, default: AutoDev Action
      user: your name
      # optional: mail of the user which does the commit, default: staffbot@staffbase.com
      email: your mail
      # optional: path relative to the repo root dir in which the GitOps action should be executed, default: .
      working-directory: ./my-service-folder
    secrets:
      # optional: access token to fetch the pull requests
      token: ${{ <your-token> }}
      # optional: client id of the GitHub App for authentication
      client_id: ${{ <your-client-id> }}
      # optional: private key of the GitHub App
      private_key: ${{ <your-private-key> }}
```

</details>

### Chainguard Lockfile Hashes

<details>
<summary>The action keeps lockfile hashes in sync with Chainguard rebuilds served by Artifact Registry.</summary>

The Artifact Registry `npm` repository serves Chainguard's rebuild of a package where one exists and the npmjs tarball otherwise.
When Chainguard publishes a rebuild of a version the lockfile already pins, the same URL starts serving different bytes and frozen installs fail the integrity check.
This workflow runs `chainctl libraries update-hashes` against the registry and opens a pull request when hashes change. Versions stay the same.

The calling job needs `id-token: write` to read from Artifact Registry.

```yml
name: Chainguard Lockfile Hashes

permissions: {}

on:
  schedule:
    - cron: '0 5 * * 1-5'
  workflow_dispatch:

jobs:
  update-hashes:
    uses: Staffbase/gha-workflows/.github/workflows/template_chainguard_lockfile_hashes.yml@ce2265959db16544b074bd89b18cd7ec9110da8b # v21.0.0
    permissions:
      contents: read
      id-token: write
    with:
      # optional: lockfile to refresh, default: detected in the repository root
      lockfile: frontend/pnpm-lock.yaml
      # optional: registry the project installs from, default: https://europe-npm.pkg.dev/staffbase-artifacts/npm/
      registry-url: https://europe-npm.pkg.dev/staffbase-artifacts/npm/
      # optional: service account to impersonate, default: github-artifact-reader@global-iam-436113.iam.gserviceaccount.com
      service-account: github-artifact-reader@global-iam-436113.iam.gserviceaccount.com
      # optional: chainctl version, default: 0.2.397
      chainctl-version: 0.2.397
      # optional: branch of the pull request, default: chainguard-lockfile-hashes
      branch: update-lockfile-hashes
      # optional: newline-separated pull request labels, default: none
      labels: |
        dependencies
        patch
    secrets:
      # GitHub App is required because GITHUB_TOKEN will not trigger new actions
      client-id: ${{ <your-client-id> }}
      private-key: ${{ <your-private-key> }}
```

</details>

### Changeset Check

<details>
<summary>The action can be used to check a PR for the existance of <a href="https://github.com/changesets/changesets">changeset</a> files. It will then add/update a comment on the PR.</summary>

```yml
name: Changeset Check

permissions: {}

on:
  pull_request:
    types: [opened, reopened, synchronize]

jobs:
  changeset-check:
    uses: Staffbase/gha-workflows/.github/workflows/template_changeset_check.yml@ce2265959db16544b074bd89b18cd7ec9110da8b # v21.0.0
    permissions:
      contents: read
      pull-requests: write
```

</details>

### Changeset Release

<details>
<summary>The action can be used to create release PR and publish releases for repos using PNPM and <a href="https://github.com/changesets/changesets">changesets</a>.</summary>

⚠️ Make sure you have `@changesets/cli` installed as a dev-dependency in your project!

When both `gar-registry` and `service-account` are set, this workflow authenticates to Google Artifact Registry via Workload Identity Federation so projects resolving npm packages from Artifact Registry can install dependencies while still publishing to `node-registry` using `npm-token`. If either input is omitted, Artifact Registry authentication is skipped. The calling job must grant `id-token: write` (missing it fails the run at the planning stage with `startup_failure`).

```yml
name: Release Changesets

permissions: {}

on:
  push:
    branches:
      - main

jobs:
  changeset-release:
    uses: Staffbase/gha-workflows/.github/workflows/template_changeset_release.yml@ce2265959db16544b074bd89b18cd7ec9110da8b # v21.0.0
    permissions:
      contents: read
      id-token: write
    with:
      # optional: The file containing the Node.js version to use, defaults to .nvmrc
      node-version-file: '.node-version'
      # optional: The script to run on publish. Defaults to `pnpm release`
      publish-script: 'pnpm publish'
      # optional: The script to run for bumping the package versions. Defaults to `pnpm changeset version`
      version-script: 'pnpm version'
      # optional: The registry to use for Node.js packages.
      node-registry: 'https://npm.pkg.github.com/'
      # optional: The scope to use for Node.js packages.
      node-registry-scope: '@staffbase'
      # optional: Google Artifact Registry npm endpoint to authenticate against, keyed to the project prefix so /npm-upstream/ tarballs also authenticate (default: none, skips Artifact Registry auth when unset)
      gar-registry: 'https://europe-npm.pkg.dev/<your-project>/'
      # optional: Google Cloud service account to impersonate for Artifact Registry (default: none, skips Artifact Registry auth when unset)
      service-account: '<your-service-account>@<your-project>.iam.gserviceaccount.com'
    secrets:
      # client id of the GitHub App for authentication
      client_id: ${{ <your-client-id> }}
      # private key of the GitHub App
      private_key: ${{ <your-private-key> }}
      # needs write:packages rights
      npm-token: ${{ <your-npm-token> }}
```

</details>

### Client Build

<details>
<summary>The action builds and publishes API clients generated from OpenAPI/AsyncAPI specs.</summary>

One call builds all clients of a repository: `clients` lists them, and each entry names the directory of the client and its commands. The workflow knows no language, assumes no layout and derives no version. How a client is checked, generated, built and tested is one command of its repository: a mise task, a script, a make target. The workflow does not look inside.

Each of the three flows has a page of its own, step by step: [pull request (dev)](docs/client-build/dev.md), [main](docs/client-build/main.md) and [release](docs/client-build/release.md). The commands of a client, as mise tasks of its repository, are on a fourth: [tasks](docs/client-build/tasks.md).

The jobs of a run, in this order:

| Job | Runs | What it does |
| --- | ---- | ------------ |
| Check Client, one per client | a pull request without the `dev-label` | Runs the `check-command` of the client. Nothing is published. |
| Build Client, one per client | a pull request with the `dev-label`, and every other event | Runs the `build-command` and saves what it built. A release first asks whether the tag of the client is on the remote: then the client is out and nothing is built. Holds no token that can publish or push. |
| Clients Ready | after the builds | Are all clients built? If one is missing, nothing below runs. |
| Publish Client, one per client | when all clients are built | Publishes the client from what its build saved, and tags a release. Builds nothing again. A release first asks the tag of the client: when it is there, the client is out and nothing is published again. |
| Land Clients | a release, last | Brings the commits the release made onto `release-branch`, all with one push. |

The publish is all clients or none. The spec has one version, and it must not be out for one client and missing for another because that client failed to build.

What the commands have to do:

1. `build-command` runs in the working directory, with the tools of the mise configuration and read access to Artifact Registry. It sees `VERSION`, `SHA` and `RELEASE` (`true` or `false`).
2. A build that is no release has to leave the checkout as its commit has it, files that git ignores aside. Generated sources that are committed and out of date fail the build: run the command and commit the result in the pull request. Such a build commits nothing.
3. A release runs the command once, with `RELEASE=true`, where the command writes the version itself. What it changed is committed on top of the release commit. It is not run as any other build first: step 2 was asked of the pull request and of every commit of the branch, so release commits whose builds are green.
4. `check-command` is what a pull request runs that did not ask for a build: it answers whether the committed sources of the client are still what the spec gives. It runs under the rule of step 2, so it fails by its exit code or by the files it left changed. A client without one is not checked.

Only a release writes a new version. Its command writes `VERSION` into the sources, into `info.version` of the spec and into a file of the client, and that commit lands on the branch. Every other build reads the version from there with `version-command`, which prints it once for every place it is kept in, and adds its commit. The places have to agree, and a release cannot do without the `version-command`. The [release page](docs/client-build/release.md#how-the-version-and-the-command-look) shows how the version, the command and the version command look.

The client has a tag of its own, next to the tag of the release, for three reasons. The release tag exists before the client is built, so it cannot name what the build changes: the version the release writes into the sources, or the `/v2` a Go module path needs from major version 2 on, which nobody can write before the version is known. Go finds a module in a subdirectory only through a tag `<directory>/v<version>`; for a Go client that tag is the publish. And the tag comes last, after the publish, so it records that the version is out: a release that failed halfway has no tag, and a rerun asks for the tag before it builds. A client whose tag is there is out, and is neither built nor published nor tagged again. The tag of a client must not be the tag the release was started from: a client in the repository root, whose tag is `v<version>` by default, gets a `tag-prefix` of its own, for example `client/v`.

| Build | `version` | Version of the client | Tag |
| ----- | --------- | --------------------- | --- |
| pull request with the `dev-label` | empty | `<version in the sources>-<short sha>`, like `1.5.0-3f2a9c1` | none |
| push to a branch | empty | `<version in the sources>-<short sha>` | none |
| release | set by the caller | the input, like `1.5.0`, which the release writes into the sources | `<working-directory>/v<version>` |

A build that is no release goes to the npm dist-tag `dev`. A release without a `dist-tag` goes to `latest`; a prerelease like `1.4.0-rc.1` has to name its `dist-tag`, or the publish fails before it starts. A client with an `ecosystem` needs a `version-command`: it is published as the version its sources hold plus the commit, and without the command its build fails before it starts.

What a build left goes from its job to the publish job as a workflow artifact: the files git ignores, and for a release the commit it made. Everybody who can read the repository can download an artifact. So nothing of `.git` is saved, and none of `.npmrc`, `.netrc`, `.env`, `.env.*` and `gha-creds-*.json`. A build that writes a secret into another ignored file has to name that file in `exclude`, which also keeps out what the publish does not need, like `node_modules`.

`fail-on-error` decides what a failing client does to the calling workflow. With `true`, the default, the workflow fails and jobs that need it do not run. With `false` the workflow goes on, for example to deploy the service; the job of the client still shows as failed and the job summary and a warning name the step that failed. Either way no client is published unless all of them are built.

The calling job needs `contents: write` for the tags of the clients and the commits of a release, and `id-token: write` for Artifact Registry. A protected release branch takes the commits of a release only from an identity that may bypass the protection: pass the credentials of such a GitHub App as `client-id` and `private-key`.

```yml
name: Clients

permissions: {}

on:
  workflow_dispatch:
    inputs:
      version:
        description: 'Release the clients at this version, for example 1.6.0. Empty builds the ref.'
        required: false
        type: string
  pull_request:
    types: [opened, reopened, labeled, synchronize]
  push:
    branches: [main]

jobs:
  clients:
    uses: Staffbase/gha-workflows/.github/workflows/template_client_build.yml@7a9993c3ebcc73857f3fc05b03014be6f7407230 # unreleased
    permissions:
      contents: write
      id-token: write
    with:
      # the clients of the repository, one entry each. name, working-directory and build-command are required.
      # optional per client: check-command (default: none, the client is not checked),
      # version-command (default: none; a release needs it, and so does a client with an ecosystem),
      # ecosystem: npm or gradle (default: none, nothing is published), package (default: the name in package.json for npm, none for gradle),
      # dist-tag (default: dev for a build that is no release, npm's own choice for a release), gradle-task (default: publish),
      # gradle-version-property (default: version), tag-prefix (default: <working-directory>/v), exclude (default: none)
      # a value that starts with @ or holds a colon and a space is put in quotes, as YAML asks
      clients: |
        - name: go
          working-directory: sdk/go
          build-command: mise run client:go
          check-command: mise run client:go:check
          version-command: mise run client:go:version
          tag-prefix: clients/go/v
        - name: typescript
          working-directory: sdk/typescript
          build-command: mise run client:typescript
          check-command: mise run client:typescript:check
          version-command: mise run client:typescript:version
          ecosystem: npm
          package: '@<your-scope>/<your-package>'
          dist-tag: next
          exclude: sdk/typescript/node_modules
        - name: java
          working-directory: sdk/java
          build-command: mise run client:java
          version-command: mise run client:java:version
          ecosystem: gradle
          package: '<your-group>:<your-artifact>'
          gradle-task: publishMavenPublicationToGarRepository
          gradle-version-property: pkgVersion
      # optional: install the tools of the repository's mise configuration, default: true
      mise: false
      # optional: version of a release, for all clients, default: none, a build that writes no version
      version: ${{ inputs.version }}
      # optional: branch the commits of a release are brought to, default: the default branch
      release-branch: release-1.x
      # optional: fail the workflow when a client fails, default: true
      fail-on-error: false
      # optional: pull request label that asks for a build and a publish, default: clients
      dev-label: client-build
      # optional: service account that reads Artifact Registry, default: github-artifact-reader@global-iam-436113.iam.gserviceaccount.com
      service-account: github-artifact-reader@global-iam-436113.iam.gserviceaccount.com
      # optional: GONOSUMDB for commands that resolve Go modules, default: none
      gonosumdb: github.com/<your-org>/*
    secrets:
      # optional: GitHub App, so the commits of a release get onto a protected branch
      client-id: ${{ <your-client-id> }}
      private-key: ${{ <your-private-key> }}
      # optional: GOPROXY for commands that resolve Go modules
      goproxy: ${{ <your-goproxy> }}
```

</details>

### Find Flaky Tests

<details>
<summary>The action can be used to find flaky tests.</summary>

```yml
name: Find flaky tests

permissions: {}

on:
  # At 05:00 on Monday.
  schedule:
    - cron: '0 5 * * 1'

jobs:
  flaky-tests:
    uses: Staffbase/gha-workflows/.github/workflows/template_flaky_tests.yml@ce2265959db16544b074bd89b18cd7ec9110da8b # v21.0.0
    permissions:
      checks: read
      contents: read
    with:
      # identifier for the slack channel
      slack-channel-id: 45678787976
      # name of the slack channel
      slack-channel-name: '#flaky-tests'
      # optional: name of the repository where it should check, default: current repository
      repository: 'Staffbase/test-flaky'
      # optional: name of the branch where it should check, default: main
      branch: 'master'
      # optional: file path suffixes (comma seperated) to filter the test files
      path-suffixes: '.spec.ts,.spec.tsx,.test.ts,.test.tsx'
      # prefix of the test run which should be filtered out
      prefix: 'test-'
    secrets:
      # URL of the Slack incoming webhooks
      slack-incoming-webhooks-url: ${{ secrets.SLACK_INCOMING_WEBHOOKS_URL }}
      # GitHub token
      token: ${{ secrets.GITHUB_TOKEN }}
```

</details>

### GitOps

<details>
<summary>The action can be used to build and publish a docker image.</summary>

Every image is pushed to Google Artifact Registry (`gar-registry`) only. Set `docker-registry`
(together with the `docker-username`/`docker-password` secrets) to additionally push to another
registry such as the legacy Harbor. GAR is the primary registry, used for release-retag lookups,
and authenticates via Workload Identity Federation
([`setup-artifact-registry-action`](https://github.com/Staffbase/setup-artifact-registry-action)), not a stored credential, so the
calling job must grant `id-token: write`. The job also writes GitOps deployment tracking
annotations, which needs `deployments: write`. A reusable workflow's job can only use a
permission the caller also grants, so missing either one fails the whole run at the planning
stage (`startup_failure`, no jobs created) rather than just the affected step.

Both single-architecture and multi-architecture builds also expose the job's GAR access
token as the BuildKit secret `gar_token`. Dockerfiles can mount it with
`RUN --mount=type=secret,id=gar_token,required=true` to authenticate package downloads
from Artifact Registry. Registry login alone does not authenticate commands inside a
build container. The token is short-lived; do not copy it into image layers or logs.
Caller-provided `docker-build-secrets` are preserved; `gar_token` is reserved for the
template-generated token and must not be supplied by callers.

```yml
name: GitOps

permissions: {}

on: [push]

jobs:
  gitops:
    uses: Staffbase/gha-workflows/.github/workflows/template_gitops.yml@ce2265959db16544b074bd89b18cd7ec9110da8b # v21.0.0
    permissions:
      contents: read
      deployments: write
      id-token: write
    with:
      # optional: additional registry to push to besides GAR (e.g. a legacy Harbor), default: "" (GAR only)
      docker-registry: '<your-registry>'
      # optional: Google Artifact Registry path images are pushed to, default: "europe-docker.pkg.dev/staffbase-artifacts/images-publish"
      gar-registry: '<your-gar-path>'
      # optional: list of build-time variables
      docker-build-args: |
        "any important args"
      # optional: set the target stage to build
      docker-build-target: 'any target'
      # optional: set the target platforms for build (e.g., linux/arm64), default: "linux/amd64"
      docker-build-platform: "linux/arm64"
      # optional: set the provenance level of the docker build, default: "false"
      docker-build-provenance: '<your-provenance-level>'
      # optional: re-execute Dockerfile steps without external cache import/export, default: false
      docker-build-no-cache: true
      # optional: refresh cached OS package layers (apt/apk upgrade) by rotating the layer cache, empty (default) or 'weekly'
      # (alternative to docker-build-no-cache: it has no effect when docker-build-no-cache is true)
      # docker-build-cache-rotation: 'weekly'
      # optional: set to "false" to skip stamping deploy.staffbase.com/* annotations onto updated GitOps manifests, default: "true"
      deployment-annotations: "false"
      # optional: should the last stage image be retagged for the release image, default: false
      docker-disable-retagging: true
      # optional: path to the Dockerfile, default: ./Dockerfile
      docker-file: <path-to-Dockerfile>
      # optional: name of the docker image, default: private/<repository_name>
      docker-image: <your-image>
      # optional: custom tag for the productive docker image which is preferred over the tag generated by the workflow
      docker-custom-tag: <your-tag>
      # optional: insert a UTC timestamp into dev/main/master tags (e.g. dev-20260602143055-<short-sha>) for sortable Flux image automation, default: false
      docker-tag-timestamp: true
      # optional: organization of the gitops repository, default: github.repository_owner
      gitops-organization: <your-organization>
      # optional: repository where to update the files, default: mops
      gitops-repository: '<your-repository>'
      # optional: user which does the commit, default: "staffbase-actions"
      gitops-user: '<your-user>'
      # optional: email of the user which does the commit, default: "staffbase-actions[bot]@users.noreply.github.com"
      gitops-email: '<your-email>'
      # optional: files which should be updated for dev
      gitops-dev: |-
        your files
      # optional: files which should be updated for stage
      gitops-stage: |-
        your files
      # optional: files which should be updated for prod
      gitops-prod: |-
        your files
      # optional: CPU cores of the build runner, 0 (standard ubuntu-26.04), 8 or 16 (ubuntu-26.04-8core / -16core); multi-arch builds arm64 on the -arm twin, default: 0
      runner-cores: 8
      # optional: build linux/amd64 and linux/arm64 natively via a job matrix and merge them into one multi-arch image, default: false
      multi-arch: true
      # optional: base name of the artifact carrying the per-arch digests, only change it when building more than one multi-arch image in a workflow, default: docker-digests
      multiarch-artifact-name: docker-digests-my-service
      # optional: Upwind.io client ID
      upwind-client-id: ${{ vars.UPWIND_CLIENT_ID }}
      # optional: Upwind.io organization ID
      upwind-organization-id: ${{ vars.UPWIND_ORGANIZATION_ID }}
    secrets:
      # optional: username for the docker registry
      docker-username: ${{ <your-docker-username> }}
      # optional: password for the docker registry
      docker-password: ${{ <your-docker-password> }}
      # optional: list of secrets to expose to the build (e.g., key=string, GIT_AUTH_TOKEN=mytoken)
      docker-build-secrets: |
        "${{ <your-secrets> }}"
      # optional: list of secret files to expose to the build (e.g., key=filename, MY_SECRET=./secret.txt)
      docker-build-secret-files: |
        "${{ <your-secret-files> }}"
      # optional: token to access the repository
      gitops-token: ${{ <your-gitops-token> }}
      # optional: gonosumdb environment variable
      gonosumdb: ${{ <your-gonosumdb> }}
      # optional: client id of the GitHub App for authentication
      client-id: ${{ <your-client-id> }}
      # optional: private key of the GitHub App
      private-key: ${{ <your-private-key> }}
      # optional: Upwind client secret
      upwind-client-secret: ${{ secrets.UPWIND_CLIENT_SECRET }}
```

For single-architecture builds only, custom output destinations can be configured
with `docker-build-outputs` (unset by default). For example:

```yaml
with:
  multi-arch: false
  docker-build-outputs: 'type=registry,push=true,compression=gzip,force-compression=true'
```

Multi-architecture builds use the action's digest exporter and default compression.

</details>

### Jira Ticket Tagging

<details>
<summary>
The action can be used to collect all jira issues between the last two tags created.
Then the jira issues will be updated with a release date and the labels will be tagged with the current tag name.
</summary>

```yml
name: Annotate Jira Issues

permissions: {}

on:
  push:
    tags: ['**']

jobs:
  jira_annotate:
    uses: Staffbase/gha-workflows/.github/workflows/template_jira_tagging.yml@ce2265959db16544b074bd89b18cd7ec9110da8b # v21.0.0
    permissions:
      contents: read
    with:
      # optional: name of the service to add as label, default: name of the repository
      name: 'component name'
      # optional: regex to match the tags
      tag-matcher: your regex
    secrets:
      # basic url for jira api
      jira-url: ${{ <your-url> }}
      # api token for jira usage
      jira-token: ${{ <your-token> }}
      # email of the api token owner
      jira-email: ${{ <your-email> }}
```

</details>

### LaunchDarkly Code References

<details>
<summary>
The action can be used to collect and push code references for LaunchDarkly feature flags.
</summary>

```yml
name: Find LaunchDarkly flag code references

permissions: {}

on:
  push:
    branches:
      - main

jobs:
  ld_code_references:
    uses: Staffbase/gha-workflows/.github/workflows/template_launchdarkly_code_references.yml@ce2265959db16544b074bd89b18cd7ec9110da8b # v21.0.0
    permissions:
      contents: read
    with:
      # optional: key of the LD project, default: default
      project-key: 'my-project'
    secrets:
      # LD access token with correct access rights
      access-token: ${{ <your-access-token> }}
```

</details>

### Merge Block

<details>
<summary>The action can be used to block the merge if a do not merge label is set.</summary>

```yml
name: Merge Block

permissions: {}

on:
  pull_request:
    types: [opened, labeled, unlabeled]

jobs:
  block:
    uses: Staffbase/gha-workflows/.github/workflows/template_merge_block.yml@ce2265959db16544b074bd89b18cd7ec9110da8b # v21.0.0
    permissions:
      pull-requests: write
    with:
      # optional: name of the label if the PR should not be merged, default: do not merge
      label: merge block
      # optional: comment when the PR is blocked, default: true
      comment: false
```

</details>

### Release Guard

<details>
<summary>The action can be used to ensure a release is only published for the latest validated build.</summary>

Pass the build commit SHA through the required `build-sha` input. The shared guard checks that the workflow run was a successful push to the repository's default branch, that the commit is still the latest commit on that branch, and that it is not already the commit targeted by the repository's latest stable release. It checks only the latest stable release, not every published release. The `publish` output is `true` only when all checks pass; use it to gate the version and release jobs.

```yml
name: Release

permissions: {}

on:
  workflow_run:
    workflows: [CI]
    types: [completed]
    branches: [main]

concurrency:
  group: ${{ github.workflow }}
  cancel-in-progress: false
  queue: max

jobs:
  release_guard:
    uses: Staffbase/gha-workflows/.github/workflows/template_release_guard.yml@ce2265959db16544b074bd89b18cd7ec9110da8b # v21.0.0
    permissions:
      contents: read
    with:
      # commit SHA of the build to validate
      build-sha: ${{ github.event.workflow_run.head_sha }}

  version:
    needs: release_guard
    if: needs.release_guard.outputs.publish == 'true'
    uses: Staffbase/gha-workflows/.github/workflows/template_release_version.yml@ce2265959db16544b074bd89b18cd7ec9110da8b # v21.0.0
    permissions:
      contents: read

  release:
    needs: [release_guard, version]
    if: needs.release_guard.outputs.publish == 'true'
    uses: Staffbase/gha-workflows/.github/workflows/template_release_drafter.yml@ce2265959db16544b074bd89b18cd7ec9110da8b # v21.0.0
    permissions:
      contents: write
      pull-requests: read
    with:
      publish: true
      tag: ${{ needs.version.outputs.new_tag }}
      version: ${{ needs.version.outputs.new_version }}
      commitish: ${{ github.event.workflow_run.head_sha }}
```

The Release Guard passes a build SHA as the Release Drafter `commitish`. Do not combine this SHA with `filter-by-commitish: true`; that option requires a branch-style commitish matching the release-drafter configuration.

</details>

### Release Drafter

<details>
<summary>The action can be used to draft automatically a new release.</summary>

If you want to use the template action please note that you must have the configuration file `.github/release-drafter.yml`.
More information on how to configure this file can be found [here](https://github.com/marketplace/actions/release-drafter#configuration).
The optional `commitish` input is left unset by default, preserving the caller's release-drafter configuration and default behavior. When `filter-by-commitish: true`, set a branch-style `commitish` that matches the branch in the configuration; do not use a build SHA.

```yml
name: Release Drafter

permissions: {}

on:
  push:
    branches:
      - main

jobs:
  update_release_draft:
    uses: Staffbase/gha-workflows/.github/workflows/template_release_drafter.yml@ce2265959db16544b074bd89b18cd7ec9110da8b # v21.0.0
    permissions:
      contents: write
      pull-requests: read
    with:
      # optional: name of the release drafter configuration file, default: release-drafter.yml
      config-name: release-drafter-test.yml
      # optional: name of the release
      name: Version X.Y.Z
      # optional: should the release be published, default: false
      publish: true
      # optional: tag name of the release
      tag: vX.Y.Z
      # optional: version to be associated with the release
      version: X.Y.Z
      # optional: commitish to use; omit to preserve configured/default behavior.
      # Use a SHA only when filter-by-commitish is false; otherwise use the configured branch.
      # commitish: <branch-or-sha>
      # optional: prerelease status of the release, default: false
      prerelease: true
      # optional: prerelease identifier of the release
      prerelease-identifier: alpha
    secrets:
      # optional: access token for the release drafter
      token: ${{ <your-token> }}
      # optional: client id of the GitHub App for authentication
      client_id: ${{ <your-client-id> }}
      # optional: private key of the GitHub App
      private_key: ${{ <your-private-key> }}
```

</details>

### Release Version Detector

<details>
<summary>The action can be used to get the next version for a service.</summary>

The new version is in the format `YEAR.WEEK.COUNTER` (weekly, with the ISO week-based year, so 1 January 2027 is `2026.53`), `YEAR.MONTH.COUNTER` (monthly, calendar year, month without a leading zero) or `YEAR.QUARTER.COUNTER` (quarterly, calendar year). You will get the version as output with the key `new_version` and the new tag with the key `new_tag`.
You can remove all other version resolver from your configuration.

```yml
name: Release Version Detector

permissions: {}

on:
  push:
    branches:
      - main

jobs:
  new_version:
    uses: Staffbase/gha-workflows/.github/workflows/template_release_version.yml@ce2265959db16544b074bd89b18cd7ec9110da8b # v21.0.0
    permissions:
      contents: read
    with:
      # optional: prefix of the tag in order to find the last release; this is useful for multi artifact/service repositories, default: 'v'
      tag-prefix: 'app-v'
      # optional: suffix of the tag in order to find the last release; this is useful for multi artifact/service repositories, default: '' (empty string)
      tag-suffix: '-native'
      # optional: format of the version: 'weekly', 'monthly' or 'quarterly', default: weekly
      format: 'quarterly'
```

You could use the action in combination with the reusable release drafter.
Make sure to add the following lines to update the week number correctly for a draft release.

```yml
on:
  schedule:
    # run every Monday at midnight and every new year to ensure the draft release have the correct week number
    - cron: '0 0 * * 1'
    - cron: '0 0 1 1 *'
```

With the monthly format, run it on the first day of every month instead: `- cron: '0 0 1 * *'`.

</details>

### Secret Scanning

<details>
<summary>This workflow should be called by a PR and will scan it's commits for leaked credentials. The workflow will fail if any results are found.</summary>

```yml
name: Secret Scan

permissions: {}

on: [pull_request]

jobs:
  trufflehog:
    permissions:
      contents: read
    uses: Staffbase/gha-workflows/.github/workflows/template_secret_scan.yml@ce2265959db16544b074bd89b18cd7ec9110da8b # v21.0.0
```

</details>

### Security Rebuild

<details>
<summary>The action re-releases prod when the Chainguard base image of the last release changed.</summary>

The `Dockerfile` pins the base tag without a digest, so every build pulls the latest base. The workflow compares the base layers of the image running the last `v*` release with the current base. When they differ, it tags the release commit again as `<release>-r<N>`, like Chainguard's epochs. The tag build deploys it, so the prod Flux ImagePolicy must accept `-rN` tags. The tag build must set `docker-disable-retagging: 'true'` in [GitOps](#gitops), already at the release commit, or it retags the old image instead of building on the new base. Release tags must start with `v` (for example `v2026.47.1`), as ADR0004 Service Versioning requires, or with `tag-prefix` in repositories with one folder per image (releases `mobsf/4.6.9-3`, rebuilds `mobsf/4.6.9-3-r1`). `check-packages: true` also checks for apk upgrades, so packages installed in the `Dockerfile` count too (apk-based images only). See [security-rebuild-action](https://github.com/Staffbase/security-rebuild-action) for details.

```yml
name: Security Rebuild

permissions: {}

on:
  schedule:
    - cron: '0 6 * * *'
  workflow_dispatch:

concurrency:
  group: ${{ github.workflow }}

jobs:
  security-rebuild:
    uses: Staffbase/gha-workflows/.github/workflows/template_security_rebuild.yml@ce2265959db16544b074bd89b18cd7ec9110da8b # v21.0.0
    permissions:
      contents: read
      id-token: write
    with:
      # optional: image the release tags are published as, default: europe-docker.pkg.dev/staffbase-artifacts/images/sb-images/<repository_name>
      image: europe-docker.pkg.dev/staffbase-artifacts/images/sb-images/<your-image>
      # optional: Dockerfile whose last FROM is the base image, default: Dockerfile
      dockerfile: docker/Dockerfile
      # optional: release tags are <tag-prefix><version>[-N], default: published v* releases
      tag-prefix: <image-folder>/
      # optional: also check for apk upgrades of packages installed in the Dockerfile, default: false
      check-packages: true
    secrets:
      # GitHub App is required because a tag pushed with GITHUB_TOKEN does not trigger the tag build
      client-id: ${{ vars.STAFFBASE_ACTIONS_CLIENT_ID }}
      private-key: ${{ secrets.STAFFBASE_ACTIONS_PRIVATE_KEY }}
```

</details>

### Stale

<details>
<summary>The action can be used to close old pull requests or issues automatically after a few days.</summary>

```yml
name: Stale PRs

permissions: {}

on:
  schedule:
    - cron: '0 0 * * 1-5'

jobs:
  stale:
    uses: Staffbase/gha-workflows/.github/workflows/template_stale.yml@ce2265959db16544b074bd89b18cd7ec9110da8b # v21.0.0
    permissions:
      contents: write
      pull-requests: write
      issues: write
    with:
      # optional: comment on the stale pull request while closed, default: This stale PR was closed because there was no activity.
      close-pr-message: your message
      # optional: idle number of days before marking pull requests stale, default: 60
      days-before-pr-stale: 30
      # optional: delete branch after closing the pull request, default: true
      delete-branch: false
      # optional: labels on pull requests exempted from stale
      exempt-pr-labels: your labels
      # optional: label to apply on staled pull requests, default: stale
      stale-pr-label: staling
      # optional: comment on the staled pull request, default: This PR has been automatically marked as stale because there has been no recent activity in the last 60 days. It will be closed in 7 days if no further activity occurs such as removing the label.
      stale-pr-message: your message
```

</details>

### TechDocs Monorepo (Azure)

<details>
<summary>This GitHub Action can be used for generating and publishing Backstage TechDocs for a monorepo. It is limited to an Azure Storage account.</summary>

```yml
name: TechDocs

permissions: {}

on:
  push:
    branches:
      - 'main'
    paths:
      - 'docs/**'
      - 'mkdocs.yml'
      - '.github/workflows/techdocs.yaml'

jobs:
  techdocs:
    uses: Staffbase/gha-workflows/.github/workflows/template_techdocs_monorepo.yml@ce2265959db16544b074bd89b18cd7ec9110da8b # v21.0.0
    permissions:
      contents: read
    secrets:
      # required: specifies an Azure Storage account name
      azure-account-name: ${{ vars.TECHDOCS_AZURE_ACCOUNT_NAME }}
      # required: specifies the access key associated with the storage account
      azure-account-key: ${{ secrets.TECHDOCS_AZURE_ACCESS_KEY }}
```

</details>

### TechDocs

<details>
<summary>This GitHub Action can be used for generating and publishing Backstage TechDocs.</summary>

When both `gar-registry` and `service-account` are set, this workflow authenticates to Google Artifact Registry via Workload Identity Federation so repositories whose `.npmrc` resolves npm packages from Artifact Registry can install `@techdocs/cli`. If either input is omitted, Artifact Registry authentication is skipped. The calling job must grant `id-token: write` (missing it fails the run at the planning stage with `startup_failure`).

```yml
name: TechDocs

permissions: {}

on:
  push:
    branches:
      - 'main'
    paths:
      - 'docs/**'
      - 'mkdocs.yml'
      - '.github/workflows/techdocs.yaml'

jobs:
  techdocs:
    uses: Staffbase/gha-workflows/.github/workflows/template_techdocs.yml@ce2265959db16544b074bd89b18cd7ec9110da8b # v21.0.0
    permissions:
      contents: read
      # Required for OIDC authentication to Google Artifact Registry
      id-token: write
    with:
      # optional: Google Artifact Registry npm endpoint to authenticate against, keyed to the project prefix so /npm-upstream/ tarballs also authenticate (default: none, skips Artifact Registry auth when unset)
      gar-registry: 'https://europe-npm.pkg.dev/<your-project>/'
      # optional: Google Cloud service account to impersonate for Artifact Registry (default: none, skips Artifact Registry auth when unset)
      service-account: '<your-service-account>@<your-project>.iam.gserviceaccount.com'
      # optional: kind of the Backstage entity, default: Component
      # ref: https://backstage.io/docs/features/software-catalog/descriptor-format#contents
      entity-kind: Component
      # optional: name of the Backstage entity, default: repository name
      entity-name: custom-entity-name
      # optional: list of space separated additional python plugins to install
      additional-plugins: 'mkdocs-minify-plugin\>=0.3'
    secrets:
      # optional: specifies an Azure Storage account name
      azure-account-name: ${{ vars.TECHDOCS_AZURE_ACCOUNT_NAME }}
      # optional: specifies the access key associated with the storage account
      azure-account-key: ${{ secrets.TECHDOCS_AZURE_ACCESS_KEY }}
```

</details>

### Terraform Format

<details>
<summary>This GitHub Action checks the formatting of Terraform files and commit fixes if necessary.</summary>

```yml
name: Terraform

permissions: {}

on: [pull_request]

jobs:
  terraform:
    uses: Staffbase/gha-workflows/.github/workflows/template_terraform_format.yml@ce2265959db16544b074bd89b18cd7ec9110da8b # v21.0.0
    permissions:
      contents: read
      pull-requests: write
    with:
      # optional: Terraform version, default: latest
      terraform-version: latest
      # optional: Committer name, default: staffbase-actions[bot]
      committer-name: staffbase-actions[bot]
      # optional: Committer email, default: staffbase-actions[bot]@users.noreply.github.com
      committer-email: staffbase-actions[bot]@users.noreply.github.com
    secrets:
      # GitHub App is required because GITHUB_TOKEN will not trigger new actions
      client-id: ${{ <your-client-id> }}
      private-key: ${{ <your-private-key> }}
```

</details>

### Vulnerability Management

<details>
<summary>The action can be used to send an image publish event to Upwind.</summary>

```yml
name: Image Publish Event to Upwind

permissions: {}

on: [push]

jobs:
  build:
    # your job that builds and pushes the image to GAR
    runs-on: ubuntu-26.04
    outputs:
      docker-tag: ${{ steps.build.outputs.docker-tag }}
    steps:
      - id: build
        run: echo "docker-tag=<your-tag>" >> "$GITHUB_OUTPUT"
  upwind-image-publish:
    needs: build
    uses: Staffbase/gha-workflows/.github/workflows/template_vulnerability_management.yml@ce2265959db16544b074bd89b18cd7ec9110da8b # v21.0.0
    permissions:
      contents: read
      id-token: write
    with:
      # optional: Google Artifact Registry path the image was pushed to, default: "europe-docker.pkg.dev/staffbase-artifacts/images-publish"
      gar-registry: 'europe-docker.pkg.dev/<project>/<repository>'
      # optional: name of the docker image, default: sb-images/<repository_name>
      docker-image: <your-image>
      # required: tag of the already pushed image that the event is created for
      docker-tag: ${{ needs.build.outputs.docker-tag }}
      # required: Upwind client id, the workflow fails if it or the secret is empty
      upwind-client-id: ${{ vars.UPWIND_CLIENT_ID }}
    secrets:
      # required: Upwind client secret, the workflow fails if it or the client id is empty
      upwind-client-secret: ${{ secrets.UPWIND_CLIENT_SECRET }}
```

</details>

### Yamllint

<details>
<summary>The action can be used to check yaml files for formatting.</summary>

```yml
name: YAMLlint

permissions: {}

on:
  push:
    branches:
      - '**'
    tags-ignore:
      - '**'

jobs:
  yamllint:
    uses: Staffbase/gha-workflows/.github/workflows/template_yaml.yml@ce2265959db16544b074bd89b18cd7ec9110da8b # v21.0.0
    permissions:
      contents: read
      checks: write
    with:
      # optional: name of the running action, default: yamllint / yamllint
      action-name: your name
      # optional: path which files should be checked recursively, default: .
      target-path: your path
```

</details>

## Limitations 🚧

With the current implementation of the reusable workflows from GitHub, we have some usage limitations.

- It isn't possible to [access environment variables][reusable-workflow-env] and [secrets][reusable-workflow-secrets], so it's necessary to pass them to the workflow. But we don't want to do it for all secrets.

- Reusable workflows can only restrict `GITHUB_TOKEN` permissions, not escalate them. The calling workflow must grant at least the permissions required by the reusable workflow. All examples above include the minimum required `permissions` for each workflow. For more details, see the [GitHub documentation][reusable-workflow-permissions].

There are also some [further limitations][further-limitations] if you want to use the `GITHUB_TOKEN`.

## Release 🔖

To create a new release just use [this page][release-new] and publish the draft release.

## Contributing 👥

Please read [CONTRIBUTING.md](CONTRIBUTING.md) for details on our code of conduct, and the process for submitting pull requests to us.

## License 📄

This project is licensed under the Apache-2.0 License - see the [LICENSE.md](LICENSE) file for details.

<table>
  <tr>
    <td>
      <img src="docs/assets/images/staffbase.png" alt="Staffbase GmbH" width="96" />
    </td>
    <td>
      <b>Staffbase GmbH</b>
      <br />Staffbase is an internal communications platform built to revolutionize the way you work and unite your company. Staffbase is hiring: <a href="https://staffbase.com/jobs/" target="_blank" rel="noreferrer">staffbase.com/jobs</a>
      <br /><a href="https://github.com/Staffbase" target="_blank" rel="noreferrer">GitHub</a> | <a href="https://staffbase.com/" target="_blank" rel="noreferrer">Website</a> | <a href="https://staffbase.com/jobs/" target="_blank" rel="noreferrer">Jobs</a>
    </td>
  </tr>
</table>

[reusable-workflows]: https://docs.github.com/en/actions/learn-github-actions/reusing-workflows
[release-new]: https://github.com/Staffbase/gha-workflows/releases
[reusable-workflow-secrets]: https://github.com/orgs/community/discussions/17554
[reusable-workflow-env]: https://github.com/orgs/community/discussions/26671
[reusable-workflow-permissions]: https://docs.github.com/en/actions/reference/workflows-and-actions/reusing-workflow-configurations#access-and-permissions-for-nested-workflows
[further-limitations]: https://docs.github.com/en/actions/security-guides/automatic-token-authentication#using-the-github_token-in-a-workflow
