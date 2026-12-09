# CI and releases

This fork runs its own pipeline: it tracks upstream nightly, gates every change, and
publishes a multi-architecture image to GHCR.

## The gates

`.github/workflows/docker.yml` runs four jobs. The image build depends on all of them, so a
failing check means no image — not "an image with warnings".

| Job | Checks |
|---|---|
| **codeql** | CodeQL analysis for Go and JavaScript, SARIF uploaded to code scanning |
| **quality** | UI build and ESLint · `go vet` and `go test` · `golangci-lint` over new code only (against the upstream merge base) · `hadolint` on the Dockerfile · `actionlint` on the workflows |
| **security** | `govulncheck` (reachable Go vulnerabilities) · secret scan · OSV scanner including the OpenSSF **malicious-packages** dataset |
| **build** | Builds arm64 + amd64, boots the image and probes it, then pushes |

The smoke test inside **build** is worth knowing about: it starts the image with environment
variables only (no fixture files), asserts that the rendered configuration contains the
expected listen address, and confirms the service answers. It is what catches an image that
builds but cannot run.

## Image tags

Pushed to `ghcr.io/<repository>` for `linux/amd64` and `linux/arm64`:

| Tag | When |
|---|---|
| `latest` | Every push to `main` |
| `v<version>` | When the build derives an upstream release version |
| `<version>` | Same, without the `v` |
| `<version>-<short-sha>` | Immutable reference to that commit |

Pin deployments to the `<version>-<sha>` form if you want reproducibility; `latest` is a
moving target by design.

## Nightly upstream sync

`.github/workflows/sync-upstream.yml` runs at **04:00 UTC** (and on demand via
`workflow_dispatch`, which takes a base-branch input so the path can be exercised without
waiting a day).

It merges `gl-inet/glkvm-cloud:main` into the fork and opens a pull request rather than
pushing to `main`, because `main` is protected. The merge is `-X ours`: on conflict, the
fork's version of a file wins.

That is a deliberate trade and it has a cost worth stating plainly — **upstream edits inside
a file this fork has also changed will be discarded silently** at the next sync. Keep fork
changes narrow, and once an upstream PR lands, delete the local copy of those files from the
sync's "ours" side.

## Dependabot and scanning

| Source | Covers |
|---|---|
| Dependabot | Go modules, UI dependencies, GitHub Actions |
| CodeQL | Go and JavaScript, on push and pull request |
| OSV scanner | Go, npm, and malicious packages |
| Trivy | Container and filesystem vulnerability and misconfiguration scan |
| Secret scanning | Commits and pull requests |

`.trivyignore.yaml` is kept **empty** on purpose. The rule for adding an exception: read the
advisory, prove it cannot be reached or that no fixed version exists, write that reasoning
into the ignore file, and delete the entry when a patched version ships. Never extend an
expiry to make a gate go green.

Two advisories are presently closed as accepted risk rather than fixed, both UI-only
(`minimatch` 9.x reachable only through `@typescript-eslint` at development time). They were
dismissed with written reasons in code scanning; the durable fix is the ESLint 9 flat-config
migration, which is a separate piece of work.

## Releasing

1. Merge to `main` (through a PR — `main` requires one).
2. `docker.yml` runs; all four jobs green.
3. The image publishes with `latest` plus version tags.

Anything merged while a gate is red produces no image, so check the Actions tab rather than
assuming a merge means a build.

## Sending fixes upstream

Security and quality fixes are worth offering to `gl-inet/glkvm-cloud`. Practical notes from
doing it:

- Cut the branch from `upstream/main`, squash the fork's work into reviewable commits with
  real messages, and keep fork CI out of the diff.
- The fork's fine-grained token may read the upstream repository perfectly well and still
  return `Resource not accessible by personal access token` when creating the pull request;
  the classic token with `repo` scope creates it.
- Say in the PR body which changes alter behaviour (verification defaults, cookie flags,
  image user) so the maintainer can make that call deliberately.
