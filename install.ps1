# Windows setup — run from an *Administrator* PowerShell in the repo folder:
#   powershell -ExecutionPolicy Bypass -File .\install.ps1
# Close Firefox first. Re-run after `git pull` (to refresh the toolbar styling) or after a Firefox update.
$ErrorActionPreference = "Stop"
$Admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $Admin) { throw "Run this from an administrator PowerShell: right-click the Start button, choose Terminal (Admin), then run it again." }
$Repo  = Split-Path -Parent $MyInvocation.MyCommand.Path
$Url   = ([System.Uri](Join-Path $Repo "index.html")).AbsoluteUri
$FF    = "$env:ProgramFiles\Mozilla Firefox"
if (-not (Test-Path $FF)) { $FF = "${env:ProgramFiles(x86)}\Mozilla Firefox" }
if (-not (Test-Path $FF)) { throw "Firefox install folder not found." }
# the profile Firefox actually opens: the Default= line under [Install...] in profiles.ini
# (folder names alone can't be trusted - old profiles linger, and new ones get suffixes like default-release-1790...)
$FFData = "$env:APPDATA\Mozilla\Firefox"
$Found = @()
if (Test-Path "$FFData\profiles.ini") {
  $section = ""
  foreach ($l in Get-Content "$FFData\profiles.ini" -Encoding UTF8) {
    if ($l -match '^\[(.+)\]$') { $section = $Matches[1]; continue }
    if ($section -like "Install*" -and $l -match '^Default=(.+)$') {
      $p = $Matches[1] -replace '/', '\'
      if (-not [System.IO.Path]::IsPathRooted($p)) { $p = Join-Path $FFData $p }
      if (Test-Path -LiteralPath $p) { $Found += Get-Item -LiteralPath $p }
    }
  }
}
# with Developer Edition or Nightly installed too, prefer the ordinary release profile
$Prof = $Found | Where-Object Name -like "*default-release*" | Select-Object -First 1
if (-not $Prof) { $Prof = $Found | Select-Object -First 1 }
if (-not $Prof) {
  $Prof = Get-ChildItem "$FFData\Profiles" -Directory -ErrorAction SilentlyContinue | Where-Object Name -like "*.default-release*" |
          Sort-Object LastWriteTime -Descending | Select-Object -First 1
}
if (-not $Prof) { throw "No Firefox profile found - open Firefox once, then re-run." }

Write-Host "New tab page: $Url"
Write-Host "Profile:      $($Prof.FullName)"

# 1. autoconfig (new tab + homepage + focus fix) — written without a BOM so Firefox reads it
New-Item -ItemType Directory -Force "$FF\defaults\pref" | Out-Null
Copy-Item "$Repo\firefox\autoconfig.js" "$FF\defaults\pref\autoconfig.js" -Force
$cfg = (Get-Content "$Repo\firefox\autoconfig.cfg" -Raw).Replace("__NEWTAB_URL__", $Url)
[System.IO.File]::WriteAllText("$FF\autoconfig.cfg", $cfg, (New-Object System.Text.UTF8Encoding $false))

# 2. toolbar styling (skipped if you left it out in the builder)
if (Test-Path "$Repo\firefox\userChrome.css") {
  New-Item -ItemType Directory -Force "$($Prof.FullName)\chrome" | Out-Null
  $Chrome = "$($Prof.FullName)\chrome\userChrome.css"
  # keep a copy of any userChrome.css of your own
  if ((Test-Path $Chrome) -and -not (Select-String -Path $Chrome -SimpleMatch "Firefox toolbar restyle" -Quiet)) {
    Copy-Item $Chrome "$($Prof.FullName)\chrome\userChrome.before-newtab.css"
  }
  Copy-Item "$Repo\firefox\userChrome.css" $Chrome -Force
}

# 3. preferences (only adds lines that aren't there yet)
$UserJs = "$($Prof.FullName)\user.js"
foreach ($line in (Get-Content "$Repo\firefox\user.js" | Where-Object { $_ -like "user_pref*" })) {
  if (-not (Test-Path $UserJs) -or -not (Select-String -Path $UserJs -SimpleMatch $line -Quiet)) {
    Add-Content -Path $UserJs -Value $line -Encoding ASCII
  }
}
Write-Host "Done - open Firefox."
