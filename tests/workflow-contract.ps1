$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$mainBranch = 'main'

function Test-MainReleaseCandidate {
  param(
    [string]$EventName,
    [string]$Ref,
    [string]$BaseRef,
    [string]$MainBranch
  )

  $isMainPush = $EventName -eq 'push' -and $Ref -eq "refs/heads/$MainBranch"
  $isMergedPullRequest = $EventName -eq 'pull_request' -and $Ref -like 'refs/pull/*/merge' -and $BaseRef -eq $MainBranch

  return $isMainPush -and -not $isMergedPullRequest
}

function Test-PublishedReleaseArtifactCandidate {
  param(
    [string]$EventName,
    [string]$EventAction,
    [string]$SenderType
  )

  return $EventName -eq 'release' -and $EventAction -eq 'published' -and $SenderType -ne 'Bot'
}

foreach ($scenario in @(
  @{ Name = 'push to main'; EventName = 'push'; Ref = "refs/heads/$mainBranch"; BaseRef = ''; Expected = $true },
  @{ Name = 'push to dev'; EventName = 'push'; Ref = 'refs/heads/dev'; BaseRef = ''; Expected = $false },
  @{ Name = 'merged pull request into main'; EventName = 'pull_request'; Ref = 'refs/pull/41/merge'; BaseRef = $mainBranch; Expected = $false }
)) {
  $actual = Test-MainReleaseCandidate -EventName $scenario.EventName -Ref $scenario.Ref -BaseRef $scenario.BaseRef -MainBranch $mainBranch
  if ($actual -ne $scenario.Expected) {
    throw "Release orchestration gating for '$($scenario.Name)' returned $actual but expected $($scenario.Expected)"
  }
}

foreach ($scenario in @(
  @{ Name = 'manually published release'; EventName = 'release'; EventAction = 'published'; SenderType = 'User'; Expected = $true },
  @{ Name = 'automation-published release'; EventName = 'release'; EventAction = 'published'; SenderType = 'Bot'; Expected = $false },
  @{ Name = 'release edited'; EventName = 'release'; EventAction = 'edited'; SenderType = 'User'; Expected = $false }
)) {
  $actual = Test-PublishedReleaseArtifactCandidate -EventName $scenario.EventName -EventAction $scenario.EventAction -SenderType $scenario.SenderType
  if ($actual -ne $scenario.Expected) {
    throw "Published release gating for '$($scenario.Name)' returned $actual but expected $($scenario.Expected)"
  }
}

if ($env:GITHUB_EVENT_NAME) {
  $isReleaseContext = Test-MainReleaseCandidate -EventName $env:GITHUB_EVENT_NAME -Ref $env:GITHUB_REF -BaseRef $env:GITHUB_BASE_REF -MainBranch $mainBranch
  Write-Output "Current context ($env:GITHUB_EVENT_NAME $env:GITHUB_REF) selects artifact-first release orchestration: $isReleaseContext"
}

$contracts = @{
  'app.yml' = @(
    'wgtechlabs/release-build-flow-action@6df9cb42c24c296d902150d051a0b6be4422cccc # v1.8.0',
    'wgtechlabs/container-build-flow-action@fb5c0662b33f7702bc1ccf85350689436989f606 # v1.9.0',
    'wgtechlabs/package-build-flow-action@3c23b0d2145394419260291c959fdc174a9aa696 # v2.3.1',
    'version-plan:', 'source-finalize:', 'finalized-sha:', 'planned-version-tag:', 'planned-version-bump-type:', 'artifact-published:',
    'ref: ${{ needs.source-finalize.outputs.finalized-sha || github.sha }}',
    'needs.source-finalize.result == ''success''',
    'Release publish (last)',
    'GitHub Release skipped: package publication is incomplete.',
    'GitHub Release skipped: container publication is incomplete.'
  )
  'package.yml' = @(
    'wgtechlabs/release-build-flow-action@6df9cb42c24c296d902150d051a0b6be4422cccc # v1.8.0',
    'wgtechlabs/package-build-flow-action@3c23b0d2145394419260291c959fdc174a9aa696 # v2.3.1',
    'version-plan:', 'source-finalize:', 'finalized-sha:', 'planned-version:', 'planned-npm-tag:', 'artifact-published:',
    'ref: ${{ needs.source-finalize.outputs.finalized-sha || github.sha }}',
    'needs.source-finalize.result == ''success''',
    'Release publish (last)'
  )
}

