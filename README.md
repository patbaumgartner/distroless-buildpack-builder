# distroless-buildpack-builder

[![Build and Push](https://github.com/patbaumgartner/distroless-buildpack-builder/actions/workflows/build-and-push.yml/badge.svg)](https://github.com/patbaumgartner/distroless-buildpack-builder/actions/workflows/build-and-push.yml)
[![Integration Tests](https://github.com/patbaumgartner/distroless-buildpack-builder/actions/workflows/test.yml/badge.svg)](https://github.com/patbaumgartner/distroless-buildpack-builder/actions/workflows/test.yml)
[![Quality Gates](https://github.com/patbaumgartner/distroless-buildpack-builder/actions/workflows/quality-gates.yml/badge.svg)](https://github.com/patbaumgartner/distroless-buildpack-builder/actions/workflows/quality-gates.yml)
[![Security Scan](https://github.com/patbaumgartner/distroless-buildpack-builder/actions/workflows/security-scan.yml/badge.svg)](https://github.com/patbaumgartner/distroless-buildpack-builder/actions/workflows/security-scan.yml)

Build application images from source with [Cloud Native Buildpacks](https://buildpacks.io). [Paketo Buildpacks](https://paketo.io) build the application on Ubuntu, and the resulting image runs on [Google Distroless](https://github.com/GoogleContainerTools/distroless).

| Component | Base image | Purpose |
|-----------|-----------|---------|
| **Build stack** | `ubuntu:24.04` | Compiles the application |
| **Run stack** | `gcr.io/distroless/cc-debian13:nonroot` | Runs the application as UID 1002 |
| **Builder** | CNB lifecycle + Paketo Buildpacks | Detects and packages the application |

For a Java-only builder with a smaller run image, see [Java Tiny](https://github.com/patbaumgartner/distroless-buildpack-builder-java-tiny).

## Included Buildpacks

| Application | Buildpack |
|----------|-----------|
| Java / Spring Boot | `paketo-buildpacks/java` |
| Java Native Image (GraalVM) | `paketo-buildpacks/java-native-image` |
| Go | `paketo-buildpacks/go` |
| Node.js | `paketo-buildpacks/nodejs` |
| Python | `paketo-buildpacks/python` |
| Ruby | `paketo-buildpacks/ruby` |
| PHP | `paketo-buildpacks/php` |
| .NET Core | `paketo-buildpacks/dotnet-core` |
| Static sites (Nginx) | `paketo-buildpacks/web-servers` |
| Procfile | `paketo-buildpacks/procfile` |

## Quick Start

Install [Docker](https://docs.docker.com/get-docker/) and the [pack CLI](https://buildpacks.io/docs/tools/pack/).

```bash
pack build my-app \
  --builder ghcr.io/patbaumgartner/distroless-buildpack-builder:latest \
  --path ./my-app
```

### Set as default builder

```bash
pack config default-builder ghcr.io/patbaumgartner/distroless-buildpack-builder:latest
pack build my-app
```

### Spring Boot with Maven

Set the builder in `pom.xml`.

```xml
<plugin>
  <groupId>org.springframework.boot</groupId>
  <artifactId>spring-boot-maven-plugin</artifactId>
  <configuration>
    <image>
      <builder>ghcr.io/patbaumgartner/distroless-buildpack-builder:latest</builder>
      <pullPolicy>IF_NOT_PRESENT</pullPolicy>
    </image>
  </configuration>
</plugin>
```

Build the image with Maven.

```bash
mvn spring-boot:build-image

# or override the builder without changing pom.xml:
mvn spring-boot:build-image \
  -Dspring-boot.build-image.builder=ghcr.io/patbaumgartner/distroless-buildpack-builder:latest
```

## Images

Pushes to `main` and the daily build publish `:latest` on GHCR. A version tag such as `v1.2.3`
publishes the builder and both stacks under that tag, then creates a GitHub Release. Pull requests
build and test locally on GitHub runners. Both stack images publish for Linux amd64 and arm64. The
published builder and application integration tests use Linux amd64.

| Image | GHCR path |
|-------|-----------|
| Builder | `ghcr.io/patbaumgartner/distroless-buildpack-builder` |
| Build stack | `ghcr.io/patbaumgartner/distroless-buildpack-builder/build` |
| Run stack | `ghcr.io/patbaumgartner/distroless-buildpack-builder/run` |

CI attests both stack images and attaches their Syft SBOMs to the workflow run. See [SECURITY.md](SECURITY.md) for scan coverage and reporting.

## Building Locally

Install Docker with Buildx, pack, GNU Make, Python 3.11 or newer, and curl. Local stack images use the Docker host’s architecture.

```bash
make build    # Build both stacks and assemble the builder in local Docker
make test     # Run validator unit tests, image smoke tests, and sample builds
```

Use the same `REGISTRY` and `TAG` on both commands to try a separate set of images.

```bash
make build REGISTRY=distroless-dev TAG=local
make test REGISTRY=distroless-dev TAG=local
```

Run `make test-unit` for the validator tests without Docker. Use `INCLUDE_JAVA=1 make test-integration` to include both Java samples.

Pack needs several gigabytes of temporary space to assemble the builder. If `/tmp` is small, set `TMPDIR` to a writable directory on a larger filesystem.

Maintainers can publish the multi-platform stacks with `make PUSH=1 build-stack` and the builder with `make push-builder`. Both commands need registry credentials. `PLATFORMS` defaults to `linux/amd64,linux/arm64` when pushing stacks.

## Sample Applications

All samples in `samples/` expose `/` and `/health` on port `8080`.

| Sample | Language |
|--------|----------|
| `samples/nodejs` | Node.js (Express 5) |
| `samples/go` | Go |
| `samples/python` | Python (Flask) |
| `samples/ruby` | Ruby (Sinatra) |
| `samples/dotnet-core` | .NET (ASP.NET Core) |
| `samples/php` | PHP |
| `samples/web-servers` | Static (Nginx) |
| `samples/java` | Java 25 / Spring Boot |
| `samples/java-native-image` | Java 25 / GraalVM Native Image |

Build the Node.js sample with the published builder.

```bash
pack build my-app \
  --path ./samples/nodejs \
  --builder ghcr.io/patbaumgartner/distroless-buildpack-builder:latest
```

## CI

| Check | What it runs |
|-------|--------------|
| [Build and Push](.github/workflows/build-and-push.yml) | Builds both stacks for amd64 and arm64, then validates and publishes the builder for pushes and scheduled runs |
| [Integration Tests](.github/workflows/test.yml) | Checks stack images and builds all nine samples with pack. Also builds the Spring Boot sample with Maven |
| [Quality Gates](.github/workflows/quality-gates.yml) | Lints shell scripts, workflows, and Markdown. Runs language checks on the samples |
| [Security Scan](.github/workflows/security-scan.yml) | Reports Trivy and Hadolint findings in the GitHub Security tab |
| [OpenRewrite](.github/workflows/openrewrite.yml) | Checks the Java samples with the shared cleanup recipe and can open a pull request with the changes |
| [Benchmark](.github/workflows/benchmark.yml) | Checks build time, startup time, memory use, and run image size against [the budgets](benchmarks/budgets.json). Uploads JSON metrics for each run |

## Runtime Compatibility

The run image ships without a shell or package manager. Use a direct executable for the application’s start command. Use application logs to debug a running container.

The run image now identifies itself as Debian 13 in its Buildpacks metadata. If
`pack rebase` reports a distribution mismatch for an older application image,
rebuild the application with the current builder.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for local checks and pull requests, [SUPPORT.md](SUPPORT.md) for help, and [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md) for community guidelines.

## License

[Apache 2.0](LICENSE).
