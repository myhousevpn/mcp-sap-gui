<#
.SYNOPSIS
    Installs the MCP SAP GUI server on Windows and registers it with your AI clients.

.DESCRIPTION
    1. Installs uv (https://docs.astral.sh/uv/) if it is missing.
    2. Installs the server as the program mcp-sap-gui.exe with "uv tool install":
       from the folder this script is in when that is a copy of the repository,
       else from GitHub (myhousevpn/mcp-sap-gui).
    3. Checks that the installed server starts.
    4. Adds the server ("sap-gui") to the MCP configuration of the clients it
       finds: Claude desktop app, Claude Code, Codex, Cursor, Windsurf / Devin,
       VS Code (GitHub Copilot), Cline, Gemini CLI, Google Antigravity.
       Every configuration file it changes is backed up first (*.bak-<time>).

    Run it again to update. Close your AI clients first: a running server keeps
    its files locked.

.PARAMETER Client
    Which clients to configure: auto (default: every client found on this PC),
    none, or one or more of claude-desktop, claude-code, codex, cursor,
    windsurf, vscode, cline, gemini, antigravity. Comma-separated also works.

.PARAMETER AutoSave
    Start the server with --auto-save: saves are sent without asking anyone.
    Test systems only.

.PARAMETER ReadOnly
    Start the server with --read-only: the assistant can only read.

.PARAMETER NoWindowsDialog
    Start the server with --no-windows-dialog.

.PARAMETER ServerArgs
    Further server options, one per element, e.g. -ServerArgs '--audit-log','C:\sap\audit.jsonl'

.PARAMETER Source
    Install from this folder or URL instead (a copy of the repository, or a
    package URL such as a GitHub ZIP).

.PARAMETER Branch
    The GitHub branch to install when installing from GitHub (default: master).

.PARAMETER Extras
    Package extras (default: screenshots,apps).

.PARAMETER StopRunning
    Stop running copies of the server before installing, instead of stopping
    with an error.

.PARAMETER Uninstall
    Remove the server from the clients and uninstall it.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -Command "irm https://raw.githubusercontent.com/myhousevpn/mcp-sap-gui/master/install.ps1 | iex"

.EXAMPLE
    .\install.ps1 -Client claude-desktop,cursor -AutoSave

.EXAMPLE
    .\install.ps1 -Uninstall
#>
param(
    [string[]] $Client = @('auto'),
    [switch] $AutoSave,
    [switch] $ReadOnly,
    [switch] $NoWindowsDialog,
    [string[]] $ServerArgs = @(),
    [string] $Source = '',
    [string] $Branch = 'master',
    [string] $Extras = 'screenshots,apps',
    [switch] $StopRunning,
    [switch] $Uninstall
)

# This file must stay ASCII: Windows PowerShell 5.1 reads a file without a
# byte order mark in the ANSI code page. It never calls "exit": run through
# "irm | iex" that would close the user's PowerShell window.

$SapGuiMcpRepo = 'https://github.com/myhousevpn/mcp-sap-gui'
$SapGuiMcpPackage = 'mcp-sap-gui'
$SapGuiMcpServerName = 'sap-gui'
$SapGuiMcpClients = @('claude-desktop', 'claude-code', 'codex', 'cursor', 'windsurf',
                      'vscode', 'cline', 'gemini', 'antigravity')

# ---------------------------------------------------------------------------
# Output
# ---------------------------------------------------------------------------

function Write-SapStep([string] $Text) { Write-Host ''; Write-Host "==> $Text" -ForegroundColor Cyan }
function Write-SapOk([string] $Text) { Write-Host "    OK   $Text" -ForegroundColor Green }
function Write-SapInfo([string] $Text) { Write-Host "         $Text" }
function Write-SapWarn([string] $Text) { Write-Host "    !    $Text" -ForegroundColor Yellow }

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

function Find-SapCommand([string] $Name) {
    $found = Get-Command -Name $Name -CommandType Application -ErrorAction SilentlyContinue |
        Select-Object -First 1
    if ($found) { return $found.Path }
    return $null
}

function Invoke-SapNative {
    # Runs a program, returns its exit code and output (stdout and stderr).
    # Never throws for a non-zero exit code or for text on stderr.
    param([string] $FilePath, [string[]] $ArgumentList = @(), [switch] $StdoutOnly)
    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        if ($StdoutOnly) {
            $lines = & $FilePath @ArgumentList 2>$null
        } else {
            $lines = & $FilePath @ArgumentList 2>&1 | ForEach-Object { "$_" }
        }
        $code = $LASTEXITCODE
    } catch {
        $lines = @("$_")
        $code = -1
    } finally {
        $ErrorActionPreference = $previous
    }
    return [pscustomobject]@{
        ExitCode = $code
        Output   = (@($lines) | ForEach-Object { "$_" }) -join [Environment]::NewLine
    }
}

