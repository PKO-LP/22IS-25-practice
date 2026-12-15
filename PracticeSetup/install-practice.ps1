#requires -version 5.1
<#
  Automated Windows 10/11 x64 setup for Python/PostgreSQL practice.
  Run through START_INSTALL.bat as Administrator.

  PostgreSQL policy:
  - If localhost:5432 accepts postgres/Admin, the existing server is kept.
  - Otherwise existing PostgreSQL services are stopped and their data folders
    are MOVED to C:\PracticeSetupBackup before a clean PostgreSQL 16 install.
  - No backup folder is deleted by this script.
#>

[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$setupRoot = 'C:\PracticeSetup'
$downloadRoot = Join-Path $setupRoot 'downloads'
$practiceRoot = 'C:\Practice'
$backupRoot = 'C:\PracticeSetupBackup'
$logFile = Join-Path $setupRoot 'install.log'
$dbPassword = 'Admin'
$dbPort = 5432

$downloads = @{
    Python = @{
        Url  = 'https://www.python.org/ftp/python/3.12.9/python-3.12.9-amd64.exe'
        File = 'python-3.12.9-amd64.exe'
    }
    VSCode = @{
        Url  = 'https://code.visualstudio.com/sha/download?build=stable&os=win32-x64'
        File = 'VSCodeSetup-x64.exe'
    }
    Git = @{
        Url  = 'https://github.com/git-for-windows/git/releases/download/v2.47.1.windows.1/Git-2.47.1-64-bit.exe'
        File = 'Git-2.47.1-64-bit.exe'
    }
    PostgreSQL = @{
        Url  = 'https://get.enterprisedb.com/postgresql/postgresql-16.6-1-windows-x64.exe'
        File = 'postgresql-16.6-1-windows-x64.exe'
    }
    DrawIO = @{
        Url  = 'https://github.com/jgraph/drawio-desktop/releases/download/v24.7.17/draw.io-24.7.17-windows-installer.exe'
        File = 'draw.io-24.7.17-windows-installer.exe'
    }
}

function Write-Step([string]$Message) {
    Write-Host "`n==> $Message" -ForegroundColor Cyan
    Add-Content -LiteralPath $logFile -Value "[$(Get-Date -Format s)] $Message"
}

function Write-Log([string]$Message) {
    Write-Host $Message
    Add-Content -LiteralPath $logFile -Value "[$(Get-Date -Format s)] $Message"
}

function Invoke-External {
    param(
        [Parameter(Mandatory)][string]$FilePath,
        [string[]]$Arguments = @(),
        [int[]]$AllowedExitCodes = @(0)
    )
    Write-Log "RUN: $FilePath $($Arguments -join ' ')"
    $process = Start-Process -FilePath $FilePath -ArgumentList $Arguments -Wait -PassThru
    if ($AllowedExitCodes -notcontains $process.ExitCode) {
        throw "Command failed with exit code $($process.ExitCode): $FilePath"
    }
}

function Get-Download {
    param([Parameter(Mandatory)][hashtable]$Item)
    $target = Join-Path $downloadRoot $Item.File
    if (Test-Path -LiteralPath $target) {
        Write-Log "Using cached installer: $target"
        return $target
    }
    Write-Log "Downloading $($Item.Url)"
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        Invoke-WebRequest -UseBasicParsing -Uri $Item.Url -OutFile $target
    } catch {
        if (Get-Command curl.exe -ErrorAction SilentlyContinue) {
            Invoke-External -FilePath 'curl.exe' -Arguments @('-L','--fail','--retry','3','-o',$target,$Item.Url)
        } else {
            throw
        }
    }
    if (-not (Test-Path -LiteralPath $target) -or (Get-Item $target).Length -lt 100KB) {
        throw "Download is missing or too small: $target"
    }
    return $target
}

function Find-Python {
    $candidates = @(
        'C:\Program Files\Python312\python.exe',
        'C:\Program Files\Python313\python.exe',
        "$env:LOCALAPPDATA\Programs\Python\Python312\python.exe",
        "$env:LOCALAPPDATA\Programs\Python\Python313\python.exe"
    )
    foreach ($candidate in $candidates) {
        if (Test-Path -LiteralPath $candidate) { return $candidate }
    }
    $command = Get-Command python.exe -ErrorAction SilentlyContinue
    if ($command -and $command.Source -notlike '*WindowsApps*') { return $command.Source }
    return $null
}

