# End-to-end test of install.ps1 on Windows (CI runs it in Windows PowerShell
# 5.1 and in PowerShell 7). It installs the server from this checkout, adds it
# to a Claude desktop configuration in a throwaway APPDATA, updates it, and
# uninstalls it again. ASCII only, like install.ps1.

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$installer = Join-Path $repo 'install.ps1'

function Assert-That([bool] $Condition, [string] $Message) {
    if (-not $Condition) { throw ('FAILED: {0}' -f $Message) }
    Write-Host ('passed: {0}' -f $Message) -ForegroundColor Green
}

$fake = Join-Path ([System.IO.Path]::GetTempPath()) ('sapmcp-' + [guid]::NewGuid().ToString('N'))
$env:APPDATA = Join-Path $fake 'Roaming'
$claudeDir = Join-Path $env:APPDATA 'Claude'
New-Item -ItemType Directory -Path $claudeDir -Force | Out-Null
$config = Join-Path $claudeDir 'claude_desktop_config.json'
$original = '{ "mcpServers": { "other": { "command": "other.exe", "args": ["--x"] } }, "theme": "dark" }'
[System.IO.File]::WriteAllText($config, $original)

function Read-Config {
    return ([System.IO.File]::ReadAllText($config) | ConvertFrom-Json)
}

Write-Host '--- install with -AutoSave'
& $installer -Client claude-desktop -AutoSave -StopRunning

$json = Read-Config
$entry = $json.mcpServers.'sap-gui'
Assert-That ($null -ne $entry) 'the sap-gui entry was added'
Assert-That ($entry.command -like '*\mcp-sap-gui.exe') 'the command is mcp-sap-gui.exe'
Assert-That (Test-Path -LiteralPath $entry.command) 'the command exists'
Assert-That ((@($entry.args) -join ' ') -eq '--auto-save') 'args is ["--auto-save"]'
Assert-That ($json.mcpServers.other.command -eq 'other.exe') 'the other server is kept'
Assert-That ((@($json.mcpServers.other.args) -join ' ') -eq '--x') 'the other server keeps its args'
Assert-That ($json.theme -eq 'dark') 'other settings are kept'
$raw = [System.IO.File]::ReadAllText($config)
Assert-That ($raw -notmatch '"Count"') 'arrays are written as JSON arrays'
$bytes = [System.IO.File]::ReadAllBytes($config)
Assert-That (-not ($bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB)) 'no byte order mark'
$backups = @(Get-ChildItem -LiteralPath $claudeDir -Filter 'claude_desktop_config.json.bak-*')
Assert-That ($backups.Count -ge 1) 'a backup was written'
$help = & $entry.command --help
Assert-That ((($help | Out-String)) -match '--no-windows-dialog') 'the installed server is this version'

Write-Host '--- update without options, through a script block (as irm | iex runs it)'
$code = [System.IO.File]::ReadAllText($installer)
& ([scriptblock]::Create($code)) -Source $repo -Client 'claude-desktop' -StopRunning
$entry = (Read-Config).mcpServers.'sap-gui'
Assert-That ($null -ne $entry) 'the entry is still there'
Assert-That (@($entry.args).Count -eq 0) 'args is now empty'
Assert-That ($null -ne $entry.PSObject.Properties['args']) 'args is still written'

Write-Host '--- uninstall'
& $installer -Uninstall -Client claude-desktop -StopRunning
$json = Read-Config
Assert-That ($null -eq $json.mcpServers.PSObject.Properties['sap-gui']) 'the entry was removed'
Assert-That ($json.mcpServers.other.command -eq 'other.exe') 'the other server is still kept'
$uv = (Get-Command uv -CommandType Application | Select-Object -First 1).Path
$ErrorActionPreference = 'Continue'
$bin = ("$(& $uv tool dir --bin 2>$null | Select-Object -Last 1)").Trim()
$ErrorActionPreference = 'Stop'
Assert-That (-not (Test-Path -LiteralPath (Join-Path $bin 'mcp-sap-gui.exe'))) 'the program was uninstalled'

Remove-Item -LiteralPath $fake -Recurse -Force -ErrorAction SilentlyContinue
Write-Host 'install.ps1: all checks passed' -ForegroundColor Green
