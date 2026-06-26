# Part 1 — The Immutable Artifact Pipeline

This part of the lab builds a software supply chain that FinCorp can trust and
audit. "Immutable" means: once an artifact (our Docker image) is built and
published, **nobody can change it or replace it** — not even by accident.

It runs in the primary region, **eu-west-1**. There are four controls, each
solving a specific risk.

---

## Control 1 — CodeArtifact as an upstream proxy for pip (PyPI)

**Risk it solves:** builds that pull packages straight from public PyPI are at the
mercy of the internet — a package can be deleted ("yanked"), PyPI can be down, or
a malicious version can appear. You also have no record of exactly what entered
your build.

**What we did:** created an AWS CodeArtifact domain with two repositories:

```
fincorp-domain
 ├── pypi-store     (external connection -> public:pypi)   <- the caching proxy
 └── fincorp-pypi   (upstream = pypi-store)                <- what the build uses
```

Every `pip install` in the build authenticates to `fincorp-pypi`. On a cache miss
it transparently fetches from PyPI **through** `pypi-store`, then caches the exact
version forever. After the first build, your dependencies live inside AWS — your
builds no longer depend on PyPI being up, and you have a complete audit trail of
what was pulled.

See: [modules/artifact-pipeline/codeartifact.tf](../terraform/modules/artifact-pipeline/codeartifact.tf)

How the build authenticates (from [buildspec.yml](../buildspec.yml)):

```bash
CODEARTIFACT_AUTH_TOKEN=$(aws codeartifact get-authorization-token \
  --domain "$CODEARTIFACT_DOMAIN" --domain-owner "$CODEARTIFACT_DOMAIN_OWNER" \
  --query authorizationToken --output text)
PIP_INDEX_URL="https://aws:${TOKEN}@${DOMAIN}-${OWNER}.d.codeartifact.${REGION}.amazonaws.com/pypi/${REPO}/simple/"
```

That `PIP_INDEX_URL` is passed into `docker build` as a build-arg, so the image's
dependencies are pulled through CodeArtifact too.

---

## Control 2 — ECR with Tag Immutability + Scan-on-Push

**Risk it solves:** if image tags are mutable, someone can push a *different*
image over an existing tag (e.g. overwrite `:v1.0` with backdoored code). Then
"the image we tested" and "the image in production" silently differ.

**What we did** (see [modules/artifact-pipeline/ecr.tf](../terraform/modules/artifact-pipeline/ecr.tf)):

```hcl
image_tag_mutability = "IMMUTABLE"   # a tag can be pushed exactly ONCE
image_scanning_configuration { scan_on_push = true }
```

- **Immutable tags:** we tag every image with the **git commit SHA**. Because the
  SHA is unique and the tag can't be overwritten, there is a permanent 1:1 link
  between source code and the running artifact. Trying to push the same tag twice
  is rejected by ECR.
- **Scan-on-push:** ECR runs its own vulnerability scan the instant an image
  arrives — a second line of defense behind the build-time Trivy gate.

---

## Control 3 — Fail the build on High/Critical vulnerabilities (the gate)

**Risk it solves:** shipping a container with known, fixable, severe CVEs.

**What we did:** in the `post_build` phase, **before** the image is ever pushed,
we scan it with [Trivy](https://trivy.dev):

```bash
trivy image --severity HIGH,CRITICAL --exit-code 1 --ignore-unfixed "$IMAGE"
```

`--exit-code 1` makes Trivy return a non-zero exit code if it finds **any** HIGH
or CRITICAL vulnerability. A non-zero exit from any buildspec command fails the
whole CodeBuild run, which fails the pipeline. **The `docker push` line never
runs**, so a vulnerable image never reaches ECR.

> **Why scan _before_ push, not rely only on ECR scan-on-push?**
> Tag immutability means that if we pushed first and scanned after, a vulnerable
> image would already be sitting in the registry under an immutable tag that can
> never be replaced. Scanning *before* push (fail-fast) keeps the registry clean.
> ECR scan-on-push is still enabled as defense-in-depth.

`--ignore-unfixed` means we don't fail on CVEs that have no available fix yet
(you can't patch what upstream hasn't fixed). Drop that flag for a stricter
policy.

---

## Control 4 — Tests + non-root, minimal runtime image

- **Unit tests run first** (`pytest`). A failing test stops the artifact from
  being built at all.
- The [Dockerfile](../app/Dockerfile) is **multi-stage** (build wheels, then a
  slim runtime), runs as a **non-root** user (`uid 10001`), and includes a
  `HEALTHCHECK`. Smaller image + non-root = smaller attack surface and fewer CVEs
  to trip the gate.

---

## End-to-end flow (now GitHub-triggered + auto-deploy)

1. **Source:** a `git push` to `main` triggers CodePipeline via the GitHub
   connection (AWS CodeConnections). No manual upload.
2. **Build (CodeBuild):** authenticate pip → CodeArtifact and Docker → ECR; run
   tests; build **two** images — the API (`app/`) and the dashboard
   (`frontend/`); **Trivy-scan both** (gate); push both immutable, SHA-tagged
   images to their ECR repos; emit a deploy bundle (`appspec.yml`,
   `docker-compose.yml`, `deploy/`, `images.env`).
3. **Deploy (CodeDeploy):** the EC2 instance pulls both images and runs
   `docker compose up` — `web` (nginx) serves the dashboard on :80 and proxies
   `/api` to the `api` container. The DB password + host come from SSM at deploy
   time.
4. ECR scans each image again on arrival (defense in depth).

> **Deployment compute:** see [04-deployment.md](04-deployment.md) for the EC2 +
> CodeDeploy + docker-compose details.

## How to prove it works (for the walkthrough)

- **Immutability:** try to push the same tag twice — ECR rejects it:
  ```bash
  docker push <repo>:<sha>   # second time => "tag already exists" / immutable error
  ```
- **Scan gate:** temporarily pin an old, vulnerable package in
  `app/requirements.txt`, run the pipeline, and watch the build go **red** at the
  Trivy step with the push skipped. Revert it and watch it go green.
- **CodeArtifact:** after a build, list what got cached:
  ```bash
  aws codeartifact list-packages --domain fincorp-domain --repository fincorp-pypi --region eu-west-1
  ```
