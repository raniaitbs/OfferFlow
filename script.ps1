<#
.SYNOPSIS
    All-in-one partner onboarding, environment setup, build, and JUnit 5 smoke-test script for OfferFlow.

.DESCRIPTION
    Idempotent script: safe to rerun multiple times. If a manual action is needed
    (e.g., installing Git, refreshing PATH in a new terminal, or authenticating with GitHub),
    the script explains why, prompts you, and exits cleanly so you can rerun it.
#>

$ErrorActionPreference = "Stop"

$RepoUrl      = "https://github.com/raniaitbs/OfferFlow.git"
$DefaultDir   = Join-Path $HOME "Desktop\OfferFlow"
$JUnitVersion = "1.11.4"
$JUnitJarName = "junit-platform-console-standalone-$JUnitVersion.jar"
$JUnitUrl     = "https://repo1.maven.org/maven2/org/junit/platform/junit-platform-console-standalone/$JUnitVersion/$JUnitJarName"

function Write-Stage {
    param([int]$Number, [string]$Title, [string]$Explanation)
    Write-Host ""
    Write-Host "======================================================================" -ForegroundColor Cyan
    Write-Host " STAGE $Number : $Title" -ForegroundColor Cyan
    Write-Host " $Explanation" -ForegroundColor DarkGray
    Write-Host "======================================================================" -ForegroundColor Cyan
}

function Fail-And-Prompt {
    param([string]$Reason, [string]$ActionSteps)
    Write-Host ""
    Write-Host "[ACTION REQUIRED] $Reason" -ForegroundColor Yellow
    Write-Host $ActionSteps -ForegroundColor White
    Write-Host ""
    Write-Host "Once completed, open a NEW PowerShell window and rerun this script:" -ForegroundColor Yellow
    Write-Host "  powershell -ExecutionPolicy Bypass -File .\setup-partner.ps1" -ForegroundColor Green
    exit 1
}

# ----------------------------------------------------------------------
# STAGE 1: Verify Git is installed and configured
# ----------------------------------------------------------------------
Write-Stage 1 "Git CLI & Identity Check" "Ensures Git is installed and your individual author name/email are set for commit tracking."

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    Fail-And-Prompt `
        -Reason "Git is not installed or not in your PATH." `
        -ActionSteps @"
  1. Install Git via winget:
       winget install --id Git.Git -e --source winget
     (Or download it from https://git-scm.com/download/win)
  2. Close this terminal after installation finishes.
"@
}
Write-Host "[OK] Git found: $(git --version)" -ForegroundColor Green

$gitName  = git config --global user.name
$gitEmail = git config --global user.email

if ([string]::IsNullOrWhiteSpace($gitName) -or [string]::IsNullOrWhiteSpace($gitEmail)) {
    Write-Host "[INFO] Your global Git author identity is not set yet. Every teammate needs individual commits." -ForegroundColor Yellow
    $inputName  = Read-Host "Enter your full name for Git commits (e.g., Sarra Jerbi)"
    $inputEmail = Read-Host "Enter your GitHub email address"

    if ([string]::IsNullOrWhiteSpace($inputName) -or [string]::IsNullOrWhiteSpace($inputEmail)) {
        Fail-And-Prompt `
            -Reason "Git user.name and user.email cannot be empty." `
            -ActionSteps "  Rerun the script and provide your name and email when prompted."
    }

    git config --global user.name "$inputName"
    git config --global user.email "$inputEmail"
    Write-Host "[OK] Configured Git identity: $inputName <$inputEmail>" -ForegroundColor Green
} else {
    Write-Host "[OK] Git identity configured: $gitName <$gitEmail>" -ForegroundColor Green
}

# ----------------------------------------------------------------------
# STAGE 2: Verify or Install Eclipse Temurin JDK 25
# ----------------------------------------------------------------------
Write-Stage 2 "JDK 25 Verification & Setup" "The project strictly targets JDK 25. Checks active javac/java or installs Temurin 25 automatically."

function Get-ActiveJavaMajor {
    if (-not (Get-Command javac -ErrorAction SilentlyContinue)) { return 0 }
    $verOut = (& javac -version 2>&1) | Out-String
    if ($verOut -match 'javac\s+(\d+)') { return [int]$Matches[1] }
    return 0
}

