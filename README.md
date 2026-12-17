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
    uses: Staffbase/gha-workflows/.github/workflows/template_*.yml@7a9993c3ebcc73857f3fc05b03014be6f7407230 # v20.9.0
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
    uses: Staffbase/gha-workflows/.github/workflows/template_automerge_dependabot.yml@7a9993c3ebcc73857f3fc05b03014be6f7407230 # v20.9.0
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
    uses: Staffbase/gha-workflows/.github/workflows/template_autodev.yml@7a9993c3ebcc73857f3fc05b03014be6f7407230 # v20.9.0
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

### CD

<details>
<summary>The action can be used to deliver what a repository ships: the images of its services, the release draft, its client libraries, its TechDocs and the Jira annotation of a release.</summary>

Every block is off unless its input is given, and the workflow fails when nothing is enabled. The event decides what a run delivers:

| Event | Delivered |
| --- | --- |
| push to `dev` | images, tagged `dev-<timestamp>-<sha>` |
| push to `main` | images, tagged `main-<timestamp>-<sha>`; the release draft; a build of every client, published as `<version in its sources>-<sha>`; TechDocs |
| release published | the image of that commit, retagged with the version; every client at the version of the release; the Jira annotation |

Anything else delivers nothing: a pull request, another branch, a tag that is not a service release. The template lints and tests nothing; let its job wait for the CI job with `needs`.

The service block is on when a service names an `image`, or with `service: true`, which ships one image named after the repository from `./Dockerfile`. Each image is built with the build args `VERSION`, `REVISION` and `BRANCH`; `VERSION` is the version of the release on a release and `<stream>-<sha>` for `dev` and `main`. A release retags the image built from the same commit on `main`, so production runs what stage ran; `retag: false` builds it again. The release draft needs `.github/release-drafter.yml`, and publishing it is what starts a release.

The service, its spec and its clients have one version, and it is a semantic version, for example `1.7.0`. Only a release has a version of its own. The release draft resolves it from the labels `major`, `minor` and `patch` of the pull requests merged since the last release, as the release-drafter configuration of the repository says. On a release every client is built with the version of the release, published and tagged `<working-directory>/v1.7.0`, and the commits that hold the version are brought to the main branch. A build from `main` writes no version. `clients` is the list the Client Build template takes, and that template decides how a client is built, published and tagged. The CI template checks and builds the clients of a pull request, and the Pull Request template checks the labels.

The calling job must grant the permissions below. The organization's secrets and variables (GitHub App, TechDocs storage, Jira) are read by name, which needs `secrets: inherit`.

```yml
name: CD

permissions: {}

on:
  push:
    branches:
      - main
      - dev
  release:
    types: [published]

jobs:
  cd:
    uses: Staffbase/gha-workflows/.github/workflows/template_cd.yml@7a9993c3ebcc73857f3fc05b03014be6f7407230 # v20.9.0
    permissions:
      contents: write
      deployments: write
      id-token: write
      pull-requests: read
    secrets: inherit
    with:
      # optional: services of the repository; one image per service that names an image, here with a Dockerfile of its own (default: none)
      services: |
        - name: api
          path: services/api
          image: shop-api
        - name: worker
          path: services/worker
          image: shop-worker
          dockerfile: build/worker.Dockerfile
        - name: lib
          path: lib
      # optional: ship the service; true, false, or a map with retag, tag-prefix and multi-arch (default: on when a service names an image, with retag: true, tag-prefix: "", multi-arch: false)
      service: |
        retag: false
        tag-prefix: v
        multi-arch: true
      # optional: the clients of the repository, as the JSON list the Client Build template takes (default: none)
      clients: |
        [
          {
            "name": "go",
            "working-directory": "sdk/go",
            "build-command": "mise run client:go",
            "version-command": "grep . VERSION"
          },
          {
            "name": "typescript",
            "working-directory": "sdk/typescript",
            "build-command": "mise run client:typescript",
            "version-command": "jq -r '.version' package.json",
            "ecosystem": "npm"
          }
        ]
      # optional: publish the TechDocs site from the main branch (default: false)
      docs: true
      # optional: annotate the Jira issues of a release (default: false)
      jira: true
      # optional: branch that is built for stage and that releases are drafted from (default: the default branch of the repository)
      main-branch: master
      # optional: branch that is built for dev (default: dev)
      dev-branch: develop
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
    uses: Staffbase/gha-workflows/.github/workflows/template_chainguard_lockfile_hashes.yml@7a9993c3ebcc73857f3fc05b03014be6f7407230 # v20.9.0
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
    uses: Staffbase/gha-workflows/.github/workflows/template_changeset_check.yml@7a9993c3ebcc73857f3fc05b03014be6f7407230 # v20.9.0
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
    uses: Staffbase/gha-workflows/.github/workflows/template_changeset_release.yml@7a9993c3ebcc73857f3fc05b03014be6f7407230 # v20.9.0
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
    uses: Staffbase/gha-workflows/.github/workflows/template_flaky_tests.yml@7a9993c3ebcc73857f3fc05b03014be6f7407230 # v20.9.0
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
    uses: Staffbase/gha-workflows/.github/workflows/template_gitops.yml@7a9993c3ebcc73857f3fc05b03014be6f7407230 # v20.9.0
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
      # optional: defines the github runner for the gitops step if (e.g. ubuntu-24.04-arm for arm builds), default: ubuntu-24.04
      runs-on: ubuntu-24.04-arm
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
    uses: Staffbase/gha-workflows/.github/workflows/template_jira_tagging.yml@7a9993c3ebcc73857f3fc05b03014be6f7407230 # v20.9.0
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
    uses: Staffbase/gha-workflows/.github/workflows/template_launchdarkly_code_references.yml@7a9993c3ebcc73857f3fc05b03014be6f7407230 # v20.9.0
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
    uses: Staffbase/gha-workflows/.github/workflows/template_merge_block.yml@7a9993c3ebcc73857f3fc05b03014be6f7407230 # v20.9.0
    permissions:
      pull-requests: write
    with:
      # optional: name of the label if the PR should not be merged, default: do not merge
      label: merge block
      # optional: comment when the PR is blocked, default: true
      comment: false
```

