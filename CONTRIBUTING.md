# Contributing

## Reporting Bugs

Include the following in your [bug report](https://github.com/patbaumgartner/distroless-buildpack-builder/issues/new).

- Steps to reproduce
- Expected and actual behavior
- Your `pack version` and `docker version` output

Report security issues privately using [SECURITY.md](SECURITY.md).

## Submitting Changes

Fork the repository, create a branch, and open a pull request against `main`. Follow the [local build instructions](README.md#building-locally) to set up the tools and build the images.

- Run `make test` and `make lint`. The linter needs Hadolint and ShellCheck.
- Set `INCLUDE_JAVA=1` for changes that affect the Java samples. Use JDK 25 and Maven to test Spring Boot’s Maven image build.
- Update the README when a command or user-facing behavior changes.
- If a performance change requires a new limit, update [the budgets](benchmarks/budgets.json) and explain the change in the pull request.

## Commit Style

Use [Conventional Commits](https://www.conventionalcommits.org/).

```text
feat(stack): upgrade distroless to latest nonroot tag
fix(builder): correct lifecycle version constraint
chore(deps): bump ubuntu base image to 24.04
docs: add section on custom stack IDs
```

## Updating Buildpack Versions

Renovate tracks lifecycle and buildpack versions in `builder.toml`. To update a buildpack by hand, change the tag in its `[[buildpacks]]` URI and the matching version in `[[order.group]]`. Run `make test-unit`, then build and test the image locally.

Dependabot tracks sample dependencies, base images, and GitHub Actions. OpenRewrite checks the Java samples and can open monthly pull requests for recipe changes.

## License

By contributing, you agree your contributions will be licensed under Apache 2.0.