$activeMajor = Get-ActiveJavaMajor
if ($activeMajor -ne 25) {
    Write-Host "[INFO] Active javac major version is '$activeMajor' (need 25). Searching common JDK folders..." -ForegroundColor Yellow
    $searchRoots = @(
        "C:\Program Files\Eclipse Adoptium",
        "C:\Program Files\Java",
        "C:\Program Files\Microsoft",
        "$env:LOCALAPPDATA\Programs\Eclipse Adoptium"
    )
    $jdk25Dir = $null
    foreach ($root in $searchRoots) {
        if (Test-Path $root) {
            $match = Get-ChildItem -Path $root -Filter "jdk-25*" -Directory -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($match) { $jdk25Dir = $match.FullName; break }
        }
    }

    if (-not $jdk25Dir) {
        Write-Host "[INFO] JDK 25 not found locally. Attempting installation via winget..." -ForegroundColor Yellow
        if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
            Fail-And-Prompt `
                -Reason "JDK 25 is missing and 'winget' is not available on this Windows version." `
                -ActionSteps @"
  1. Download and install Eclipse Temurin JDK 25 (Windows x64 MSI) from:
       https://adoptium.net/temurin/releases/?version=25
  2. Make sure 'Set JAVA_HOME variable' and 'Add to PATH' are enabled during setup.
"@
        }
        winget install --id EclipseAdoptium.Temurin.25.JDK --exact --accept-source-agreements --accept-package-agreements
        if ($LASTEXITCODE -ne 0) {
            Fail-And-Prompt `
                -Reason "winget could not automatically install EclipseAdoptium.Temurin.25.JDK." `
                -ActionSteps @"
  1. Download and install Eclipse Temurin JDK 25 manually from:
       https://adoptium.net/temurin/releases/?version=25
"@
        }
        foreach ($root in $searchRoots) {
            if (Test-Path $root) {
                $match = Get-ChildItem -Path $root -Filter "jdk-25*" -Directory -ErrorAction SilentlyContinue | Select-Object -First 1
                if ($match) { $jdk25Dir = $match.FullName; break }
            }
        }
    }

    if (-not $jdk25Dir) {
        Fail-And-Prompt `
            -Reason "JDK 25 was installed, but Windows has not registered its folder yet." `
            -ActionSteps "  Close this terminal, open a fresh PowerShell window, and rerun the script."
    }

    Write-Host "[INFO] Configuring JAVA_HOME and prepending JDK 25 to User PATH ($jdk25Dir)..." -ForegroundColor Yellow
    $env:JAVA_HOME = $jdk25Dir
    $env:Path      = "$jdk25Dir\bin;" + $env:Path
    [Environment]::SetEnvironmentVariable("JAVA_HOME", $jdk25Dir, "User")
    $userPath = [Environment]::GetEnvironmentVariable("Path", "User")
    if ($userPath -notlike "*$jdk25Dir\bin*") {
        [Environment]::SetEnvironmentVariable("Path", "$jdk25Dir\bin;$userPath", "User")
    }

    $activeMajor = Get-ActiveJavaMajor
    if ($activeMajor -ne 25) {
        Fail-And-Prompt `
            -Reason "PATH was updated for JDK 25, but this shell session still resolves an older JDK." `
            -ActionSteps "  Open a NEW PowerShell window so the updated PATH takes effect, then rerun the script."
    }
}

Write-Host "[OK] Active Java:  $(cmd /c "java -version 2>&1" | Select-Object -First 1)" -ForegroundColor Green
Write-Host "[OK] Active Javac: $(cmd /c "javac -version 2>&1")" -ForegroundColor Green

# ----------------------------------------------------------------------
# STAGE 3: Clone or Sync the OfferFlow Repository
# ----------------------------------------------------------------------
Write-Stage 3 "Repository Clone & Sync" "Clones OfferFlow from GitHub if missing, or pulls the latest commits on 'main' if already cloned."

if ((Test-Path ".git") -and ((git remote get-url origin 2>$null) -like "*OfferFlow*")) {
    $ProjectDir = (Get-Location).Path
    Write-Host "[OK] Already inside OfferFlow repository at: $ProjectDir" -ForegroundColor Green
} else {
    $ProjectDir = $DefaultDir
    if (-not (Test-Path $ProjectDir)) {
        Write-Host "[INFO] Cloning $RepoUrl into $ProjectDir..." -ForegroundColor Yellow
        git clone $RepoUrl $ProjectDir
        if ($LASTEXITCODE -ne 0) {
            Fail-And-Prompt `
                -Reason "Git failed to clone $RepoUrl (likely needs GitHub authentication or collaborator access)." `
                -ActionSteps @"
  1. Ensure you have accepted the collaborator invite to $RepoUrl.
  2. Sign in to GitHub in your browser or run:
       git ls-remote $RepoUrl
     to trigger the Git Credential Manager login prompt.
"@
        }
    }
    Set-Location $ProjectDir
    Write-Host "[OK] Working directory: $ProjectDir" -ForegroundColor Green
}

Write-Host "[INFO] Fetching and pulling latest changes from origin/main..." -ForegroundColor DarkGray
git pull --ff-only origin main
if ($LASTEXITCODE -ne 0) {
    Fail-And-Prompt `
        -Reason "Could not fast-forward 'main' from origin/main (you may have uncommitted changes or diverged commits)." `
        -ActionSteps @"
  1. Run 'git status' inside $ProjectDir to inspect local changes.
  2. Commit, stash, or rebase your changes, then rerun the script.
"@
}
Write-Host "[OK] Repository synced with origin/main." -ForegroundColor Green