function Find-Executable([string[]]$Candidates, [string]$CommandName) {
    foreach ($candidate in $Candidates) {
        if (Test-Path -LiteralPath $candidate) { return $candidate }
    }
    $command = Get-Command $CommandName -ErrorAction SilentlyContinue
    if ($command) { return $command.Source }
    return $null
}

function Get-PostgresServices {
    return @(Get-CimInstance Win32_Service | Where-Object {
        $_.Name -match '^postgresql' -or $_.DisplayName -match 'PostgreSQL'
    })
}

function Get-PostgresDataDirectory([string]$PathName) {
    if ($PathName -match '(?i)(?:-D|--pgdata)[= ]+"([^"]+)"') { return $Matches[1] }
    if ($PathName -match "(?i)(?:-D|--pgdata)[= ]+([^ ]+)") { return $Matches[1] }
    return $null
}

function Test-PostgresPassword {
    $psqlCandidates = Get-ChildItem 'C:\Program Files\PostgreSQL\*\bin\psql.exe' -ErrorAction SilentlyContinue |
        Sort-Object FullName -Descending
    $psql = $psqlCandidates | Select-Object -First 1
    if (-not $psql) { return $false }
    $previous = $env:PGPASSWORD
    try {
        $env:PGPASSWORD = $dbPassword
        & $psql.FullName -h localhost -p $dbPort -U postgres -d postgres -tAc 'SELECT 1' 2>$null | Out-Null
        return ($LASTEXITCODE -eq 0)
    } finally {
        $env:PGPASSWORD = $previous
    }
}

function Backup-And-DisableExistingPostgres {
    $services = Get-PostgresServices
    if ($services.Count -eq 0) { return }
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    New-Item -ItemType Directory -Force -Path $backupRoot | Out-Null

    foreach ($service in $services) {
        Write-Log "Stopping old PostgreSQL service: $($service.Name)"
        Stop-Service -Name $service.Name -Force -ErrorAction SilentlyContinue
    }
    Start-Sleep -Seconds 2

    foreach ($service in $services) {
        $dataPath = Get-PostgresDataDirectory $service.PathName
        if ($dataPath -and (Test-Path -LiteralPath $dataPath)) {
            $safeName = ($service.Name -replace '[^a-zA-Z0-9._-]','_')
            $destination = Join-Path $backupRoot "$stamp-$safeName-data"
            Write-Log "Moving old PostgreSQL data: $dataPath -> $destination"
            Move-Item -LiteralPath $dataPath -Destination $destination
        }
        Write-Log "Removing obsolete service registration: $($service.Name)"
        & sc.exe delete $service.Name | Out-Null
    }
    Start-Sleep -Seconds 2
}

function Install-PostgresFresh {
    Backup-And-DisableExistingPostgres
    # EDB installers may reuse the local Windows service account named postgres.
    # Give that service account a known policy-compliant password when it exists.
    & net.exe user postgres *> $null
    if ($LASTEXITCODE -eq 0) {
        & net.exe user postgres 'PracticeSvc_2026!' *> $null
        if ($LASTEXITCODE -ne 0) { throw 'Could not reset the local PostgreSQL service account password.' }
    }
    $installer = Get-Download $downloads.PostgreSQL
    $dataDir = 'C:\ProgramData\PostgreSQL\practice-data'
    if (Test-Path -LiteralPath $dataDir) {
        $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
        New-Item -ItemType Directory -Force -Path $backupRoot | Out-Null
        Move-Item -LiteralPath $dataDir -Destination (Join-Path $backupRoot "$stamp-practice-data")
    }
    $args = @(
        '--mode','unattended',
        '--unattendedmodeui','minimal',
        '--superpassword',$dbPassword,
        '--servicename','postgresql-practice',
        '--serviceaccount','postgres',
        '--servicepassword','PracticeSvc_2026!',
        '--serverport',"$dbPort",
        '--datadir',$dataDir,
        '--locale','C',
        '--enable-components','server,pgAdmin,commandlinetools'
    )
    Invoke-External -FilePath $installer -Arguments $args -AllowedExitCodes @(0,3010)
    Start-Service -Name 'postgresql-practice' -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 5
}

