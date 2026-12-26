# Operations

## AgentCanvas MCP workspace binding

Every MCP tool call requires the absolute path of a workspace registered in
`$HOME/.openhands/workspaces.json` by default. Custom deployments can set
`OH_PERSISTENCE_DIR` in the broker process through operator-controlled
configuration; the bundled MCP configuration does not expand it from
conversation secrets. The registry includes registered projects within the
state's `agent-canvas/workspaces` directory.
The launcher rejects missing, unregistered,
parent and symlink paths. The Docker worker binds only that workspace.
This binding is not authenticated per conversation: the model can name any
registered workspace. Do not register workspaces that this agent must not access.

## 2026-12-06 tooling update

- [uv 0.13.11](https://github.com/astral-sh/uv/releases/tag/0.13.11),
  [0.13.12](https://github.com/astral-sh/uv/releases/tag/0.13.12), and
  [0.13.13](https://github.com/astral-sh/uv/releases/tag/0.13.13): adopt
  credential selection/redaction, archive extraction, and resolver fixes
  through the existing required version. Keep preview indexes and lockfile
  features disabled; no package-index migration or Pyodide build is needed.
  The managed Python refresh does not change the selected Python minor.
- [Harden-Runner v2.24.0](https://github.com/step-security/harden-runner/releases/tag/v2.24.0):
  adopt the network attribution, DNS, and cache-mode fixes without changing
  network policy or enabling the enterprise Secure Registry.
- [setup-uv v10.4.1](https://github.com/astral-sh/setup-uv/releases/tag/v10.4.1)
  and [v10.4.2](https://github.com/astral-sh/setup-uv/releases/tag/v10.4.2):
  adopt the checksum refresh and version-manifest mirror fix. Keep the current
  mirror policy and resolve the version from the project pin where configured.

- [Trivy 0.77.0](https://github.com/aquasecurity/trivy/compare/v0.76.2...v0.77.0):
  adopt containerd image export, Node lockfile parsing, and secret detection
  fixes through the binary update. Keep existing scanners, severities, and
  exception handling; the new crypto scanner is not enabled.
- [OpenHands SDK and tools 1.67.0](https://github.com/OpenHands/software-agent-sdk/releases/tag/v1.67.0):
  adopt the pause and condensation fixes for SDK conversations, URL-safe
  Fernet derivation, and fail-closed settings reads in server builds. Existing
  encrypted tokens retain the same key bytes. Keep the configured models and
  gateway metadata behavior; this update does not deploy the remote server.
- [Hypothesis 6.170.27–6.170.29](https://hypothesis.readthedocs.io/en/latest/changelog.html#v6-170-29):
  refresh the test lock for state-machine settings, standard-library path
  handling, and IP strategy typing fixes; no property definitions change.

## Release process

Set up the `production` environment with at least one required reviewer,
administrator bypass disabled, and exactly one deployment policy: tag
`v*` (no branch policies).

1. Check that `git ls-remote --exit-code --tags origin refs/tags/vX.Y.Z` returns
   status 2 (no matching tag), then merge the version update through a PR.
2. Wait for the main-branch publisher to pass all image gates and attest the
   candidate. Push an unsigned `vX.Y.Z` tag on the verified main commit.
3. After CI and installation smoke pass, approve the `production` deployment.
   Publication rechecks the policy and the exact digest, refuses an existing
   Release (including a draft), and never creates or moves the Git tag.
4. Install from that Git tag as before. The launcher needs a recent GitHub CLI
   (`gh`) and network access to verify the per-version Release metadata and
   resolve the immutable `prodeng-tools` digest. The development lock is not a
   fallback for tags that require versioned metadata.

Default-branch installs, exact tag checkouts awaiting publication, and
legacy releases can use the checked-in lock
when both assets are absent and the version tag either lacks the verifier
or has no public Release yet. Once a public Release exists for a tag
containing the verifier, both assets are required. An exact tag checkout
also requires the signed source commit to match its local HEAD. A partial upload,
malformed metadata, failed signature, or network error stops execution
rather than falling back. Neither path resolves a mutable `:latest` tag.

Run the plugin launcher's `prewarm` command with Docker, network access, and
a GitHub CLI that provides `gh attestation trusted-root`. It verifies the Release
assets and pulls the immutable digest. Later commands can verify the cached
signed assets with the cached GitHub trust roots and use the local image offline.
Keep `gh` installed. To fetch and verify fresh metadata, remove the version's
archive under `~/.cache/vibebb/verified-releases/VibeBB/production-engineering-agent/` and run `prewarm` online. A bad cache fails closed.

The release job publishes the immutable version tag and signed GitHub Release.
A separate protected job verifies the public metadata before moving `:latest`.
If verification or promotion fails, use **Re-run failed jobs** on that run
(or rerun **Verify published Release and promote latest** only). Approve its
`production` deployment if prompted. Do not rerun successful publication:
it refuses to modify the existing Release. A retry will not move `:latest`
back to an older tag once GitHub designates a newer Release as latest.

With a recent `gh` and a local checkout of the published tag, you can also
diagnose verification without changing GitHub or GHCR:

```bash
PYTHONPATH=plugins/prodeng/scripts python3 - <<'PY'
import subprocess
from pathlib import Path

from prodeng_release_image import IMAGE, resolve

metadata = resolve(Path("plugins/prodeng/.plugin/plugin.json"))
commit = subprocess.check_output(
    ["git", "rev-parse", "HEAD"], encoding="utf-8"
).strip()
if metadata.commit != commit:
    raise SystemExit("published metadata does not match the checked-out tag")
print(f"{IMAGE}@{metadata.digest}")
PY
```

Compare the printed digest with the candidate recorded by the release job.
If verification still fails or the digest differs, leave that Release
untouched and publish a fix on a new version tag.

For the complete guide map, see [Documentation](README.md). This page
retains the image, launcher, release, and troubleshooting procedures; the
new [Development](development.md) and [Commands](commands.md) guides cover
verification and user-facing entry points.

## 2026-11-14 dependency sweep (sdk 1.62.0, mcp 2.3.0, uv 0.13.8, hypothesis 6.170.15)

| Component | From -> to | Changelog review decision |
| --- | --- | --- |
| openhands-sdk / openhands-tools | `==1.59.0` -> `==1.62.0` | Adopted; see [SDK v1.62.0 evaluation](research/sdk-v1.62.0-feature-evaluation.md). |
| mcp | `>=1.29,<2` -> `>=2` (2.3.0) | Adopted (forced: SDK 1.62.0 requires fastmcp>=4, which pins mcp>=2); `mcp_server.py` migrated to the v2 constructor API. |
| uv | `==0.13.6` -> `==0.13.8` | Adopted. |
| ruff | `0.17.x` -> `0.17.5` (lock) | Adopted. |
| hypothesis | `6.170.13` -> `6.170.15` (lock) | Adopted — bug-fix releases only. |
| pydantic | -> `2.14.3` (lock) | Adopted. |
| trivy | `v0.76.1` -> `v0.76.2` | Adopted. |
| codeql-action | v4.39.1 -> v4.39.3 | Adopted. |
| harden-runner | v2.22.3 -> v2.22.4 | Adopted. |
| docker/login-action | v4.7.0 -> v4.8.0 | Adopted. |
| zizmor | `1.31.1` -> `1.32.0` | Adopted (workflow + lint_workflows_local.sh wheel/sha256). |

Deferrals: mcp entry removed (adopted); Python 3.15 default remains.

## 2026-10-29 dependency sweep (sdk 1.59.0, uv 0.13.6, hypothesis 6.170.13)

| Component | From -> to | Changelog review decision |
| --- | --- | --- |
| openhands-sdk / openhands-tools | `==1.55.1` -> `==1.59.0` | Adopted; see [SDK v1.59.0 evaluation](research/sdk-v1.59.0-feature-evaluation.md). |
| uv | `==0.13.1` -> `==0.13.6` | Adopted. |
| pytest | `9.1.1` -> `9.2.0` (lock) | Adopted. |
| ruff | `0.17.0` -> `0.17.3` (lock) | Adopted. |
| hypothesis | `6.170.1` -> `6.170.13` (lock) | Adopted — hypothesis health-check and shrink-loop fixes only. |
| trivy | `v0.76.0` -> `v0.76.1` | Adopted. |
| codeql-action | v4.39.0 -> v4.39.1 | Adopted. |
| harden-runner | v2.22.1 -> v2.22.3 | Adopted. |
| setup-uv | v10.3.0 -> v10.3.3 | Adopted. |
| docker/login-action | v4.6.0 -> v4.7.0 | Adopted. |
| `debian:13-slim` base | digest re-pinned | Adopted. |

Deferrals unchanged (mcp 2.x, Python 3.15 default); mcp reason refreshed to cite SDK 1.59.0.

## 2026-10-18 dependency sweep (sdk 1.55.1, uv 0.13.1, pillow 13.0.0, hypothesis 6.170.1)

| Component | From -> to | Changelog review decision |
| --- | --- | --- |
| openhands-sdk / openhands-tools | `==1.54.0` -> `==1.55.1` | Adopted; see [SDK v1.55.1 evaluation](research/sdk-v1.55.1-feature-evaluation.md). |
| uv | `==0.13.0` -> `==0.13.1` | Adopted. |
| zizmor | `1.30.1` -> `1.31.1` | Adopted. |
| trivy | `v0.75.0` -> `v0.76.0` | Adopted. |
| codeql-action | v4.38.3 -> v4.39.0 | Adopted. |
| pillow | 12.x -> 13.0.0 (lock) | Adopted — render.py uses only Image/ImageDraw/ImageFont (no 13.0 breaking APIs). |
| hypothesis | -> 6.170.1 (lock) | Adopted. |

Deferrals unchanged (mcp 2.x, Python 3.15 default); reasons refreshed.

## 2026-10-12 dependency sweep (sdk 1.54.0, uv 0.14.0)

| Component | From -> to | Changelog review decision |
| --- | --- | --- |
| openhands-sdk / openhands-tools | 1.53.0 -> 1.54.0 | See `docs/research/sdk-v1.54.0-feature-evaluation.md`. |
| uv | 0.12.23 -> 0.13.0 | Breaking-change review in the same document; `[tool.uv] required-version` and Dockerfile ARG updated. |
| hypothesis | 6.168.5 -> 6.169.0 | Lock refresh picks the newest release; property-based test surface unchanged. |
| python-version (all surfaces) | deferred | 3.15 blocked solely by `openhands-sdk->litellm->fastuuid 0.14.0` (sdist-only, bundled PyO3 fails to build on 3.15; pydantic-core 2.50.1 already ships cp315 wheels). Wildcard deferral `python-version/*`, review_by 2027-01-08. |

## Authoring, renders, and records

The source of truth is the contract. Use `prodeng author` to validate it,
run gates, write projections and reports, and derive sibling requests.
Rendering is opt-in in the CLI (`--render`) and can also be run separately
with `prodeng render`; MCP authoring renders by default. Inspect each PNG
before handoff and record a vision review for every image. Generated files
are not manually edited.

Important choices, stage impressions, and image reviews are appended through
the record tools to `observations/prodeng/`. The Stop hook enforces the
configured record policy; `prodeng record status` reports counts and the
last Stop-hook result. For exact schemas and limits, see
[Records and vision](records-and-vision.md).

## SBOM attestations

`publish-prodeng-images.yml` generates and attests a package-level SPDX-2.3
SBOM for the published tools digest and uploads the full Syft SBOM as a 90-day
workflow-run artifact. The lock records the returned `sbom_attestation` URL,
which `locked-image-check.yml` verifies when
present; an absent URL warns and continues.
The attested SBOM omits file entries and relationships involving files to
stay below the 16 MiB limit.

## Launcher-side verification

`PRODENG_VERIFY_ATTESTATION` accepts `auto` (the default), `require`, or
`off`. Before pulling a lock-provided image, and on every `prewarm`, the
launcher uses `gh attestation verify` with the lock entry and publisher
workflow. `auto` prints one note and skips for an image override, missing
attestation, missing `gh`, or failed `gh auth status`; once verification
starts, failure or timeout prevents the pull. `require` makes skip conditions
errors, while `off` never verifies. Ordinary invocations do not re-verify a
locally present image, and `--warn` doctor paths never verify.

## Local development

Use Python 3.14+ and uv 0.14.0:

```bash
uv sync --all-groups
uv run python -m prodeng validate examples/smart-kettle/smart-kettle.prodeng.json
uv run python -m prodeng author examples/smart-kettle/smart-kettle.prodeng.json
uv run python -m prodeng requests examples/smart-kettle/smart-kettle.prodeng.json
```

An author run validates the contract, evaluates gates, writes projections,
and emits reports. Exit `0` is success/pass, `1` is a fail/unknown verdict
or runtime failure, and `2` is invalid input/usage. `gates --json` provides
machine-readable checks. `sample --lot N --aql X --level II` resolves a
single-sampling plan.

Run verification before a change is submitted:

```bash
uv run ruff check .
uv run ruff format --check .
uv run pyright
uv run pytest -q
uv run python scripts/verify_all.py --stage fast
uv run python scripts/verify_docs.py
uv run --group sdk-check python scripts/check_plugin_load.py
```

`verify_all.py --list` dumps each stage's commands as JSON; `--group`
(`lint`, `unit`, `docker`), `--match <substr>`, and `--shard K/N` select a
subset of a stage for a faster local check — CI uses the same flags for its
matrix legs, so a local partial run reproduces a failing check exactly. Run
the full `fast` stage before submitting.

Local `prodeng-tools` builds can reuse the CI-warmed registry buildcache; it
is a public `buildcache` tag, so no GHCR login is needed:

```bash
docker buildx build --load \
  -f docker/prodeng-tools.Dockerfile -t prodeng-tools:local \
  --cache-from type=registry,ref=ghcr.io/vibebb/prodeng-tools:buildcache \
  .
```

Workflow changes are checked by the repository's actionlint and zizmor
workflow. The required image lock is validated before the locked smoke run;
when an attestation URL is present, the check verifies it against the publish
workflow before pulling the image. Existing locks without attestation metadata
emit a warning and remain compatible.

## Plugin and tools image

The OpenHands launcher and `scripts/run_in_locked_image.py` use Docker only.
The published image is `ghcr.io/vibebb/prodeng-tools`; its digest is
recorded by `publish-prodeng-images.yml` after publication. Do not create a
placeholder lock. Before a real lock exists, the plugin launcher prints
`prodeng tools image not yet published/locked` and refuses execution rather
than falling back to host Python. `doctor --warn` is the exception for
session startup: it reports a warning and returns zero.

Older digest-locked images may not include Pillow. In that case doctor reports
Pillow as missing, authoring requests with rendering enabled continue with
`render_skipped`, and explicit render commands fail with a clear error.
Rendering becomes available after an image containing Pillow is published and
the digest lock is updated.

Build/check the image after an authoritative digest is available:

```bash
python scripts/print_locked_image.py --entry prodeng_tools
python scripts/pull_locked_image.py --entry prodeng_tools
python scripts/run_in_locked_image.py -- python scripts/e2e_authoring.py \
  --contract examples/smart-kettle/smart-kettle.prodeng.json \
  --out examples/smart-kettle/out/smart-kettle
```

Image lock changes must be produced by the publish workflow or its
`update_image_digest_lock.py` helper using an actual registry digest. The
publish workflow creates a GitHub artifact attestation for the tools image and
records its URL in both lock entries; the locked-image workflow verifies that
provenance when available. The
base image digest and uv version belong in
`docker/prodeng-tools.Dockerfile`; CI action references remain SHA-pinned.

## Container hardening

Three layers were adopted after a comparative evaluation of Lynis,
`docker build --check`, Trivy, Grype, Dockle, and hadolint:

- **Dockerfile lint** (`dockerfile-lint` job in `ci.yml`): hadolint
  v2.15.1 via `hadolint-action` v3.5.0 plus `docker build --check`
  (BuildKit built-in). `.hadolint.yaml` allows only docker.io and
  ghcr.io registries and waives DL3008 (exact deb pins rot when archives
  drop them; downloaded tools are already version+sha256 pinned).
- **Image scan on publish** (`publish-prodeng-images.yml`): Trivy v0.75.0
  via `trivy-action` v0.36.0 scans the pushed digest for
  CRITICAL/HIGH fixable vulnerabilities, secrets, and misconfiguration,
  gated (`exit-code 1`), with SARIF uploaded to code scanning
  (`category: trivy-prodeng-tools`) and a full JSON report as an artifact.
  The action is SHA-pinned and `version:` is explicit — the March 2026
  Trivy supply-chain compromise made both non-negotiable.
- **Weekly audit** (`container-audit.yml`, Mondays 03:17 UTC, also on
  pushes to its inputs): resolves the `prodeng_tools` entry of
  `docker/image-digests.json` explicitly (no positional key selection),
  pulls it with retry, re-scans with a fresh vulnerability DB (new CVEs
  against the frozen image) backed by a shared weekly Trivy DB cache,
  runs the Docker CIS compliance report with one content-keyed retry,
  runs an informational in-image Lynis 3.1.7
  audit, aggregates `container-hardening.json` via
  `scripts/container_hardening_report.py` (artifact), and
  edits/creates a "Container hardening report" issue. The issue closes
  automatically when fixable HIGH/CRITICAL findings reach zero. CIS
  failures whose IDs are documented deferrals render as accepted policy
  deviations in the issue body. The
  Lynis Hardening Index is recorded as a trend metric only — its
  denominator shifts with container-skipped tests, so it never gates.

Lynis-advice follow-ups adopted alongside siblings: the weekly audit
mounts `docker/lynis-container.prf` (`--profile`), a skip-test list of
container-inapplicable checks so the index and suggestions reflect
image-controlled state; `UMASK 027` is appended to `/etc/login.defs`
(AUTH-9328) and the audit step `chmod 644`s Lynis outputs so the
runner-side grep can read them; `prodeng_launcher.py` docker argv gains
`--cap-drop ALL` and `--security-opt no-new-privileges` beside
`--network none` and `--user`; and `libpcre2-8-0` is upgraded in-build
via `apt-get install --only-upgrade` because the pinned base digest
keeps shipping the deb Trivy flags (CVE-2026-103111).

Not adopted, with reasons: `lynis audit dockerfile` (~6 greps, frozen
since 2018, subset of hadolint, hardening index always 1);
Dockle (v0.4.15 stale; its CIS-derived checks are covered by Trivy's
`--compliance docker-cis` report); Grype (equivalent for the SBOM path,
kept as fallback); checkov (redundant third linter); `cisofy/lynis`
Docker image (does not exist — Lynis runs from a pinned git clone);
non-root USER enforcement and HEALTHCHECK enforcement (CI tools images —
deferred policy decisions).

Changelog evaluation for the adopted pins is in the introducing PR.
Suppressions: `.hadolint.yaml` waivers above; `.trivyignore` holds
time-boxed finding IDs — entries must carry an `exp:` date and a
rationale line here when added.

The uv-managed CPython's bundled `pip` payload (vendored urllib3,
msgpack, setuptools — never invoked; dependencies install via `uv` and
the shipped venv is pip-less) is stripped in the `uv python install`
layer, so the publish gate stays clean without `.trivyignore` waivers.

### CIS baseline

The Trivy CIS compliance scan reports `DS-0002` (image runs as root) and
`DS-0026` (no `HEALTHCHECK`) on every tools image. Both are waived with
`exp:` entries in `.trivyignore`: these are CI build/tool containers, not
deployed services — workflows that need a non-root UID already run the
image with `docker run --user`, and batch tooling has no health endpoint
to probe. The waivers renew or get re-fixed by Dockerfile changes when
they lapse.

## Sibling interchange

Run `prodeng import <contract> --from <kind> <file>` on the actual source
artifact. The importer stores SHA-256 provenance; gate evaluation rechecks
the file relative to the contract directory. If an import is missing or
stale, reacquire/reimport the approved source rather than hand-editing the
digest.

After authoring, `prodeng requests <contract>` writes
`<stem>.prodeng-request.json`. The owning sibling supplies
`<stem>.prodeng-response.json`; use `prodeng liaison <directory>` to
reconcile. An answered response is not itself a gate pass and a missing
response remains open.

## Product safety and inspection

Critical safety/regulatory characteristics require full inspection.
Sampling plans for allowed major/minor characteristics use the approved
ISO 2859-1/JIS Z 9015-1 level and AQL. Exact mains hipot, dielectric,
ground-bond, and other certification test values come from the applicable
standard and product certification procedure, not this tool. Workmanship
criteria and rework remain controlled process/product inputs.

## Dependency updates and releases

`scripts/check_dependency_updates.py` compares direct/transitive Python
dependencies, uv, Python, pinned actions, workflow tools, Docker base
surfaces, direct-download pins inside workflows (GitHub release tarballs
such as actionlint, sha256-verified PyPI wheels such as zizmor, and
`version:` tool inputs on aquasecurity actions), and workflow
`git clone --branch` pins (e.g. the pinned Lynis
checkout in `container-audit.yml`, compared against the upstream
repository's latest semver tag). The Python surface covers every workflow's
`python-version:` inputs and quoted `"3.x"` pins, the `.python-version`
dotfile, and the Dockerfiles' `uv python install`/`uv venv
--python`/`python3.x` pins. It performs external version queries;
inspect the generated candidate report and review upstream changelogs
before updating. Deferred
updates require a rationale and review date in
`scripts/dependency_update_deferrals.json`. A failed external query is counted
as unknown in the JSON report, and the scheduled issue remains open until
unknown and outdated counts are both zero.

Release tags must match the Python package and plugin version. Build and
publish the tools image only through the locked workflow; the workflow
records the returned digest and image-tool metadata. The release workflow
publishes the package/plugin release after verification.

## Troubleshooting

- **Missing tools image lock:** do not add a fake lock or run Python on the
  host through the plugin. Wait for the publish workflow to produce the
  real image digest.
- **Docker unavailable:** CLI/plugin execution through the launcher is
  blocked. Use the local development CLI only for repository development,
  not as an OpenHands plugin fallback.
- **Unknown gate:** identify the missing source measurement, cycle time,
  circuit import, open question, or AQL plan; obtain evidence from the
  responsible owner and rerun.
- **Stale import:** reimport the original source; never edit SHA-256
  provenance manually.
- **Unsafe proposed limit:** stop and request the product certification or
  process owner’s approved value and revision.

## CI runner network auditing

CI and image-publishing jobs use `step-security/harden-runner` in audit-only
mode. It observes network egress without blocking requests; per-run insights
are available in the GitHub Actions job summary.

## Repository settings prerequisites

These properties are enforced by repository settings, not workflow YAML;
they are recorded here so they survive repository migrations.

SPDX generation prefers the GHCR registry source, writes temporary data under
the runner's temporary directory, and disables file metadata. The publisher
removes file entries and relationships involving files to produce the
package-level SPDX-2.3 SBOM. A guard reports disk space and the attested SBOM
size after transformation and fails above 16 MiB; the full Syft SBOM is
uploaded as a 90-day workflow-run artifact.

## Python canary promotion policy

The `3.15` canary leg in `ci.yml` is advisory: step-level
`continue-on-error` converts its failure into a `::warning::` signal so a
forward-incompatible interpreter never blocks the gate chain. Promote it
to a required matrix leg only when all of these hold:

1. The interpreter is a stable release — release candidates and earlier
   pre-releases stay advisory.
2. Every required dependency publishes wheels carrying the new ABI tag.
   The blockers seen so far are `cadquery-ocp-novtk` (no `cp315` wheels)
   and PyO3-based transitive pins such as `fastuuid` via the OpenHands
   SDK. The leg detects the landing itself: it goes green once wheels
   exist.
3. Three consecutive green runs on main — weekly or push-triggered runs
   with no canary `::warning::` in their logs.

Promotion moves `3.15` into the required version list and drops the
`continue-on-error`/`::warning::` reporting step; record the adoption in
`docs/dependency-updates.md` where that file exists, otherwise in this
section. A regression after promotion is handled like any main CI
failure — the leg does not silently revert to advisory.

## Settings-level posture (recorded decisions)

Configure the following in repository Settings rather than in workflows:


- 2026-11-21: Dependency sweep. sdk/tools `==1.62.0` -> `==1.63.1`, uv `==0.13.8`
  -> `==0.13.9`, harden-runner v2.23.0, setup-uv v10.4.0, codeql-action
  v4.39.4, dependency-review-action v5.0.1, scorecard-action v2.6.0, hypothesis 6.170.17.
  Full changelog review:
  [SDK v1.63.1 feature evaluation](research/sdk-v1.63.1-feature-evaluation.md).

## Dependency update sweep procedure

When sweeping dependencies to latest releases:

1. Refresh `EXPECTED` hashes from the repo's actual canonical files
   (`sha256sum`); never copy a value from another repo.
2. Regenerate every lockfile (`uv.lock` plus language-specific locks).
3. Grep the whole repo for the previous version literals to catch a
   second hardcoded copy outside the checker's covered files.
4. Verify heavyweight pins end-to-end (download the artifact and run it);
   "latest" is not always adoptable.
5. Newly fixable Debian CVEs can land between PR CI and the publish
   gate; done means post-merge publish and CI runs are green.

- 2026-10-29: Added a `pull_request`
  dry-run rehearsal to `publish-prodeng-images.yml` and
  `scripts/trivy_gate_triage.py`.
- 2026-10-29: Added `scripts/lint_workflows_local.sh`, which runs
  the same pinned actionlint + zizmor checks as workflow-lint.yml locally
  before pushing workflow edits.

- 2026-11-14: Added `jsonschema>=4` as a runtime dependency.
  `src/prodeng/mcp_server.py` uses `Draft202012Validator` to restore the
  mcp 1.x request-layer inputSchema validation that mcp 2.x dropped —
  `call_tool` validates `arguments` against the tool's `input_schema`
  and returns an `Input validation error` `CallToolResult` on failure.
  The checker covers it as a direct PyPI dependency; no checker change
  needed.

- 2026-11-29: Dependency sweep. sdk/tools `==1.63.1` -> `==1.64.1`, uv `==0.13.9`
  -> `==0.13.10`, zizmor `1.32.0` -> `1.33.1`, codeql-action v4.39.5,
  anchore/sbom-action v0.24.4 where used. Repo-specific updates: hypothesis 6.170.17 -> 6.170.24; packaging 26.3 -> 26.4.
  Full changelog review:
  [SDK v1.64.1 feature evaluation](research/sdk-v1.64.1-feature-evaluation.md).

- 2026-11-30: Dependency sweep. sdk/tools `==1.64.1` -> `==1.65.0`;
  Python lockfiles regenerated with current compatible transitive versions.
  Repo-specific update: hypothesis 6.170.24 -> 6.170.26.
  Full changelog review:
  [SDK v1.65.0 feature evaluation](research/sdk-v1.65.0-feature-evaluation.md).

- 2026-12-10: Dependency sweep. sdk/tools `==1.66.0` -> `==1.67.0`,
  codeql-action v4.39.5 -> v4.39.6; Python lockfiles regenerated without a
  broad transitive upgrade. Repo-specific update: hypothesis 6.170.29 -> 6.170.35.
  Full changelog review:
  [SDK v1.67.0 feature evaluation](research/sdk-v1.67.0-feature-evaluation.md).

- 2026-12-26: Dependency sweep. mcp `2.3.0` -> `2.4.1`, harden-runner `v2.24.0` -> `v2.24.1`, and Python lockfiles were regenerated with uv 0.14.0, including checker-visible transitive maintenance updates. Heavyweight external artifacts were downloaded and hash-verified before pinning. The dependency checker reports zero non-deferred outdated rows after the sweep. Full changelog review: [dependency sweep 2026-12-26](research/dependency-sweep-2026-12-26.md).
  Repo-specific updates: hypothesis `6.177.1` -> `6.179.0`.

- 2026-12-18: Dependency sweep. sdk/tools `==1.67.0` -> `==1.73.1`,
  uv `==0.13.13` -> `==0.14.0`, pytest-xdist `3.8.0` -> `3.9.0`,
  ruff `0.17.6` -> `0.17.8`, and codeql-action v4.39.6 -> v4.39.7.
  Python lockfiles were regenerated with uv 0.14.0, including checker-visible
  transitive maintenance updates.
  The dependency checkers now parse uv dry-run update lines from stderr as well
  as stdout because uv 0.14.0 emits those lines on stderr; this keeps the
  transitive-drift surface exhaustive.
  Full shared changelog review:
  [SDK v1.73.1 feature evaluation](research/sdk-v1.73.1-feature-evaluation.md).
  Repo-specific update: hypothesis `6.170.35` -> `6.177.1`. The complete
  v6.170.36-v6.177.1 release notes were reviewed. Adopted implicitly are
  lower per-case overhead, deterministic derandomize fixes, shrinking and
  strategy correctness fixes, stabilized observability defaults, and numerous
  HypoFuzz reliability improvements. The merged HypoFuzz extra/dashboard,
  `hypothesis.lowlevel`, and custom observability callbacks are available but
  not adopted: current tests use ordinary pytest/Hypothesis properties and do
  not need fuzz-worker or low-level sizing control. No test API migration is
  required.

2026-12-18 publish-cache hardening: the tools-image publish build now passes a
per-run `SECURITY_UPDATE_CACHE_BUSTER` build argument and the Dockerfile uses it
in the final apt security-refresh layer. This preserves cache reuse for heavy
toolchain/dependency layers while preventing a stale cached apt layer from
hiding security fixes that were published after the pinned base digest. Local
builds keep the deterministic `local` default.
