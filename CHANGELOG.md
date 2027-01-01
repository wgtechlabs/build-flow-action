# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]


## [1.1.0] - 2027-01-01

### Added

- add optional docs flow orchestration

### Changed

- allow docs job to inherit caller scopes
- use local app workflow in container wrapper
- validate docs on trusted dev dispatch
- permit safe feature branch merge fixture dispatch
- serialize docs merge integration fixture
- isolate disabled docs compatibility fixture
- isolate docs workflow integration fixtures
- align docs scopes with opt-in calls
- harden docs workflow integration

## [1.0.3] - 2026-11-11

### Changed

- bump package-build-flow-action to v2.3.1 (#67)

## [1.0.2] - 2026-11-09

### Changed

- use full refs for nested reusable workflows
- update CHANGELOG.md for v1.0.1
- restructure README with Clean README guidance
- clarify artifact publishing defaults

## [1.0.1] - 2026-10-23

### Changed

- fix nested reusable workflow paths

## [1.0.0] - 2026-10-06

### Changed

- handle fork permissions in oidc fixtures
- **BREAKING:** default npm publishing to trusted publishing

## [0.3.3] - 2026-10-03

### Changed

- require complete publication before release (#54)

## [0.3.2] - 2026-10-03

### Changed

- fix skipped container check names

## [0.3.1] - 2026-10-02

### Security

- keep nested workflows on the caller revision

## [0.3.0] - 2026-10-02

### Added

- support multiple container images per release (#47)

## [0.2.1] - 2026-09-16

### Changed

- address workflow review findings
- install bun before the package primitive (#44)
- build artifacts from finalized source (#45)
- install bun before the package primitive

## [0.2.0] - 2026-08-20

### Added

- add artifact-first releases (#41)

### Changed

- finish review fixes
- pin primitive release refs (#43)
- scope release concurrency and fix contract test
- add unified build flow entry workflow

## [0.1.9] - 2026-07-06

### Changed

- address review feedback in docs
- update readme and architecture for full primitive input passthrough
- clarify architecture principle for passthrough vs silent defaults (#38)
- expose all package-build-flow-action inputs (#35)
- expose all release-build-flow-action inputs (#34)
- expose all container-build-flow-action inputs (#33)

### Security

- fix ghcr-token fallback to github.token when unset (#37)

## [0.1.8] - 2026-06-18

### Changed

- allow artifact publish on release events (#32)

## [0.1.7] - 2026-06-18

### Changed

- add pull-requests write permission (#30)

## [0.1.6] - 2026-06-18

### Changed

- ensure checkout before finalize (#25)

### Fixed

- add pull-requests write permission to container job for PR comments (#30)

## [0.1.5] - 2026-06-17

### Changed

- default publish-artifact gates to true (#24)

## [0.1.4] - 2026-06-17

### Changed

- correct default values for enable-package, enable-container, and enable-release (#22)

## [0.1.3] - 2026-06-17

### Changed

- pass docker hub credentials and add checkout to container flow (#20)

## [0.1.2] - 2026-06-16

### Changed

- use full clone for gitleaks scan (#19)
- update CHANGELOG.md for v0.1.1
- promote dev to main (#15)

## [0.1.1] - 2026-06-06

### Changed

- add branding icon and color

## [0.1.0] - 2026-06-06

### Added

- add landing page and github pages deployment (#9)

### Changed

- use v1 release action and remove CI gate
- replace build flow with release workflow (#13)
- detect merged PRs in CI workflows for correct branch detection (#12)
- add testing skill for Build Flow Action landing page (#10)
- remove error suppression from test and lint commands
- rename workflow to Build Flow Dogfood and update permissions
- enhance README with production safety guidelines for workflows
- clarify changelog editing guidelines in contributing guide
- update README with GitHub Repo Banner
- improve adoption guide with clear getting started and examples (#8)
- extract CodeQL into separate reusable workflow
- rename workflow and fix validate job naming
- consolidate CI jobs to reduce skipped noise
- fix gitleaks license passthrough and disable in dogfood
- add missing permissions for CodeQL in caller workflows
- make ci.yml generic for any project and ecosystem (#6)
- unify reusable CI gate and enforce security-first orchestration (#3)
- add copilot and clean commit instructions
- update examples and documentation for workflows
- update GitHub actions workflows with new inputs
- scaffold reusable-workflow-first foundation for build-flow-action (#1)
- add architecture guide for build-flow-action
- add contributing guide scaffold
- add changelog scaffold
- add MIT license
- add initial README scaffold

### Security

- harden workflows against injection, pin actions, tighten permissions (#4)