function Update-SapSessionPath {
    # Picks up PATH changes made by installers, plus the folders uv uses.
    $parts = @()
    foreach ($scope in @('Machine', 'User')) {
        $value = [Environment]::GetEnvironmentVariable('Path', $scope)
        if ($value) { $parts += $value -split ';' }
    }
    if ($env:USERPROFILE) { $parts += (Join-Path $env:USERPROFILE '.local\bin') }
    if ($env:LOCALAPPDATA) { $parts += (Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Links') }
    $all = @($env:Path -split ';') + $parts
    $seen = @{}
    $unique = foreach ($entry in $all) {
        $key = "$entry".Trim().TrimEnd('\').ToLowerInvariant()
        if ($key -and -not $seen.ContainsKey($key)) { $seen[$key] = $true; "$entry".Trim() }
    }
    $env:Path = @($unique) -join ';'
}

function Get-SapTimestamp { return (Get-Date).ToString('yyyyMMdd-HHmmss') }

function Save-SapBackup([string] $Path) {
    if (Test-Path -LiteralPath $Path) {
        $backup = '{0}.bak-{1}' -f $Path, (Get-SapTimestamp)
        Copy-Item -LiteralPath $Path -Destination $backup -Force
        return $backup
    }
    return $null
}

function Write-SapTextFile([string] $Path, [string] $Text) {
    # UTF-8 without a byte order mark: some clients cannot read JSON with one.
    $folder = Split-Path -Parent $Path
    if ($folder -and -not (Test-Path -LiteralPath $folder)) {
        New-Item -ItemType Directory -Path $folder -Force | Out-Null
    }
    $encoding = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Path, $Text, $encoding)
}

# ---------------------------------------------------------------------------
# JSON configuration files
# ---------------------------------------------------------------------------

function Read-SapJsonFile([string] $Path) {
    # The parsed object, or $null when the file does not exist or is empty.
    if (-not (Test-Path -LiteralPath $Path)) { return $null }
    $text = [System.IO.File]::ReadAllText($Path)
    if (-not $text.Trim()) { return $null }
    try {
        $parsed = $text | ConvertFrom-Json -ErrorAction Stop
    } catch {
        throw ('{0} is not plain JSON (it may contain comments), so it was not changed' -f $Path)
    }
    if ($null -eq $parsed -or $parsed -is [System.Array] -or $parsed -is [string] -or
            $parsed -is [System.ValueType]) {
        throw ('{0} does not hold a JSON object, so it was not changed' -f $Path)
    }
    return $parsed
}

function Test-SapJsonObject($Value) {
    return -not ($null -eq $Value -or $Value -is [System.Array] -or $Value -is [string] -or
                 $Value -is [System.ValueType])
}

function Set-SapJsonServer {
    # Adds (or with -Remove: removes) the server under RootKey in a JSON file.
    # Returns 'written', 'removed' or 'absent'.
    param([string] $Path, [string] $RootKey, $Entry, [switch] $Remove)
    $config = Read-SapJsonFile $Path
    if ($null -eq $config) {
        if ($Remove) { return 'absent' }
        $config = New-Object -TypeName PSObject
    }
    $names = @($config.PSObject.Properties | ForEach-Object { $_.Name })
    if ($names -notcontains $RootKey) {
        if ($Remove) { return 'absent' }
        $config | Add-Member -NotePropertyName $RootKey -NotePropertyValue (New-Object -TypeName PSObject)
    }
    $servers = $config.$RootKey
    if ($null -eq $servers) {
        if ($Remove) { return 'absent' }
        $servers = New-Object -TypeName PSObject
        $config.$RootKey = $servers
    }
    if (-not (Test-SapJsonObject $servers)) {
        throw ('"{0}" in {1} is not a JSON object, so the file was not changed' -f $RootKey, $Path)
    }
    $serverNames = @($servers.PSObject.Properties | ForEach-Object { $_.Name })
    if ($Remove) {
        if ($serverNames -notcontains $SapGuiMcpServerName) { return 'absent' }
        $servers.PSObject.Properties.Remove($SapGuiMcpServerName)
        $result = 'removed'
    } else {
        $servers | Add-Member -NotePropertyName $SapGuiMcpServerName -NotePropertyValue $Entry -Force
        $result = 'written'
    }
    $backup = Save-SapBackup $Path
    if ($backup) { Write-SapInfo ('backup: {0}' -f $backup) }
    Write-SapTextFile $Path (ConvertTo-Json -InputObject $config -Depth 32)
    return $result
}

function New-SapServerEntry([string] $Exe, [string[]] $Options, [string] $Kind) {
    $entry = New-Object -TypeName PSObject
    if ($Kind -eq 'vscode') { $entry | Add-Member -NotePropertyName 'type' -NotePropertyValue 'stdio' }
    $entry | Add-Member -NotePropertyName 'command' -NotePropertyValue $Exe
    $entry | Add-Member -NotePropertyName 'args' -NotePropertyValue ([object[]] @($Options))
    if ($Kind -eq 'gemini') { $entry | Add-Member -NotePropertyName 'timeout' -NotePropertyValue 300000 }
    if ($Kind -eq 'cline') { $entry | Add-Member -NotePropertyName 'disabled' -NotePropertyValue $false }
    return $entry
}

function Get-SapJsonTargets {
    # One row per configuration file: client, file, root key, entry kind, and
    # whether the client seems to be installed here.
    $userHome = $env:USERPROFILE
    $appData = $env:APPDATA
    $targets = New-Object System.Collections.Generic.List[object]

    $add = {
        param($Name, $Label, $Path, $RootKey, $Kind, $Present)
        $targets.Add([pscustomobject]@{
            Client = $Name; Label = $Label; Path = $Path; RootKey = $RootKey
            Kind = $Kind; Present = [bool]$Present
        })
    }

    if ($appData) {
        $claudeDir = Join-Path $appData 'Claude'
        & $add 'claude-desktop' 'Claude desktop app' (Join-Path $claudeDir 'claude_desktop_config.json') 'mcpServers' 'plain' (Test-Path -LiteralPath $claudeDir)
    }
    if ($env:LOCALAPPDATA) {
        # The Microsoft Store version keeps its files in its package folder.
        $packages = Join-Path $env:LOCALAPPDATA 'Packages'
        if (Test-Path -LiteralPath $packages) {
            foreach ($package in @(Get-ChildItem -LiteralPath $packages -Directory -Filter 'Claude_*' -ErrorAction SilentlyContinue)) {
                $storeDir = Join-Path $package.FullName 'LocalCache\Roaming\Claude'
                if (Test-Path -LiteralPath $storeDir) {
                    & $add 'claude-desktop' 'Claude desktop app (Store)' (Join-Path $storeDir 'claude_desktop_config.json') 'mcpServers' 'plain' $true
                }
            }
        }
    }
    if ($userHome) {
        $cursorDir = Join-Path $userHome '.cursor'
        & $add 'cursor' 'Cursor' (Join-Path $cursorDir 'mcp.json') 'mcpServers' 'plain' (Test-Path -LiteralPath $cursorDir)

        $windsurfDir = Join-Path $userHome '.codeium\windsurf'
        $devinDir = Join-Path $userHome '.config\devin'
        $windsurfPresent = Test-Path -LiteralPath $windsurfDir
        $devinPresent = Test-Path -LiteralPath $devinDir
        & $add 'windsurf' 'Windsurf' (Join-Path $windsurfDir 'mcp_config.json') 'mcpServers' 'plain' $windsurfPresent
        if ($devinPresent) {
            & $add 'windsurf' 'Devin Desktop' (Join-Path $devinDir 'mcp_config.json') 'mcpServers' 'plain' $true
        }

        $geminiDir = Join-Path $userHome '.gemini'
        & $add 'gemini' 'Gemini CLI' (Join-Path $geminiDir 'settings.json') 'mcpServers' 'gemini' (Test-Path -LiteralPath $geminiDir)

        $antigravityDir = Join-Path $geminiDir 'config'
        & $add 'antigravity' 'Google Antigravity' (Join-Path $antigravityDir 'mcp_config.json') 'mcpServers' 'plain' (Test-Path -LiteralPath $antigravityDir)
    }
    if ($appData) {
        $codeUser = Join-Path $appData 'Code\User'
        & $add 'vscode' 'VS Code (GitHub Copilot)' (Join-Path $codeUser 'mcp.json') 'servers' 'vscode' (Test-Path -LiteralPath $codeUser)

        $clineDir = Join-Path $codeUser 'globalStorage\saoudrizwan.claude-dev'
        & $add 'cline' 'Cline' (Join-Path $clineDir 'settings\cline_mcp_settings.json') 'mcpServers' 'cline' (Test-Path -LiteralPath $clineDir)
    }
    return $targets.ToArray()
}

# ---------------------------------------------------------------------------
# Clients with their own command line
# ---------------------------------------------------------------------------

function Set-SapClaudeCode([string] $Exe, [string[]] $Options, [switch] $Remove) {
    $claude = Find-SapCommand 'claude'
    if (-not $claude) { return 'not found' }
    $null = Invoke-SapNative $claude @('mcp', 'remove', $SapGuiMcpServerName, '--scope', 'user')
    if ($Remove) { return 'removed' }
    $arguments = @('mcp', 'add', $SapGuiMcpServerName, '--scope', 'user', '--', $Exe) + @($Options)
    $result = Invoke-SapNative $claude $arguments
    if ($result.ExitCode -ne 0) { throw ('claude mcp add failed: {0}' -f $result.Output) }
    return 'written'
}

function Set-SapCodexTimeout {
    # Codex stops waiting for a tool after 60 s by default; a save question
    # needs longer. Adds tool_timeout_sec to the server's section.
    $codexHome = $env:CODEX_HOME
    if (-not $codexHome) { $codexHome = Join-Path $env:USERPROFILE '.codex' }
    $path = Join-Path $codexHome 'config.toml'
    if (-not (Test-Path -LiteralPath $path)) { return $false }
    $text = [System.IO.File]::ReadAllText($path)
    $header = [regex]::Match($text, '(?m)^\[mcp_servers\.(?:sap-gui|"sap-gui")\][ \t]*\r?\n')
    if (-not $header.Success) { return $false }
    $rest = $text.Substring($header.Index + $header.Length)
    $next = [regex]::Match($rest, '(?m)^[ \t]*\[')
    if ($next.Success) { $section = $rest.Substring(0, $next.Index) } else { $section = $rest }
    if ($section -match '(?m)^[ \t]*tool_timeout_sec[ \t]*=') { return $true }
    if ($header.Value.EndsWith("`r`n")) { $newline = "`r`n" } else { $newline = "`n" }
    $text = $text.Insert($header.Index + $header.Length, 'tool_timeout_sec = 300' + $newline)
    $null = Save-SapBackup $path
    Write-SapTextFile $path $text
    return $true
}

function Set-SapCodex([string] $Exe, [string[]] $Options, [switch] $Remove) {
    $codex = Find-SapCommand 'codex'
    if (-not $codex) { return 'not found' }
    $null = Invoke-SapNative $codex @('mcp', 'remove', $SapGuiMcpServerName)
    if ($Remove) { return 'removed' }
    $arguments = @('mcp', 'add', $SapGuiMcpServerName, '--', $Exe) + @($Options)
    $result = Invoke-SapNative $codex $arguments
    if ($result.ExitCode -ne 0) { throw ('codex mcp add failed: {0}' -f $result.Output) }
    if (-not (Set-SapCodexTimeout)) {
        Write-SapWarn 'Add "tool_timeout_sec = 300" to [mcp_servers.sap-gui] in your Codex config.toml'
    }
    return 'written'
}

# ---------------------------------------------------------------------------
# Steps
# ---------------------------------------------------------------------------

function Resolve-SapClients([string[]] $Requested) {
    $names = @($Requested | ForEach-Object { "$_" -split '[,; ]+' } |
        ForEach-Object { $_.Trim().ToLowerInvariant() } | Where-Object { $_ })
    if ($names.Count -eq 0) { $names = @('auto') }
    foreach ($name in $names) {
        if ((@('auto', 'none') + $SapGuiMcpClients) -notcontains $name) {
            throw ('Unknown client "{0}". Use auto, none, or: {1}' -f $name, ($SapGuiMcpClients -join ', '))
        }
    }
    if ($names -contains 'none') { return @() }
    if ($names -contains 'auto') { return @('auto') }
    return $names
}

function Install-SapUv {
    $uv = Find-SapCommand 'uv'
    if ($uv) { Write-SapOk ('uv found: {0}' -f $uv); return $uv }

    Write-SapInfo 'uv is not installed; installing it'
    $winget = Find-SapCommand 'winget'
    if ($winget) {
        $result = Invoke-SapNative $winget @('install', '--id=astral-sh.uv', '-e', '--silent',
            '--accept-source-agreements', '--accept-package-agreements')
        Update-SapSessionPath
        $uv = Find-SapCommand 'uv'
        if (-not $uv) { Write-SapWarn ('winget did not install uv: {0}' -f $result.Output) }
    }
    if (-not $uv) {
        # uv's own installer, in a child PowerShell so that nothing in it can
        # close this window.
        $shell = (Get-Process -Id $PID).Path
        $result = Invoke-SapNative $shell @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command',
            'irm https://astral.sh/uv/install.ps1 | iex')
        Update-SapSessionPath
        $uv = Find-SapCommand 'uv'
        if (-not $uv) {
            throw ('uv could not be installed: {0}{1}Install it by hand (https://docs.astral.sh/uv/) and run this script again.' -f $result.Output, [Environment]::NewLine)
        }
    }
    Write-SapOk ('uv installed: {0}' -f $uv)
    return $uv
}

function Resolve-SapSource([string] $Requested, [string] $BranchName) {
    if ($Requested) {
        if ($Requested -match '^(https?|file)://' -or $Requested -match '^git\+') {
            return [pscustomobject]@{ Kind = 'url'; Value = $Requested }
        }
        $folder = (Resolve-Path -LiteralPath $Requested -ErrorAction Stop).Path
        return [pscustomobject]@{ Kind = 'folder'; Value = $folder }
    }
    if ($PSScriptRoot) {
        $project = Join-Path $PSScriptRoot 'pyproject.toml'
        if ((Test-Path -LiteralPath $project) -and
                (Select-String -LiteralPath $project -Pattern '^name = "mcp-sap-gui"' -Quiet)) {
            return [pscustomobject]@{ Kind = 'folder'; Value = $PSScriptRoot }
        }
    }
    return [pscustomobject]@{
        Kind  = 'url'
        Value = ('{0}/archive/refs/heads/{1}.zip' -f $SapGuiMcpRepo, $BranchName)
    }
}

function Get-SapToolBin([string] $Uv) {
    $result = Invoke-SapNative $Uv @('tool', 'dir', '--bin') -StdoutOnly
    $line = @($result.Output -split "`r?`n" | Where-Object { $_.Trim() }) | Select-Object -Last 1
    if ($result.ExitCode -eq 0 -and $line) { return $line.Trim() }
    return (Join-Path $env:USERPROFILE '.local\bin')
}

function Get-SapToolDir([string] $Uv) {
    $result = Invoke-SapNative $Uv @('tool', 'dir') -StdoutOnly
    $line = @($result.Output -split "`r?`n" | Where-Object { $_.Trim() }) | Select-Object -Last 1
    if ($result.ExitCode -eq 0 -and $line) { return $line.Trim() }
    return $null
}

function Stop-SapRunningServer([string] $Uv, [switch] $Force) {
    # A running server keeps its files locked; the update would fail with
    # "Access is denied".
    $running = @(Get-Process -Name $SapGuiMcpPackage -ErrorAction SilentlyContinue)
    $toolDir = Get-SapToolDir $Uv
    if ($toolDir) {
        $prefix = (Join-Path $toolDir $SapGuiMcpPackage).ToLowerInvariant()
        $running += @(Get-Process -Name 'python', 'pythonw' -ErrorAction SilentlyContinue | Where-Object {
            $processPath = $null
            try { $processPath = $_.Path } catch { $processPath = $null }
            $processPath -and $processPath.ToLowerInvariant().StartsWith($prefix)
        })
    }
    if ($running.Count -eq 0) { return }
    if (-not $Force) {
        throw ('The SAP GUI MCP server is running ({0} process(es)). Close your AI clients first (Claude desktop app: right-click its tray icon, Quit), or run this script again with -StopRunning.' -f $running.Count)
    }
    Write-SapInfo ('stopping {0} running server process(es)' -f $running.Count)
    $running | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2
}

function Install-SapServer([string] $Uv, $From, [string] $ExtrasList) {
    if ($ExtrasList) { $suffix = '[{0}]' -f $ExtrasList } else { $suffix = '' }
    if ($From.Kind -eq 'folder') {
        Write-SapInfo ('from the folder {0}' -f $From.Value)
        Push-Location -LiteralPath $From.Value
        try {
            $result = Invoke-SapNative $Uv @('tool', 'install', '--reinstall', ('.{0}' -f $suffix))
        } finally {
            Pop-Location
        }
    } else {
        Write-SapInfo ('from {0}' -f $From.Value)
        $spec = '{0}{1} @ {2}' -f $SapGuiMcpPackage, $suffix, $From.Value
        $result = Invoke-SapNative $Uv @('tool', 'install', '--reinstall', $spec)
    }
    if ($result.ExitCode -ne 0) {
        Write-Host $result.Output
        if ($result.Output -match 'Access is denied|os error 5|being used by another process') {
            throw 'The installation failed because a running server holds its files. Close your AI clients (or use -StopRunning) and run this script again.'
        }
        throw ('uv tool install failed (exit code {0}); its output is above.' -f $result.ExitCode)
    }
}

function Test-SapServer([string] $Exe) {
    if (-not (Test-Path -LiteralPath $Exe)) {
        throw ('The installed server was not found at {0}' -f $Exe)
    }
    $result = Invoke-SapNative $Exe @('--help')
    if ($result.ExitCode -ne 0) {
        Write-Host $result.Output
        throw ('The installed server does not start (exit code {0}); its output is above.' -f $result.ExitCode)
    }
    if ($result.Output -notmatch '--auto-save') {
        throw 'The installed server is not this fork (it has no --auto-save option). Uninstall other copies (uv tool uninstall mcp-sap-gui) and run this script again.'
    }
}

function Test-SapGuiSetup {
    # Information only: SAP GUI and its scripting option on this PC.
    $candidates = @()
    if (${env:ProgramFiles(x86)}) { $candidates += Join-Path ${env:ProgramFiles(x86)} 'SAP\FrontEnd\SAPgui\saplogon.exe' }
    if ($env:ProgramFiles) { $candidates += Join-Path $env:ProgramFiles 'SAP\FrontEnd\SAPgui\saplogon.exe' }
    $logon = $candidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    if ($logon) { Write-SapOk ('SAP GUI found: {0}' -f $logon) }
    else { Write-SapWarn 'SAP GUI for Windows was not found in its usual folder (fine if it is installed elsewhere).' }

    $key = 'HKCU:\Software\SAP\SAPGUI Front\SAP Frontend Server\Security'
    $setting = Get-ItemProperty -Path $key -Name 'UserScripting' -ErrorAction SilentlyContinue
    if ($setting -and $setting.UserScripting -eq 0) {
        Write-SapWarn 'SAP GUI Scripting looks disabled: SAP GUI Options > Accessibility & Scripting > Scripting > Enable scripting.'
    }
}

function Show-SapSnippet([string] $Exe, [string[]] $Options) {
    $snippet = [pscustomobject]@{
        mcpServers = [pscustomobject]@{
            'sap-gui' = (New-SapServerEntry $Exe $Options 'plain')
        }
    }
    Write-Host ''
    Write-Host 'For any other MCP client, use this configuration:'
    Write-Host (ConvertTo-Json -InputObject $snippet -Depth 8)
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

function Invoke-SapGuiMcpInstall {
    $ErrorActionPreference = 'Stop'
    if ($env:OS -ne 'Windows_NT') {
        throw 'This installer is for Windows: the server drives SAP GUI for Windows.'
    }
    if ($PSVersionTable.PSVersion.Major -lt 6) {
        # Windows PowerShell 5.1 writes arrays as {"value": [...], "Count": n}
        # unless this type data is removed.
        Remove-TypeData -TypeName System.Array -ErrorAction SilentlyContinue
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor
            [Net.SecurityProtocolType]::Tls12
    }

    $clients = @(Resolve-SapClients $Client)
    $options = New-Object System.Collections.Generic.List[string]
    if ($AutoSave) { $options.Add('--auto-save') }
    if ($ReadOnly) { $options.Add('--read-only') }
    if ($NoWindowsDialog) { $options.Add('--no-windows-dialog') }
    foreach ($option in $ServerArgs) { if ($option) { $options.Add($option) } }
    $serverOptions = $options.ToArray()

    Update-SapSessionPath
    Write-SapStep 'Checking uv'
    $uv = Install-SapUv
    $bin = Get-SapToolBin $uv
    $exe = Join-Path $bin ('{0}.exe' -f $SapGuiMcpPackage)
    $report = New-Object System.Collections.Generic.List[object]

    if (-not $Uninstall) {
        Write-SapStep 'Installing the MCP SAP GUI server (this can take a minute)'
        Stop-SapRunningServer $uv -Force:$StopRunning
        $from = Resolve-SapSource $Source $Branch
        Install-SapServer $uv $from $Extras
        Write-SapStep 'Checking the installed server'
        Test-SapServer $exe
        Write-SapOk $exe
        Write-SapStep 'Checking SAP GUI'
        Test-SapGuiSetup
    }

    if ($clients.Count -gt 0) {
        if ($Uninstall) { Write-SapStep 'Removing the server from your AI clients' }
        else { Write-SapStep 'Adding the server to your AI clients' }
        $auto = $clients -contains 'auto'

        foreach ($target in @(Get-SapJsonTargets)) {
            $wanted = ($auto -and ($target.Present -or $Uninstall)) -or ($clients -contains $target.Client)
            if (-not $wanted) { continue }
            # A client asked for by name gets its file even when it is not
            # installed yet; auto only touches clients found here.
            try {
                $entry = New-SapServerEntry $exe $serverOptions $target.Kind
                $state = Set-SapJsonServer -Path $target.Path -RootKey $target.RootKey -Entry $entry -Remove:$Uninstall
                if ($state -ne 'absent') {
                    Write-SapOk ('{0}: {1} ({2})' -f $target.Label, $state, $target.Path)
                    $report.Add($target.Label)
                }
            } catch {
                Write-SapWarn ('{0}: {1}' -f $target.Label, $_.Exception.Message)
            }
        }

        foreach ($cliName in @('claude-code', 'codex')) {
            if (-not ($auto -or ($clients -contains $cliName))) { continue }
            if ($cliName -eq 'claude-code') { $label = 'Claude Code' } else { $label = 'Codex CLI' }
            try {
                if ($cliName -eq 'claude-code') {
                    $state = Set-SapClaudeCode $exe $serverOptions -Remove:$Uninstall
                } else {
                    $state = Set-SapCodex $exe $serverOptions -Remove:$Uninstall
                }
                if ($state -eq 'not found') {
                    if (-not $auto) { Write-SapWarn ('{0}: its command was not found on PATH' -f $label) }
                } else {
                    Write-SapOk ('{0}: {1}' -f $label, $state)
                    $report.Add($label)
                }
            } catch {
                Write-SapWarn ('{0}: {1}' -f $label, $_.Exception.Message)
            }
        }
        if ($report.Count -eq 0) {
            if ($Uninstall) { Write-SapInfo 'No client had the server configured.' }
            else { Write-SapInfo 'No client was found on this PC. Use the configuration below.' }
        }
    }

    if ($Uninstall) {
        Write-SapStep 'Uninstalling the server'
        Stop-SapRunningServer $uv -Force:$StopRunning
        $result = Invoke-SapNative $uv @('tool', 'uninstall', $SapGuiMcpPackage)
        if ($result.ExitCode -eq 0) { Write-SapOk 'uninstalled' }
        else { Write-SapInfo $result.Output }
        Write-Host ''
        Write-Host 'Done. Restart your AI clients.' -ForegroundColor Green
        return
    }

    Show-SapSnippet $exe $serverOptions
    Write-Host ''
    Write-Host 'Done.' -ForegroundColor Green
    Write-Host 'Next:'
    Write-Host '  1. Quit and restart your AI clients (Claude desktop app: tray icon > Quit).'
    Write-Host '  2. Log on to SAP in SAP Logon.'
    Write-Host '  3. Ask: "Connect to my open SAP session and tell me what system I am on."'
    Write-Host ('Update later: run this script again. Uninstall: run it with -Uninstall.')
    Write-Host ('Help: {0}/blob/master/docs/GETTING_STARTED.md' -f $SapGuiMcpRepo)
}

Invoke-SapGuiMcpInstall