</details>

### Pull Request

<details>
<summary>The action bundles what reacts to a pull request: AutoDev, the Dependabot auto-merge and a check for the version bump label.</summary>

Every block is off unless its input is `true`, and the workflow fails when nothing is enabled. Each block decides by itself which events it acts on, so the caller passes all of them on. Without `client-id` and `private-key` the GitHub App is read from the `STAFFBASE_ACTIONS_CLIENT_ID` variable and the `STAFFBASE_ACTIONS_PRIVATE_KEY` secret, which needs `secrets: inherit`.

`bump-label` fails a pull request that does not carry exactly one of the labels `major`, `minor` and `patch`. Its check is named `pull-request / bump label`.

```yml
name: Pull Request

permissions: {}

on:
  pull_request:
    types: [opened, synchronize, reopened, labeled, unlabeled, closed]
  merge_group:
  push:
    branches:
      - main

jobs:
  pull-request:
    uses: Staffbase/gha-workflows/.github/workflows/template_pull_request.yml@7a9993c3ebcc73857f3fc05b03014be6f7407230 # v20.9.0
    permissions:
      contents: read
    with:
      # optional: merge pull requests that carry the dev label into the dev branch (default: false)
      autodev: true
      # optional: AutoDev updates a status comment on the pull request (default: false)
      autodev-comments: true
      # optional: approve and auto-merge Dependabot pull requests (default: false)
      dependabot: true
      # optional: types of version update Dependabot may merge (default: patch,minor)
      dependabot-update-types: patch
      # optional: merge Dependabot pull requests with admin rights instead of waiting for auto-merge (default: false)
      dependabot-force: true
      # optional: fail a pull request without exactly one of the labels major, minor, patch (default: false)
      bump-label: true
    secrets:
      # optional: client id of the GitHub App for authentication
      client-id: ${{ <your-client-id> }}
      # optional: private key of the GitHub App
      private-key: ${{ <your-private-key> }}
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
    uses: Staffbase/gha-workflows/.github/workflows/template_release_guard.yml@7a9993c3ebcc73857f3fc05b03014be6f7407230 # v20.9.0
    permissions:
      contents: read
    with:
      # commit SHA of the build to validate
      build-sha: ${{ github.event.workflow_run.head_sha }}

  version:
    needs: release_guard
    if: needs.release_guard.outputs.publish == 'true'
    uses: Staffbase/gha-workflows/.github/workflows/template_release_version.yml@7a9993c3ebcc73857f3fc05b03014be6f7407230 # v20.9.0
    permissions:
      contents: read

  release:
    needs: [release_guard, version]
    if: needs.release_guard.outputs.publish == 'true'
    uses: Staffbase/gha-workflows/.github/workflows/template_release_drafter.yml@7a9993c3ebcc73857f3fc05b03014be6f7407230 # v20.9.0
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
    uses: Staffbase/gha-workflows/.github/workflows/template_release_drafter.yml@7a9993c3ebcc73857f3fc05b03014be6f7407230 # v20.9.0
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
    uses: Staffbase/gha-workflows/.github/workflows/template_release_version.yml@7a9993c3ebcc73857f3fc05b03014be6f7407230 # v20.9.0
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
    uses: Staffbase/gha-workflows/.github/workflows/template_secret_scan.yml@7a9993c3ebcc73857f3fc05b03014be6f7407230 # v20.9.0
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
    uses: Staffbase/gha-workflows/.github/workflows/template_security_rebuild.yml@7a9993c3ebcc73857f3fc05b03014be6f7407230 # v20.9.0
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
    uses: Staffbase/gha-workflows/.github/workflows/template_stale.yml@7a9993c3ebcc73857f3fc05b03014be6f7407230 # v20.9.0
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
    uses: Staffbase/gha-workflows/.github/workflows/template_techdocs_monorepo.yml@7a9993c3ebcc73857f3fc05b03014be6f7407230 # v20.9.0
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
    uses: Staffbase/gha-workflows/.github/workflows/template_techdocs.yml@7a9993c3ebcc73857f3fc05b03014be6f7407230 # v20.9.0
    permissions:
      contents: read
    with:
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
    uses: Staffbase/gha-workflows/.github/workflows/template_terraform_format.yml@7a9993c3ebcc73857f3fc05b03014be6f7407230 # v20.9.0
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
    uses: Staffbase/gha-workflows/.github/workflows/template_vulnerability_management.yml@7a9993c3ebcc73857f3fc05b03014be6f7407230 # v20.9.0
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

### Workflow

<details>
<summary>One workflow file for a repository that calls the CI, the CD and the Pull Request template.</summary>

What happens to a service with two clients, event by event:

| Event | CI | CD | Pull Request |
| --- | --- | --- | --- |
| pull request, a push to it | lint, test, scan; each client runs its `check-command` | | AutoDev, Dependabot, bump label |
| the label `clients` is set, and every push while it is on | lint, test, scan; every client is built and published as `<version in its sources>-<sha>` | | bump label |
| merge to `main` | lint, test, scan | images, release draft, every client built and published as `<version in its sources>-<sha>`, TechDocs | |
| push to `dev` | | images | |
| release published | | image retagged with the version; every client built with the version of the release, published, tagged, and the commits brought to `main` | |

The triggers are the union of what the templates need, and the `if` of each job keeps it to its own events: a label click or a closed pull request starts no CI, except the click that sets the label `clients`, which builds the clients, a push to `dev` and a release deliver without running CI again, and a merge to `main` delivers only after CI passed. `services` and `clients` are each written once and shared through a YAML anchor. `secrets: inherit` hands the organization's secrets to the templates, so the file names none of them.

```yml
name: Workflow