# ----------------------------------------------------------------------
# STAGE 4: Verify Directory Layout & Download JUnit 5 Console JAR
# ----------------------------------------------------------------------
Write-Stage 4 "Project Structure & JUnit 5 Dependency" "Ensures src/main, src/test, out/, and lib/ exist and downloads JUnit 5 ($JUnitVersion) if not cached."

$dirs = @(
    "src\main\java\com\offerflow\core",
    "src\main\java\com\offerflow\app",
    "src\test\java\com\offerflow",
    "lib",
    "out\main",
    "out\test"
)
foreach ($d in $dirs) {
    New-Item -ItemType Directory -Force -Path $d | Out-Null
}

$JUnitJarPath = Join-Path "lib" $JUnitJarName
if (-not (Test-Path $JUnitJarPath)) {
    Write-Host "[INFO] Downloading $JUnitJarName from Maven Central..." -ForegroundColor Yellow
    try {
        Invoke-WebRequest -Uri $JUnitUrl -OutFile $JUnitJarPath
    } catch {
        Fail-And-Prompt `
            -Reason "Failed to download $JUnitJarName (check your internet connection)." `
            -ActionSteps "  Verify internet access or manually place $JUnitJarName inside '$ProjectDir\lib\'."
    }
}
Write-Host "[OK] JUnit 5 standalone JAR ready at: $JUnitJarPath" -ForegroundColor Green

# ----------------------------------------------------------------------
# STAGE 5: Compile Application & Test Sources (JDK 25)
# ----------------------------------------------------------------------
Write-Stage 5 "Compilation (Main + Test)" "Compiles all production classes into out/main and test classes into out/test using JDK 25."

$mainSources = Get-ChildItem -Recurse -Filter "*.java" "src\main\java"
if ($mainSources.Count -eq 0) {
    Fail-And-Prompt `
        -Reason "No .java files found under src\main\java." `
        -ActionSteps "  Ensure the repository cloned properly with src\main\java\com\offerflow\app\Main.java."
}

& javac -encoding UTF-8 -d "out\main" $mainSources.FullName
if ($LASTEXITCODE -ne 0) {
    Fail-And-Prompt `
        -Reason "Compilation of src\main\java failed." `
        -ActionSteps "  Fix the Java compiler errors printed above, then rerun the script."
}
Write-Host "[OK] Compiled $($mainSources.Count) main source file(s)." -ForegroundColor Green

$testSources = Get-ChildItem -Recurse -Filter "*.java" "src\test\java"
if ($testSources.Count -gt 0) {
    & javac -encoding UTF-8 -cp "out\main;$JUnitJarPath" -d "out\test" $testSources.FullName
    if ($LASTEXITCODE -ne 0) {
        Fail-And-Prompt `
            -Reason "Compilation of src\test\java failed." `
            -ActionSteps "  Fix the test compiler errors printed above, then rerun the script."
    }
    Write-Host "[OK] Compiled $($testSources.Count) test source file(s)." -ForegroundColor Green
}

# ----------------------------------------------------------------------
# STAGE 6: Run Console Smoke Execution & JUnit 5 Test Suite
# ----------------------------------------------------------------------
Write-Stage 6 "Smoke Run & JUnit 5 Execution" "Runs com.offerflow.app.Main to verify runtime startup, then executes all JUnit 5 tests."

Write-Host "--- Console App Output ---" -ForegroundColor Magenta
& java -cp "out\main" com.offerflow.app.Main
if ($LASTEXITCODE -ne 0) {
    Fail-And-Prompt `
        -Reason "com.offerflow.app.Main exited with a non-zero error code." `
        -ActionSteps "  Inspect the runtime stack trace above and rerun the script."
}

Write-Host ""
Write-Host "--- JUnit 5 Test Output ---" -ForegroundColor Magenta
& java -jar $JUnitJarPath execute --class-path "out\main;out\test" --scan-class-path
if ($LASTEXITCODE -ne 0) {
    Fail-And-Prompt `
        -Reason "One or more JUnit 5 tests failed." `
        -ActionSteps "  Review the failing test assertions above, fix the code, and rerun the script."
}

# ----------------------------------------------------------------------
# COMPLETE
# ----------------------------------------------------------------------
Write-Host ""
Write-Host "======================================================================" -ForegroundColor Green
Write-Host " ALL 6 STAGES PASSED! OfferFlow is ready on JDK 25." -ForegroundColor Green
Write-Host " Project folder : $ProjectDir" -ForegroundColor Green
Write-Host " Architecture   : Put pure domain logic in src\main\java\com\offerflow\core" -ForegroundColor Green
Write-Host "                  Wire dependencies in src\main\java\com\offerflow\app\Main.java" -ForegroundColor Green
Write-Host "======================================================================" -ForegroundColor Green
