# Security Policy

## Supported Versions

The security policy covers `:latest` and tagged releases. Fixes ship in newer images.

## Reporting a Vulnerability

Report vulnerabilities privately through [GitHub Security Advisories](https://github.com/patbaumgartner/distroless-buildpack-builder/security/advisories/new) or email the maintainer. Include the affected image tag or digest, the impact, and steps to reproduce the issue.

| Stage | Target |
|-------|--------|
| Acknowledgement | 48 hours |
| Initial assessment | 5 business days |
| Fix or mitigation | 14 days (critical) / 30 days (others) |
| Public disclosure | Coordinated with reporter |

## Automated Scanning

| Tool | Scope | Frequency |
|------|-------|-----------|
| **Trivy** | High and critical findings in the repository and both stack images | Pushes to `main`, pull requests, and weekly |
| **Hadolint** | Dockerfile best practices | Pushes to `main`, pull requests, and weekly |
| **Quality Gates** | Shell scripts, workflows, Markdown, language samples | Pushes to `main` and pull requests |
| **OSSF Scorecard** | Supply-chain security | Pushes to `main` and weekly |

Trivy and Hadolint findings are advisory. CI uploads SARIF reports to the [Security tab](https://github.com/patbaumgartner/distroless-buildpack-builder/security/code-scanning).

## Image Supply Chain

The run image starts as UID 1002 and GID 1000. It ships without a shell or package manager and includes the C++ runtime and Ubuntu shared libraries used by the buildpacks.

Trivy’s run-image scan uses the package metadata available in the distroless image. The Ubuntu libraries copied into the run image lack corresponding Ubuntu package metadata there, which limits that scan’s coverage.

The Dockerfiles pin base images by digest. CI attests the published stack image digests and uploads separate Syft SBOMs. Stack builds disable Buildx’s attached SBOM and provenance manifests because pack can mistake them for platform manifests.
