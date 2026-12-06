[CmdletBinding()]
param(
    [ValidateSet('Build', 'Check', 'Run', 'DeviceTest')]
    [string]$Action = 'Build',

    [string]$Device,

    [string]$ApiBaseUrl,

    [string]$GradleHome,

    [ValidatePattern('^[a-zA-Z0-9][a-zA-Z0-9_-]*\.apk$')]
    [string]$ApkName = 'metromate-debug.apk'
)

$ErrorActionPreference = 'Stop'
$source = (Resolve-Path -LiteralPath $PSScriptRoot).Path
$localRoot = [IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'MetroMate-dev'))
$stage = [IO.Path]::GetFullPath((Join-Path $localRoot 'android-workspace'))
$marker = Join-Path $localRoot 'android-workspace.metromate'

if ((Split-Path -Parent $stage) -ne $localRoot -or $source -eq $stage) {
    throw 'The local build workspace must be separate from the source folder.'
}

New-Item -ItemType Directory -Force -Path $localRoot | Out-Null
if (Test-Path -LiteralPath $stage) {
    $existing = Get-Item -LiteralPath $stage -Force
    if (-not (Test-Path -LiteralPath $marker) -or
        ($existing.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw "Cannot safely reuse $stage."
    }
} else {
    New-Item -ItemType Directory -Path $stage | Out-Null
    Set-Content -LiteralPath $marker -Value 'MetroMate generated local source mirror'
}

robocopy.exe $source $stage /MIR /XJ /XD build .git .dart_tool .idea .gradle artifacts /XF local.properties .flutter-plugins-dependencies /NFL /NDL /NJH /NJS /NP
if ($LASTEXITCODE -ge 8) {
    throw "Could not stage Android sources. Robocopy exit code $LASTEXITCODE."
}

$flutter = Get-Command flutter.bat -ErrorAction SilentlyContinue
$flutterHome = [Environment]::GetEnvironmentVariable('FLUTTER_HOME', 'User')
if ($flutter) {
    $flutter = $flutter.Source
} elseif ($flutterHome -and (Test-Path -LiteralPath "$flutterHome/bin/flutter.bat")) {
    $flutter = "$flutterHome/bin/flutter.bat"
} else {
    throw 'Flutter was not found. Install Flutter or open a terminal with Flutter on PATH.'
}

foreach ($name in @('ANDROID_HOME', 'ANDROID_SDK_ROOT', 'JAVA_HOME', 'ANDROID_AVD_HOME')) {
    if (-not [Environment]::GetEnvironmentVariable($name)) {
        $value = [Environment]::GetEnvironmentVariable($name, 'User')
        if ($value) { [Environment]::SetEnvironmentVariable($name, $value) }
    }
}
if ($GradleHome) { $env:GRADLE_USER_HOME = $GradleHome }

function Invoke-Flutter([string[]]$FlutterArguments) {
    & $flutter --no-version-check @FlutterArguments
    if ($LASTEXITCODE) { throw "Flutter failed (exit code $LASTEXITCODE)." }
}

$dartDefines = @()
if ($ApiBaseUrl) { $dartDefines += "--dart-define=API_BASE_URL=$ApiBaseUrl" }

Push-Location -LiteralPath $stage
try {
    Invoke-Flutter @('pub', 'get')
    switch ($Action) {
        'Check' {
            Invoke-Flutter @('analyze')
            Invoke-Flutter @('test')
        }
        'Run' {
            $runOptions = @('run')
            if ($Device) { $runOptions += @('-d', $Device) }
            Invoke-Flutter ($runOptions + $dartDefines)
        }
        'DeviceTest' {
            if (-not $Device) { throw 'Specify the Android device ID with -Device.' }
            $demoPassword = $env:DEMO_PASSWORD
            if (-not $demoPassword) {
                $settings = Join-Path (Split-Path -Parent $source) 'backend/.env'
                if (-not (Test-Path -LiteralPath $settings)) {
                    throw 'Configure backend/.env or set DEMO_PASSWORD for the Android integration test.'
                }
                $demoPassword = & node "--env-file=$settings" -p 'process.env.DEMO_PASSWORD'
                if ($LASTEXITCODE -ne 0 -or -not $demoPassword -or $demoPassword -eq 'undefined') {
                    throw 'The Android integration test requires DEMO_PASSWORD.'
                }
            }
            $testDefines = Join-Path ([IO.Path]::GetTempPath()) "metromate-test-$([guid]::NewGuid()).json"
            try {
                [IO.File]::WriteAllText($testDefines, (@{ DEMO_PASSWORD = $demoPassword } | ConvertTo-Json -Compress))
                Invoke-Flutter (@('test', 'integration_test', '-d', $Device, "--dart-define-from-file=$testDefines") + $dartDefines)
            } finally {
                Remove-Item -LiteralPath $testDefines -ErrorAction SilentlyContinue
            }
        }
        'Build' {
            Invoke-Flutter (@('build', 'apk', '--debug') + $dartDefines)
            $artifactFolder = Join-Path $source 'artifacts'
            New-Item -ItemType Directory -Force -Path $artifactFolder | Out-Null
            $localApk = Join-Path $stage 'build/app/outputs/flutter-apk/app-debug.apk'
            $published = Join-Path $artifactFolder $ApkName
            Copy-Item -LiteralPath $localApk -Destination $published
            if ((Get-FileHash -LiteralPath $localApk).Hash -ne (Get-FileHash -LiteralPath $published).Hash) {
                throw 'The copied APK did not match the local build output.'
            }
            Write-Output "APK saved to $published"
        }
    }
} finally {
    Pop-Location
}
