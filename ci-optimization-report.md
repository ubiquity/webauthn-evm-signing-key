# CI optimization report

## Checklist

- [x] Read repository guidance, all workflows, and their entry points. Inventory the baseline.
- [x] Implement pull request change detection and remove duplicate verification.
- [x] Optimize installs, timeouts, concurrency, downstream jobs, and push-only spelling work. Verify the completed Build attempt before deploying.
- [x] Validate workflows and commands locally. Document check names, scenarios, and savings.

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

## Change selection and check reporting

Build, Cypress, Jest and Knip have unfiltered `pull_request` triggers. Each runs a lightweight `changes` job. GitHub reports the original job as skipped when its area is unaffected. Draft pull requests follow the same rules. The workflow names and all nine original job check names match the baseline.

The local change detector uses the event's head and base SHAs with a full-history checkout. Pull requests compare their head to the merge base and the verification jobs check out GitHub's proposed merge. Branch pushes compare the before and after trees. New branches, missing history, tags and manual runs use full verification for the triggered workflows. Deleted paths and both sides of renames count. Jobs that do not compare revisions use shallow checkouts.

| Paths changed in isolation | Work selected |
| --- | --- |
| `README.md`, `CHANGELOG.md`, `ci-optimization-report.md`, the PR template or `CODEOWNERS` | Change detection only. These files fall outside the existing CSpell invocation's scan. |
| Markdown under `docs/` | CSpell on a push, since the spelling command scans subdirectories. |
| `tests/**` or `jest.config.json` | Full Jest suite, Knip on pull requests, and CSpell on pushes. |
| `cypress/**` or `cypress.config.ts` | Full Cypress suite, Knip on pull requests, and CSpell on pushes. |
| `build/**` | Build, Cypress, Knip on pull requests, and CSpell on pushes. |
| Application code, workflows, local actions, dependency or toolchain files, shared configuration, or unfamiliar paths | Every applicable check on that event. |

Jest and Cypress each have one spec. Affected-test selection would save no test execution on a relevant change. Both run the full suite on relevant pull requests and `development` pushes. Build and Cypress run on pushes to `development` and tags. Cypress now reports directly on the proposed pull request merge and still follows manually dispatched Build runs. The push-only Conventional Commits check continues to verify the latest commit on each branch and tag push. CSpell keeps its push check and skips setup and scanning when the existing spelling command cannot see any changed files.

A successful Build completion can still start the Cloudflare workflow. Its small status lookup checks the exact Build attempt and starts Cloudflare deployment only when the original `build` job succeeded. The existing artifact, Cloudflare action and deployment inputs are used. Automatic feature previews now start from relevant pull requests. A manually dispatched Build can still produce a preview from a feature branch before its pull request opens. Knip Reporter only starts a runner when Knip fails.

## Example change sets

Each column describes a pull request and, for the two push-only checks, a corresponding update to an existing same-repository feature branch.

| Job or step | Docs only, `README.md` | Unit tests, `tests/main.test.ts` | Workflow, `.github/workflows/jest-testing.yml` |
| --- | --- | --- | --- |
| Build `changes` and `build` | Detection runs, build skips | Detection runs, build skips | Detection and build run |
| Cypress `changes` and `cypress-run` | Detection runs, browser suite skips | Detection runs, browser suite skips | Detection and browser suite run |
| Jest `changes` and `testing` | Detection runs, Jest skips | Detection and full Jest run | Detection and full Jest run |
| Knip `changes` and `run-knip` | Detection runs, Knip skips | Detection and Knip run | Detection and Knip run |
| `Check for spelling errors` | Detection runs, install and lint steps skip | Detection, install and lint run on push | Detection, install and lint run on push |
| `Conventional Commits` | Runs on push | Runs on push | Runs on push |
| `Automatic Cloudflare Deploy` | Status lookup runs, deploy action skips | Status lookup runs, deploy action skips | Deploy action runs if Build succeeds |
| `knip-reporter` | Skips | Runs if Knip fails | Runs if Knip fails |
| `release-please` | No trigger | No trigger | No trigger |

## Other runner savings

