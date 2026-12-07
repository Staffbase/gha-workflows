# AGENTS.md

## Overview

Collection of reusable GitHub Actions workflows (`on: workflow_call`) consumed by other Staffbase repos. No application code, no build system, no tests -- just YAML workflow definitions.

## Dev commands

```bash
# Lint all workflow YAML and shell scripts (the only CI checks)
yamllint .github/workflows/
git ls-files -z '*.sh' | xargs -0 -r shellcheck
```

No build, test, or typecheck steps exist. Keep workflow logic beyond a few lines in its own action repository (like `gitops-github-action`), called from the template, not inline.

## Critical conventions

### Action pinning (most common mistake)

All third-party actions MUST be pinned to **full commit SHA** with a version comment:

```yaml
# Correct
uses: actions/checkout@de0fac2e4500dabe0009e67214ff5f5447ce83dd # v6.0.2

# Wrong -- never use tag refs
uses: actions/checkout@v4
```

### Public repository

This repository is public. Do not reference internal tickets, Jira/Confluence links, internal repos or internal docs in code, comments, README or commit messages. The ticket key in the branch name and a ticket link at the top of the PR description are fine.

### Template naming

Reusable workflow files are prefixed `template_` (e.g., `template_gitops.yml`). Internal-only workflows (lint, release-drafter, CLA, versions) have no prefix.

### Self-referencing

Internal workflows reference this repo's own templates via `@main`, not pinned SHA:

```yaml
uses: Staffbase/gha-workflows/.github/workflows/template_yaml.yml@main
```

### GitHub App auth pattern

Many templates support dual auth -- a plain `token` secret or GitHub App credentials (`app_id` + `private_key`). The pattern uses:

```yaml
env:
  USING_APP_CREDENTIALS: ${{ secrets.app-id != '' && secrets.private-key != '' }}
```

### Runner images

- `ubuntu-slim` for lightweight jobs (default)
- `ubuntu-26.04` when specific OS tools are needed

### Permissions

Every workflow declares a minimal `permissions` block. Never use broad permissions.

## YAML style (`.yamllint`)

- 2-space indentation, `indent-sequences: true`
- No line-length limit
- `document-start: disable` (yq compatibility)
- Truthy values: only `true`, `false`, `on` allowed

## README documentation

Each template has a corresponding `<details>` example block in `README.md`. When you add or modify inputs on a template:

- Add the input to the `with:` block of the matching example in `README.md`.
- Use a **non-default** value so readers can see how to override the default.
- Prefix the line with a comment that states whether the input is optional and what the default is:

```yaml
with:
  # optional: choose strategy when merging (default: squash)
  strategy: rebase
```

- Do **not** manually update the SHA/version refs in the `uses:` lines -- those are managed automatically by `versions.yml`.

## Releases

- PR labels `patch` / `minor` / `major` control version bumps (default: `patch`)
- On release publish, `versions.yml` auto-updates all SHA+version refs in `README.md` and opens a PR -- do not update those manually
- Owned by `@Staffbase/workflow-enthusiasts`