function Initialize-PracticeDatabase {
    $psql = Get-ChildItem 'C:\Program Files\PostgreSQL\*\bin\psql.exe' -ErrorAction Stop |
        Sort-Object FullName -Descending | Select-Object -First 1
    $previous = $env:PGPASSWORD
    try {
        $env:PGPASSWORD = $dbPassword
        $exists = & $psql.FullName -h localhost -p $dbPort -U postgres -d postgres -tAc "SELECT 1 FROM pg_database WHERE datname='practice_db'" 2>$null
        if ($LASTEXITCODE -ne 0) { throw 'PostgreSQL connection test failed.' }
        if (($exists | Out-String).Trim() -ne '1') {
            & $psql.FullName -h localhost -p $dbPort -U postgres -d postgres -v ON_ERROR_STOP=1 -c 'CREATE DATABASE practice_db'
            if ($LASTEXITCODE -ne 0) { throw 'Could not create practice_db.' }
        }
    } finally {
        $env:PGPASSWORD = $previous
    }
}

New-Item -ItemType Directory -Force -Path $setupRoot,$downloadRoot,$practiceRoot | Out-Null
Set-Content -LiteralPath $logFile -Value "Practice setup started: $(Get-Date -Format s)"
Start-Transcript -Path (Join-Path $setupRoot 'transcript.log') -Force | Out-Null

try {
    Write-Step 'Checking operating system and administrator rights'
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = [Security.Principal.WindowsPrincipal]$identity
    if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        throw 'Administrator rights are required. Run START_INSTALL.bat.'
    }
    $os = Get-CimInstance Win32_OperatingSystem
    if (-not [Environment]::Is64BitOperatingSystem) { throw 'Only 64-bit Windows is supported.' }
    if ([Environment]::OSVersion.Version.Major -lt 10) { throw 'Windows 10 or Windows 11 is required.' }
    Write-Log "Detected: $($os.Caption), build $($os.BuildNumber), x64"

    Write-Step 'Installing or reusing Python 3.12+'
    $python = Find-Python
    $pythonOk = $false
    if ($python) {
        $versionText = & $python -c 'import sys; print(f"{sys.version_info.major}.{sys.version_info.minor}")'
        $pythonOk = $versionText -in @('3.12','3.13')
        Write-Log "Found Python $versionText at $python"
    }
    if (-not $pythonOk) {
        $installer = Get-Download $downloads.Python
        Invoke-External -FilePath $installer -Arguments @(
            '/quiet','InstallAllUsers=1','PrependPath=1','Include_launcher=1',
            'InstallLauncherAllUsers=1','Include_test=0','Include_doc=0',
            'TargetDir=C:\Program Files\Python312'
        ) -AllowedExitCodes @(0,3010)
        $python = 'C:\Program Files\Python312\python.exe'
    }
    if (-not (Test-Path -LiteralPath $python)) { throw 'Python installation was not found.' }

    Write-Step 'Creating shared virtual environment and installing Python libraries'
    $venv = Join-Path $practiceRoot '.venv'
    if (-not (Test-Path (Join-Path $venv 'Scripts\python.exe'))) {
        & $python -m venv $venv
        if ($LASTEXITCODE -ne 0) { throw 'Could not create Python virtual environment.' }
    }
    $venvPython = Join-Path $venv 'Scripts\python.exe'
    & $venvPython -m pip install --disable-pip-version-check --upgrade pip
    if ($LASTEXITCODE -ne 0) { throw 'Could not upgrade pip.' }
    & $venvPython -m pip install --disable-pip-version-check PySide6 'psycopg[binary]' openpyxl python-docx Pillow pytest PyInstaller
    if ($LASTEXITCODE -ne 0) { throw 'Could not install required Python packages.' }

    Write-Step 'Installing or reusing Visual Studio Code'
    $code = Find-Executable @(
        'C:\Program Files\Microsoft VS Code\bin\code.cmd',
        "$env:LOCALAPPDATA\Programs\Microsoft VS Code\bin\code.cmd"
    ) 'code.cmd'
    if (-not $code) {
        $installer = Get-Download $downloads.VSCode
        Invoke-External -FilePath $installer -Arguments @(
            '/VERYSILENT','/NORESTART','/MERGETASKS=!runcode,addcontextmenufiles,addcontextmenufolders,addtopath',
            '/ALLUSERS'
        ) -AllowedExitCodes @(0,3010)
        $code = 'C:\Program Files\Microsoft VS Code\bin\code.cmd'
    }
    if (Test-Path -LiteralPath $code) {
        & $code --install-extension ms-python.python --force
        if ($LASTEXITCODE -ne 0) { Write-Log 'WARNING: VS Code Python extension could not be installed.' }
    }

    Write-Step 'Installing or reusing Git'
    $git = Find-Executable @('C:\Program Files\Git\cmd\git.exe') 'git.exe'
    if (-not $git) {
        $installer = Get-Download $downloads.Git
        Invoke-External -FilePath $installer -Arguments @('/VERYSILENT','/NORESTART','/NOCANCEL','/SP-') -AllowedExitCodes @(0,3010)
    }

    Write-Step 'Checking PostgreSQL and resetting an inaccessible cluster when necessary'
    if (-not (Test-PostgresPassword)) {
        Write-Log 'No usable PostgreSQL server with postgres/Admin was found. A clean cluster will be installed.'
        Install-PostgresFresh
    } else {
        Write-Log 'Existing PostgreSQL accepts postgres/Admin; keeping it.'
    }
    if (-not (Test-PostgresPassword)) { throw 'PostgreSQL did not accept the configured password after setup.' }
    Initialize-PracticeDatabase

    Write-Step 'Installing draw.io Desktop when missing'
    $drawio = Find-Executable @(
        'C:\Program Files\draw.io\draw.io.exe',
        "$env:LOCALAPPDATA\Programs\draw.io\draw.io.exe"
    ) 'draw.io.exe'
    if (-not $drawio) {
        try {
            $installer = Get-Download $downloads.DrawIO
            Invoke-External -FilePath $installer -Arguments @('/S','/allusers') -AllowedExitCodes @(0,3010)
        } catch {
            Write-Log "WARNING: draw.io installation skipped: $($_.Exception.Message)"
        }
    }

    Write-Step 'Writing configuration, requirements and verification files'
    @"