- Build, Jest, Knip, CSpell and the release dependency check install from the committed Yarn Classic lockfile. They share a dependency download cache keyed by platform, Yarn version, Node and Yarn configuration, and lockfile. Each run still installs from the lockfile. These jobs do not need the Cypress browser binary. Cypress uses its existing action's dependency and binary caches and verifies the installed browser. Build output and check results are generated on every selected run.
- Knip now produces machine-readable results in one invocation and preserves its exit status. CSpell uses the package and dictionaries already in the lockfile and runs the existing spelling script.
- Newer CI runs cancel superseded runs for the same pull request or branch. Deploy and release runs use non-cancelling groups scoped to each run so a separate pending deploy or release is kept. Release Please still runs on `main` and manual dispatch. Its release and dependency-check steps both run because commits in any path can affect a release.
- All jobs have timeouts. Local runs took about 30 seconds for the cold install, 10 seconds for a cached install, one second for the build, five seconds for Jest, four seconds for Knip and 26 seconds for the headless Cypress command. The job timeouts allow for hosted-runner, artifact and external service latency.

## Validation

| Command or check | Result |
| --- | --- |
| `actionlint .github/workflows/*.yml` with v1.7.12 from the official release | Exit 0 and no diagnostics across all nine workflows. |
| PyYAML and `shellcheck .github/actions/changes/changes.sh` | All nine workflows and both composite action YAML files parsed. The shell script lint passed. Verified all original check names and the presence of the unfiltered PR triggers and detection jobs. |
| Temporary Git histories passed to `changes.sh` | 30 assertions passed, including all example paths, a moving PR base, rename and deletion handling, filenames containing newlines, empty diffs, missing history, tags and manual events. |
| Mocked GitHub Jobs API with the Cloudflare guard script | Four assertions passed for a successful, skipped, failed or missing Build job. |
| Node 20.10.0 and Yarn 1.22.22, `yarn install --frozen-lockfile --non-interactive` | Passed with and without Cypress binary installation. The lockfile stayed byte-for-byte identical. |
| `yarn build` | Passed and produced `static/dist/main.js` and its source map. |
| `NODE_ENV=test yarn test` | One suite and one test passed, with coverage and the Markdown dashboard generated. The browser-specific code logged DOM warnings under Node. |
| `yarn cypress verify`, then `yarn start` with `yarn cy:run` | Binary verification and the homepage spec passed. One browser test ran. |
| `yarn --silent knip --reporter json` | Produced valid JSON and exited 1 for five unused dependencies. The original `yarn knip` reported the same five findings at `a43fdef`. |
| `yarn format:cspell` | Checked 16 files and exited 1 for four existing spelling findings in `static/src/safe.ts`. The same locked spelling command reported the same results at `a43fdef`. |

GitHub-triggered check delivery, Cloudflare deployment and Release Please were verified through configuration and local checks. Live deployment and release were outside this validation.

## Estimated minutes saved and owner actions

A full application change on an existing same-repository pull request saves an estimated **8 runner-minutes per revision** with warm caches. The baseline estimate is 22 minutes, including two Build jobs, two Cypress jobs and two deploys. The new estimate is 14 minutes, including four one-minute change-detection jobs, one Build, one Cypress run, one deploy, Jest, Knip and its reporter, plus the two push-only checks. The same estimate yields about **15 minutes** for a README-only revision and **12 minutes** for a Jest-only revision. A full application change from a fork is about break-even at 12 minutes because its feature push did not run the base repository's CI.

Six of the ten public PRs returned by the API used branches in this repository. Applying that mix gives an estimated **5 minutes saved per full-source PR revision**, or about **4 minutes per merged PR** after allowing an extra minute for post-merge CI on `development`, which now includes Jest for relevant changes. That is approximately **4 minutes per month at one merged PR**, or **40 minutes per month at ten**. The latest public PR in the sample was opened on November 24, 2025, so a month with the recent observed zero-PR volume saves zero PR minutes. These are workload estimates based on cold and warm job costs. Superseded-run cancellations and additional PR revisions can increase savings.

No branch-protection name updates, secret updates or settings changes are required. To deploy a feature preview before opening a pull request, manually dispatch Build for that branch.