permissions: {}

on:
  pull_request:
    types: [opened, synchronize, reopened, labeled, unlabeled, closed]
  merge_group:
  push:
    branches:
      - main
      - dev
  release:
    types: [published]

jobs:
  ci:
    # code events only: a pull request, the merge queue, a push to main. Of the label events
    # only the one that sets the label clients: it builds the clients.
    if: >-
      github.event_name == 'merge_group' ||
      (github.event_name == 'push' && github.ref == 'refs/heads/main') ||
      (github.event_name == 'pull_request' &&
       (!contains(fromJSON('["labeled", "unlabeled", "closed"]'), github.event.action) ||
        (github.event.action == 'labeled' && github.event.label.name == 'clients')))
    uses: Staffbase/gha-workflows/.github/workflows/template_ci.yml@7a9993c3ebcc73857f3fc05b03014be6f7407230 # v20.9.0
    permissions:
      # write for the client builds; read without clients
      contents: write
      id-token: write
    secrets: inherit
    with:
      services: &services |
        - name: api
          path: services/api
          image: shop-api
        - name: worker
          path: services/worker
          image: shop-worker
      tools: mise
      lint: mise run lint
      test: mise run test
      sonar: true
      coverage: coverage.out
      # pull request: checked, and with the label clients built and published as <version>-<sha>
      clients: &clients |
        [
          {
            "name": "go",
            "working-directory": "sdk/go",
            "build-command": "mise run client:go",
            "check-command": "mise run client:go:check",
            "version-command": "yq '.info.version' ../../api/openapi.yaml; grep . VERSION"
          },
          {
            "name": "typescript",
            "working-directory": "sdk/typescript",
            "build-command": "mise run client:typescript",
            "check-command": "mise run client:typescript:check",
            "version-command": "yq '.info.version' ../../api/openapi.yaml; jq -r '.version' package.json",
            "ecosystem": "npm",
            "exclude": "sdk/typescript/node_modules"
          }
        ]

  cd:
    needs: ci
    # delivery events only; after a green CI, or without CI where it does not run
    if: >-
      !cancelled() && needs.ci.result != 'failure' &&
      contains(fromJSON('["push", "release"]'), github.event_name)
    uses: Staffbase/gha-workflows/.github/workflows/template_cd.yml@7a9993c3ebcc73857f3fc05b03014be6f7407230 # v20.9.0
    permissions:
      contents: write
      deployments: write
      id-token: write
      pull-requests: read
    secrets: inherit
    with:
      services: *services
      # main: built and published as <version>-<sha>. release: the version of the release
      clients: *clients
      docs: true

  pull-request:
    # pull request events and pushes; nothing to do for a release
    if: contains(fromJSON('["pull_request", "merge_group", "push"]'), github.event_name)
    uses: Staffbase/gha-workflows/.github/workflows/template_pull_request.yml@7a9993c3ebcc73857f3fc05b03014be6f7407230 # v20.9.0
    permissions:
      contents: read
    secrets: inherit
    with:
      autodev: true
      dependabot: true
      # the labels major, minor, patch decide the version of the next release
      bump-label: true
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
    uses: Staffbase/gha-workflows/.github/workflows/template_yaml.yml@7a9993c3ebcc73857f3fc05b03014be6f7407230 # v20.9.0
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