HOST=localhost
PORT=$dbPort
DATABASE=practice_db
USER=postgres
PASSWORD=$dbPassword
"@ | Set-Content -LiteralPath (Join-Path $practiceRoot 'database.env') -Encoding UTF8

    & $venvPython -m pip freeze | Set-Content -LiteralPath (Join-Path $practiceRoot 'requirements.lock.txt') -Encoding UTF8

    @'
import sys
import PySide6
import psycopg
import openpyxl
import docx
from PIL import Image

with psycopg.connect(
    host="localhost", port=5432, dbname="practice_db",
    user="postgres", password="Admin"
) as connection:
    with connection.cursor() as cursor:
        cursor.execute("SELECT version()")
        postgres_version = cursor.fetchone()[0]

print("Python:", sys.version)
print("PySide6:", PySide6.__version__)
print("PostgreSQL:", postgres_version)
print("ENVIRONMENT_OK")
'@ | Set-Content -LiteralPath (Join-Path $practiceRoot 'verify_environment.py') -Encoding UTF8

    & $venvPython (Join-Path $practiceRoot 'verify_environment.py') *>&1 |
        Tee-Object -FilePath (Join-Path $setupRoot 'verification.txt')
    if ($LASTEXITCODE -ne 0) { throw 'Final environment verification failed.' }

    & icacls.exe $practiceRoot /grant '*S-1-5-32-545:(OI)(CI)M' /T /C | Out-Null

    Write-Step 'Installation completed successfully'
    Write-Log "Practice folder: $practiceRoot"
    Write-Log 'PostgreSQL login: postgres'
    Write-Log "PostgreSQL password: $dbPassword"
    Write-Log 'Database: practice_db'
    Write-Host "`nREADY. PostgreSQL login: postgres, password: Admin" -ForegroundColor Green
    exit 0
} catch {
    Write-Host "`nERROR: $($_.Exception.Message)" -ForegroundColor Red
    Add-Content -LiteralPath $logFile -Value "[$(Get-Date -Format s)] ERROR: $($_.Exception.ToString())"
    exit 1
} finally {
    Stop-Transcript -ErrorAction SilentlyContinue | Out-Null
}
