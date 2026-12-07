# CI optimization report

## Checklist

- [x] Read repository guidance, all workflows, and their entry points. Inventory the baseline.
- [x] Implement pull request change detection and remove duplicate verification.
- [x] Optimize installs, timeouts, concurrency, downstream jobs, and push-only spelling work. Verify the completed Build attempt before deploying.
- [ ] Validate workflows and commands locally. Document check names, scenarios, and savings.

## Baseline inventory

The unauthenticated request to the public Actions runs endpoint with `per_page=30` returned `total_count: 0`. Costs below are estimated runner-minutes per job invocation from checkout, dependency installation, and execution. They include typical cold-start and minute-rounding overhead. The repository has no `AGENTS.md`, separate CI documentation, local composite actions, or scheduled workflows at this revision.

| Workflow | Triggers | Job and runner | Work performed | Estimated minutes |
| --- | --- | --- | --- | ---: |
| `build.yml` | All pushes, pull requests, manual dispatch | `build` on `ubuntu-22.04` | Installs packages, bundles the browser application, and uploads the `static` deployment artifact. | 2 |
| `conventional-commits.yml` | All pushes | `Conventional Commits` on `ubuntu-latest` | Checks the latest commit in the push using Ubiquity's Conventional Commits rules. | 1 |
| `cspell.yml` | All pushes | `Check for spelling errors` on `ubuntu-latest` | Adds CSpell and runs the repository spelling script and dictionaries. | 2 |
| `cypress-testing.yml` | Manual dispatch and any completed `Build` run | `cypress-run` on `ubuntu-latest` | Builds and serves the app, runs the homepage browser spec, and uploads failure diagnostics. The triggered checkout defaults to the default branch. | 3 |
| `deploy.yml` | Any completed `Build` run | `Automatic Cloudflare Deploy` on `ubuntu-22.04` | Deploys the upstream run's `static` artifact to Cloudflare Pages when Build succeeds. | 2 for a deployment |
| `jest-testing.yml` | Pull requests and manual dispatch | `testing` on `ubuntu-latest` | Runs the Jest suite with coverage and writes the dashboard to the job summary. | 2 |
| `knip-reporter.yml` | Any completed `Knip` run | `knip-reporter` on `ubuntu-latest` | Downloads the Knip artifact and reports failed Knip findings on the pull request. A successful upstream run produces no artifact. | 1 |
| `knip.yml` | Pull requests | `run-knip` on `ubuntu-latest` | Checks unused dependencies and code. Repeats the check in JSON mode on failure and uploads the report and PR number. | 2 |
| `release-please.yml` | Pushes to `main` and manual dispatch | `release-please` on `ubuntu-latest` | Processes releases from commit messages and runs the dependency installation check. | 2 |

There are no runner matrices. Build and deployment already use standard Linux runners and explicitly target Ubuntu 22.04.
