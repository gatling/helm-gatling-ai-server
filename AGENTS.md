# Working in this repository

The Helm chart `gatling-ai-server`, at the repository root: it deploys Gatling AI Server, the MCP server customers
self-host to convert JMeter plans to Gatling, to any Kubernetes cluster. Its design is recorded in the vault task
"Package gatling-ai-server as a Helm chart (2026-11-19)" of `gatling/gatling-agent-vault`; the server's own code and
settings live in `gatling/gatling-agent-poc` (`gatling-mcp-quarkus/application/gatling-ai-server`, whose
`src/main/docker/README.md` lists every customer setting). Verify a setting's name there before using it.

`samples/EcommApp.zip` is a JMeter plan for a first conversion; `.helmignore` keeps it, `.github/`, this file and
`CHANGELOG.md` out of the chart package.

## Check a change

Run from the repository root, with Helm 3.8 or later (Helm 4 included) and Docker. A change is checked when every
command exits 0 and kubeconform reports `Invalid: 0, Errors: 0` for every variant:

```bash
REQ="--set server.publicBaseUrl=https://gatling-ai.example.com --set server.model.baseUrl=https://api.example.com/v1/ --set server.model.name=example-model --set secret.name=gatling-ai-server"
helm lint . && helm lint --strict . $REQ
for variant in "" "--set ingress.enabled=true" "--set persistence.enabled=false"; do
  helm template gatling-ai-server . $REQ $variant \
    | docker run --rm -i ghcr.io/yannh/kubeconform:v0.8.0 -strict -summary -kubernetes-version 1.33.0 -
done
helm package . --destination "$(mktemp -d)"
```

Run it in Bash (zsh does not split `$REQ`). CI's `build` job (`.github/workflows/build.yml`) runs the same checks on
Kubernetes 1.33.0 to 1.37.0, on every pull request and on `main`. A change to `templates/NOTES.txt` is read with
`helm install gatling-ai-server . $REQ --dry-run=client`.

## Conventions

- Commit subjects are conventional, `type: summary` (`feat: add the ingress timeout example`), with no scope.
- Every user-visible change adds one bullet to `CHANGELOG.md`, which holds `No changes` between releases. Its bullets
  become the next GitHub release's notes.
- Pull request bodies follow the template of gatling-agent-poc's `pr` skill: the vault task line (`Closes:` or
  `Task:`), then Merge Danger, TL;DR, Why, Sketch, Evidence.
- Dependabot's pull requests are squashed and merged by the `Auto Merge` workflow once their `Build` passes.
- `main` requires signed commits: the `Release` workflow makes its commits through GitHub's API, which signs them
  (`.github/scripts/commit-via-api.sh`), never with `git push`.
- `values.yaml` has a comment above every key, and the README's values table lists every value.
- Every action of a workflow is pinned to a commit SHA, its version in a trailing comment.

## Release

A person runs the `Release` workflow (`.github/workflows/release.yaml`) by hand on `main`, choosing the bump (semver:
`patch`, `minor`, `major`, or their `-milestone` variants). It commits the next version into `Chart.yaml`, tags
it `v<version>`, uploads `gatling-ai-server-<version>.tgz` to the bucket behind `https://helm.gatling.io`, merges it
into the existing `index.yaml` (which lists `enterprise-locations-packages` too), then, for a production release,
publishes a GitHub release whose notes are `CHANGELOG.md` and resets that file. The landing page of
`helm.gatling.io` belongs to `gatling/helm-control-plane`. The workflow needs the `dev` and `production` environments
with the `SE_HELM_*` variables, `CLOUDFRONT_INVALIDATION_DOCUMENT` and the `GATLING_CI_TOKEN` secret, as
`helm-control-plane` has them, and an AWS role that trusts this repository.

The first release is a `minor` bump with no milestone before it: with no `v*` tag, the version-bump action starts
from 0.0.0, so `minor` gives 0.1.0, the version `Chart.yaml` holds, where the default `patch` would give 0.0.1.

`appVersion` names the server release the chart targets; the image tag defaults to `latest`.

## Invariants

Every change keeps these; a pull request that must change one says so in its Merge Danger:

- One replica with the `Recreate` strategy: two pods never run on the server's in-memory state and SQLite file.
- No secret value in the values: the model API key and the request state key come from a Secret the customer
  creates, by `secretKeyRef`.
- The readiness probe on `/q/health/ready` (the startup probe too), and no liveness probe.
- The restricted security context: user 1001, group 0, `runAsNonRoot`, `RuntimeDefault` seccomp, no privilege
  escalation, every capability dropped, a read-only root filesystem with `/tmp` an emptyDir.
- The ingress timeout note: the README, `values.yaml` and `NOTES.txt` say that whatever serves the server keeps a
  request open for at least 630 seconds (60 seconds above `GATLING_SERVER_SYNC_TIMEOUT`).
