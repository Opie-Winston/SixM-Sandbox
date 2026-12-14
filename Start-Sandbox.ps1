# SPDX-License-Identifier: GPL-3.0-only
#Requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$LarpRoot,
    [Parameter(Mandatory)][string]$GameExe,
    [Parameter(Mandatory)][string]$RuntimeExe,
    [ValidateSet('MapBaseline', 'Recovery')][string]$Mode = 'MapBaseline',
    [switch]$FreshProfile
)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath $LarpRoot).ProviderPath
$game = (Resolve-Path -LiteralPath $GameExe).ProviderPath
$runtime = (Resolve-Path -LiteralPath $RuntimeExe).ProviderPath
$bin = Join-Path $root 'bin'
if (!(Test-Path -LiteralPath $bin -PathType Container)) { throw 'LarpRoot must contain bin.' }
foreach ($file in @($game, $runtime)) {
    if (!(Test-Path -LiteralPath $file -PathType Leaf)) { throw "Expected an executable file at $file" }
}

$expectedHash = if ($Mode -eq 'Recovery') {
    '284C4C41969D2B4ECEDD94AFA16923358EDB033F5811BB66C408A13369AA3BC5'
} else {
    '177CBD36C696A27C36BA0200BAC8768408BCB9600CBFCFAF03276DCE795F526D'
}
if ((Get-FileHash -LiteralPath $runtime -Algorithm SHA256).Hash -ne $expectedHash) {
    throw "Runtime does not match the documented $Mode build. See README.md."
}
if ($Mode -eq 'Recovery' -and (Test-Path -LiteralPath (Join-Path (Split-Path -Parent $runtime) 'dxgi.dll'))) {
    throw 'Use a separate recovery executable directory without the OptiScaler DXGI proxy.'
}

$tests = Join-Path $root 'sixm-sandbox'
$runName = '{0}-{1}' -f $Mode, [guid]::NewGuid().ToString('N').Substring(0, 12)
$run = Join-Path $tests $runName
$data = Join-Path $run 'data'
$null = New-Item -ItemType Directory -Path $data -Force
$previousRun = Join-Path $tests 'last-profile-run.txt'
$profileRoot = '7952987A\saves\0009000000000001\00000000-0000-0000-0000-00007952987a'
$player = Join-Path $profileRoot 'Player~333dc56ddffd8ea0'
$profilePaths = @(
    $player
    (Join-Path $profileRoot 'SettingsProfileSettings~0b4e25fca06268d0')
    '7952987A\storage\settings\settings.xml'
)
if (!$FreshProfile -and (Test-Path -LiteralPath $previousRun -PathType Leaf)) {
    $previousName = (Get-Content -LiteralPath $previousRun -Raw).Trim()
    if ($previousName -match '^(MapBaseline|Recovery)-[0-9a-f]{12}$') {
        $previousData = Join-Path (Join-Path $tests $previousName) 'data'
        foreach ($relative in $profilePaths) {
            $from = Join-Path $previousData $relative
            if (!(Test-Path -LiteralPath $from)) { continue }
            $to = Join-Path $data $relative
            $null = New-Item -ItemType Directory -Path (Split-Path -Parent $to) -Force
            Copy-Item -LiteralPath $from -Destination $to -Recurse
        }
    }
}

$settings = @{
    LARP_DATA_DIR = $data
    LARP_CACHE_DIR = Join-Path $root 'cache'
    LARP_DLSS_PATH = Join-Path $bin 'dlss'
    LARP_FSR_PATH = Join-Path $bin 'fsr'
    LARP_LOG = 'info'
    LARP_NO_MODS = '1'
    LARP_SKIP_INTRO = '1'
    LARP_DS_TRIGGERS = '1'
    LARP_PROMPTS = 'auto'
    LARP_TRAINER = '1'
    LARP_RESOLUTION = '1920x1080'
    LARP_UPSCALER = 'dlss'
    LARP_UPSCALER_SCALE = '0.77'
    LARP_SHARPENING = '1'
    LARP_FRAME_GENERATION = 'off'
    LARP_FRAME_RATE = '1000'
    FATALITY_FREEROAM = '1'
    FATALITY_FREEROAM_START = 'direct'
    FATALITY_FREEROAM_HOLD = 'all'
}
if ($Mode -eq 'Recovery') {
    $settings['LARP_UPSCALER'] = 'off'
    $settings['LARP_FRAME_RATE'] = '60'
    $settings['LARP_PIPELINE_CACHE_DIR'] = Join-Path $tests "recovery-pipelines-$($expectedHash.Substring(0, 12))"
    $settings['LARP_D3D12_DRED'] = '1'
    $settings['FATALITY_FREEROAM_RECOVERY'] = '1'
}

$inherited = Get-ChildItem Env: | Where-Object Name -Match '^(LARP_|FATALITY_FREEROAM)'
$stdout = Join-Path $run 'play.log'
$stderr = Join-Path $run 'play.log.err'
try {
    foreach ($entry in $inherited) { Remove-Item -LiteralPath "Env:$($entry.Name)" }
    foreach ($name in $settings.Keys) { Set-Item -LiteralPath "Env:$name" -Value $settings[$name] }
    Write-Host "SixM sandbox mode $Mode. Logs: $run"
    $process = Start-Process -FilePath $runtime -WorkingDirectory $root -ArgumentList @(
        'run', ('"{0}"' -f $game), '--execute', '--console', 'series-s', '--sandbox', '--', '-skipToIIS'
    ) -NoNewWindow -Wait -PassThru -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    if ($process.ExitCode -ne 0) { throw "Game exited with $($process.ExitCode). Check $stderr." }
    if (Test-Path -LiteralPath (Join-Path $data $player) -PathType Container) {
        [IO.File]::WriteAllText($previousRun, $runName)
    }
} finally {
    foreach ($name in $settings.Keys) { Remove-Item -LiteralPath "Env:$name" -ErrorAction SilentlyContinue }
    foreach ($entry in $inherited) { Set-Item -LiteralPath "Env:$($entry.Name)" -Value $entry.Value }
}
