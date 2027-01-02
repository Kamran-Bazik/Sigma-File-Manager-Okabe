# Starts the built Sigma on the runner. Checks: portable, no autostart entry, no registry entry, no connection of its own,
# updates-are-off text, Quick View, a hostile folder name in "open terminal", and that the extension list is fetched only
# when its page is opened. Ends only the processes it started.
param([string]$Exe, [string]$Shots)
$ErrorActionPreference = 'Stop'
if ($env:GITHUB_ACTIONS -ne 'true') { throw 'only for the build machine: it sets a machine-wide policy' }
$Exe = (Resolve-Path $Exe).Path; $dir = Split-Path $Exe; $data = Join-Path $dir 'sigma-file-manager-data'
New-Item -ItemType Directory -Force $Shots | Out-Null; $Shots = (Resolve-Path $Shots).Path
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
function Shot($n) {
  $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $bmp = New-Object System.Drawing.Bitmap $b.Width, $b.Height
  [System.Drawing.Graphics]::FromImage($bmp).CopyFromScreen($b.Location, [System.Drawing.Point]::Empty, $b.Size)
  $bmp.Save((Join-Path $Shots "$n.png"))
}
function RunKeys { ((Get-Item 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -ErrorAction SilentlyContinue).Property | Sort-Object) -join '|' }
function Outside { $env:APPDATA, $env:LOCALAPPDATA | ForEach-Object { Get-ChildItem $_ -Directory -Force } | Where-Object Name -match 'sigma' | ForEach-Object FullName }
function Classes { @(reg query HKCU\Software\Classes /s) }
$script:own = @(); $script:web = @()
function Tcp([int]$seconds, $p) {
  foreach ($i in 1..$seconds) {
    Start-Sleep 1
    $kids = @(Get-CimInstance Win32_Process -Filter "Name='msedgewebview2.exe'" | Where-Object { $_.CommandLine -like "*$dir*" } | ForEach-Object ProcessId)
    foreach ($c in Get-NetTCPConnection -ErrorAction SilentlyContinue | Where-Object { $_.RemoteAddress -notin '0.0.0.0', '::', '127.0.0.1', '::1' }) {
      $a = "$($c.RemoteAddress):$($c.RemotePort)"
      if ($c.OwningProcess -eq $p.Id) { $script:own += $a } elseif ($c.OwningProcess -in $kids) { $script:web += $a }
    }
  }
}
function Seen($when) {
  Write-Host "$when, program: [$(($script:own | Sort-Object -Unique) -join ', ')] webview: [$(($script:web | Sort-Object -Unique) -join ', ')]"
}
function Drive { node okabe/drive.mjs @args; if ($LASTEXITCODE) { Shot "failed-$($args[0])"; throw "step $($args[0]) failed" } }

$work = Join-Path $env:RUNNER_TEMP 'sigma-test'
New-Item -ItemType Directory $work, "$work\a&md,pwned" | Out-Null
'okabe quick view text' | Set-Content "$work\note.txt"
$run = RunKeys; $classes = Classes

Write-Host '== 1. plain first start with a folder, 40 seconds, nothing touched'
Clear-DnsClientCache
$p = Start-Process $Exe -ArgumentList "`"$work`"" -WorkingDirectory $dir -PassThru
Tcp 40 $p; Shot 'first-start'
if ($p.HasExited) { throw "ended early with code $($p.ExitCode)" }
Seen 'after 40 s'
Write-Host "names looked up by the whole runner: $((Get-DnsClientCache | ForEach-Object Entry | Sort-Object -Unique) -join ', ')"
if ($script:own -or $script:web) { throw 'a connection went out at a plain start' }
if (-not (Test-Path $data)) { throw 'no data folder beside the exe' }
$p.Kill($true); $p.WaitForExit(); Start-Sleep 4

Write-Host '== 2. second start, driven through the DevTools port'
# WebView2 ignores the environment variable here; the machine policy works. Only ever on a throwaway runner.
$policy = 'HKLM:\Software\Policies\Microsoft\Edge\WebView2\AdditionalBrowserArguments'
New-Item $policy -Force | Out-Null
New-ItemProperty $policy -Name (Split-Path $Exe -Leaf) -Value '--remote-debugging-port=9222 --remote-allow-origins=*' | Out-Null
$p = Start-Process $Exe -ArgumentList "`"$work`"" -WorkingDirectory $dir -PassThru
Drive dirs
Drive quickview 'note.txt'; Start-Sleep 2; Shot 'quick-view'
Drive terminal "$work\a&md,pwned"; Start-Sleep 3; Shot 'terminal'
$cmd = @(Get-CimInstance Win32_Process -Filter "Name='cmd.exe' AND ParentProcessId=$($p.Id)")
if (-not $cmd) { throw 'no terminal was started by the program' }
if (Get-ChildItem $work, $dir -Recurse -Directory -Filter 'pwned') { throw 'the folder name was run as a command' }
$cmd | ForEach-Object { Write-Host "terminal: $($_.CommandLine)"; Stop-Process -Id $_.ProcessId -Force }
Drive about; Start-Sleep 1; Shot 'about'
Tcp 5 $p; Seen 'before the extensions page'
if ($script:own -or $script:web) { throw 'a connection went out before the extensions page was opened' }
Drive extensions-before
Drive extensions; Tcp 4 $p; Shot 'extensions'; Seen 'after the extensions page'
if ($p.HasExited) { throw "ended early with code $($p.ExitCode)" }
$p.Kill($true); $p.WaitForExit(); Start-Sleep 4

if ((RunKeys) -ne $run) { throw 'an autostart entry was changed' }
$d = @(Compare-Object $classes (Classes)); $d | ForEach-Object { Write-Host "registry classes $($_.SideIndicator) $($_.InputObject)" }
if ($d | Where-Object InputObject -match 'sigma|okabe') { throw 'the program registered something' }
$o = @(Outside); if ($o) { throw "wrote outside its folder: $($o -join ', ')" }
Get-ChildItem $data | ForEach-Object { Write-Host "  sigma-file-manager-data\$($_.Name)" }
Remove-Item $data -Recurse -Force
Write-Host 'OK'