foreach ($flow in $contracts.Keys) {
  $path = Join-Path $root ".github/workflows/$flow"
  $content = Get-Content -Raw $path

  # Package inherits caller permissions for optional OIDC. Docs also inherits
  # caller permissions so the wrapper can pass through opt-in Pages grants.
  # Every other job stays scoped.
  if ($content -match '(?m)^permissions:') {
    throw "$flow must preserve caller permission grants for its package job"
  }
  $jobSection = ($content -split '(?m)^jobs:\r?$', 2)[1]
  foreach ($match in [regex]::Matches($jobSection, '(?ms)^  ([a-z][a-z-]+):\r?\n(.*?)(?=^  [a-z][a-z-]+:|\z)')) {
    $jobName = $match.Groups[1].Value
    $hasPermissions = $match.Groups[2].Value -match '(?m)^    permissions:'
    $inheritsCallerPermissions = $jobName -in @('package', 'docs')
    if ($hasPermissions -eq $inheritsCallerPermissions) {
      throw "$flow job $jobName has an unexpected permission inheritance policy"
    }
  }

  foreach ($required in @(
    'package-npm-auth-method:',
    'npm-auth-method: ${{ inputs.package-npm-auth-method }}',
    'npm-token: ${{ inputs.package-npm-auth-method == ''token'' && secrets.NPM_TOKEN || '''' }}'
  )) {
    if (-not $content.Contains($required)) {
      throw "$flow must preserve the selected authentication contract: $required"
    }
  }

  foreach ($required in $contracts[$flow]) {
    if ($content -notmatch [regex]::Escape($required)) {
      throw "$flow must contain $required"
    }
  }

  foreach ($required in @(
    'uses: wgtechlabs/build-flow-action/.github/workflows/ci.yml@v1',
    'uses: wgtechlabs/build-flow-action/.github/workflows/codeql.yml@v1',
    'concurrency:',
    'group: build-flow-release-${{ github.repository }}-${{ inputs.main-branch }}-${{ github.ref }}',
    "needs.context.outputs.is-main == 'true'",
    'if [[ "$GH_EVENT_NAME" == "push" && "$GH_REF" == "refs/heads/$INPUT_MAIN_BRANCH" ]]; then',
    'GH_SENDER_TYPE: ${{ github.event.sender.type }}',
    'if [[ "$GH_EVENT_NAME" == "release" && "$GH_EVENT_ACTION" == "published" && "$GH_SENDER_TYPE" != "Bot" ]]; then',
    'create-release: false',
    'tag-only: true',
    'Check existing release tag',
    '!inputs.release-dry-run &&',
    'finalized-sha=$(git rev-list -n 1 "refs/tags/$RELEASE_TAG")',
    'gh release create "${args[@]}"'
  )) {
    if ($content -notmatch [regex]::Escape($required)) {
      throw "$flow must contain $required"
    }

    $releasePrimitive = 'wgtechlabs/release-build-flow-action@6df9cb42c24c296d902150d051a0b6be4422cccc # v1.8.0'
    if (([regex]::Matches($content, [regex]::Escape($releasePrimitive))).Count -ne 2) {
      throw "$flow must invoke the release primitive exactly twice: plan and source finalization"
    }

    if ($content -match '\$GH_BASE_REF" == "\$INPUT_MAIN_BRANCH') {
      throw "$flow must not classify merged pull requests as main release candidates"
    }
  }

  if ($flow -eq 'app.yml') {
    $prereleasePrefix = 'prerelease-prefix: ${{ inputs.release-prerelease-prefix }}'
    if (([regex]::Matches($content, [regex]::Escape($prereleasePrefix))).Count -ne 1) {
      throw 'app.yml must only pass prerelease-prefix to the version plan'
    }
    if ($content -notmatch [regex]::Escape('planned-package-versions: ${{ inputs.release-monorepo && needs.version-plan.outputs.planned-packages-updated || '''' }}')) {
      throw 'app.yml must pass monorepo package versions from the release plan'
    }
    if ($content -notmatch [regex]::Escape("(!inputs.enable-package || (needs.package.result == 'success' && needs.package.outputs.all-selected-registries-published == 'true'))")) {
      throw 'app.yml must require every enabled package artifact to publish before the release'
    }
    if ($content -notmatch [regex]::Escape("(!inputs.enable-container || (needs.container.result == 'success' && needs.container.outputs.artifact-published == 'true'))")) {
      throw 'app.yml must require the whole container matrix to succeed and publish before the release'
    }
    if ($content -notmatch [regex]::Escape('org.opencontainers.image.revision=${{ needs.source-finalize.outputs.finalized-sha || github.sha }}')) {
      throw 'app.yml must override container OCI revision metadata with the finalized source SHA'
    }
    $callerLabels = '${{ inputs.container-labels }}'
    $revisionLabel = 'org.opencontainers.image.revision=${{ needs.source-finalize.outputs.finalized-sha || github.sha }}'
    if ($content.IndexOf($revisionLabel) -lt $content.IndexOf($callerLabels)) {
      throw 'app.yml must apply the finalized OCI revision after caller-provided labels'
    }
  }

  if ($flow -eq 'package.yml') {
    foreach ($required in @(
      'release-monorepo:',
      'release-unified-version:',
      'planned-packages-updated: ${{ steps.release.outputs.packages-updated }}',
      'planned-package-versions: ${{ inputs.package-monorepo && inputs.release-monorepo && needs.version-plan.outputs.planned-packages-updated || '''' }}'
    )) {
      if ($content -notmatch [regex]::Escape($required)) {
        throw "package.yml must contain $required"
      }
    }
  }
}

$wrapper = Get-Content -Raw (Join-Path $root '.github/workflows/container.yml')
foreach ($required in @(
  'uses: ./.github/workflows/app.yml',
  'secrets: inherit',
  'enable-container: true',
  'value: ${{ jobs.container-flow.outputs.container-artifact-published }}'
)) {
  if ($wrapper -notmatch [regex]::Escape($required)) {
    throw "container.yml must delegate orchestration to app.yml with $required"
  }
}

$containerJobs = ($wrapper -split '(?m)^jobs:\r?$', 2)[1]
if ($containerJobs -match '(?m)^    permissions:') {
  throw 'container.yml must inherit the caller permissions so opt-in docs permissions can pass through'
}

foreach ($forbidden in @('concurrency:', 'wgtechlabs/release-build-flow-action@', 'wgtechlabs/container-build-flow-action@')) {
  if ($wrapper.Contains($forbidden)) {
    throw "container.yml must not duplicate app.yml orchestration: $forbidden"
  }
}

# Every public wrapper input must reach the shared implementation unchanged.
$inputSection = ($wrapper -split '(?m)^    outputs:\r?$', 2)[0]
foreach ($match in [regex]::Matches($inputSection, '(?m)^      ([a-z][a-z0-9-]+):\r?$')) {
  $inputName = $match.Groups[1].Value
  $forwarding = $inputName + ': ${{ inputs.' + $inputName + ' }}'
  if (-not $wrapper.Contains($forwarding)) {
    throw "container.yml must forward $inputName to app.yml"
  }
}

Write-Output 'Workflow contracts passed'
