# OpTermix M12 E2E-23 (#232), Windows: upgrade from the latest published release to this tree without
# destructive configuration changes (docs/milestones/M12/E2E-23-24-PLAN.md section 3). The Windows
# twin of scripts/m12/e2e23-upgrade.sh. Runs on a disposable GitHub-hosted runner only (windows-2022,
# job e2e23-windows): it installs MSIs per user, writes HKCU and the runner user's ~/.config, and
# starts a Hub, a core and programs.
#
#   pwsh -NoProfile -File scripts/m12/e2e23-upgrade.ps1 -Action fetch [-Tag v0.14.1]
#       the latest (or the named) release's MSI and SHA256SUMS-windows.txt into .tools\m12\e2e23\rel,
#       the MSI checked against the sums file
#   pwsh -NoProfile -File scripts/m12/e2e23-upgrade.ps1 -Action bump -Version 0.15.0
#       our crates' manifests and lock entries from the tree's version to <Version> in the runner's
#       checkout (an MSI needs a numeric x.y.z above the release; never committed)
#   pwsh -NoProfile -File scripts/m12/e2e23-upgrade.ps1 -Action run -NewMsi <OpTermix-x.y.z-x64.msi>
#       -HubBin <optermix-hub.exe> -Out <dir> [-Port 47962]
#
# Steps of `run`, as on Linux: the previous release's MSI, a Hub on 127.0.0.1 (this tree's test
# build), the previous connector paired (Credential Manager, autostart on), the previous window, the
# person's files, a kept terminal (2,000 marker lines, then a tick every 2 s); every file below the config and the app's local folders hashed. Then the new MSI with /qb
# over the running core, the new window, and the checks:
#   config  every file is byte-identical, unless docs/evidence/m12/e2e23/allowed-changes.json names it
#   T3      the kept terminal has the same address and pid, the same 2,000 lines, and still ticks
#   msi     no prompt, no reboot request, no file of the new install left for the next restart
#   conn    the new connector is online on the same Hub as the same device without pairing again;
#           Credential Manager items, the Hub's device list and its identity unchanged
#   T1      after the next log-in (everything stopped, then the new connector started), `hc` in a new
#           terminal is bin\hc.cmd, the shim of the bundled core, and it is the pinned core. A Windows
#           terminal gets the user's own PATH (not the connector's), where the MSI adds only bin\ at the
#           end (owner decision 2026-12-17): so a decoy hc put first on the user's PATH wins, and that
#           is recorded as an observation (INFO), as is what a terminal of the previous core finds.
#   partC   (E2E-24 part C) the core stopped, OpTermix uninstalled, the previous MSI installed, then a
#           log-in: the previous connector online on the same Hub, devices and credentials unchanged,
#           the kept terminal listed, no file left for the next restart.
# Results: e2e23-windows.json (checks PASS/FAIL/INFO), config-hashes.json and terminals.txt in -Out;
# exit 1 when anything FAILs.
[CmdletBinding()]
param(
    [ValidateSet('fetch', 'bump', 'run')][string]$Action = 'run',
    [string]$Tag, [string]$Version,
    [string]$NewMsi, [string]$HubBin, [string]$Out,
    [int]$Port = 47962
)
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$rel = Join-Path $repo '.tools\m12\e2e23\rel'
$coreDir = Join-Path $repo '.tools\vendor-core\0.1.22'  # the verified zip: herdr-core.exe only (the MSI adds core\hc.exe)
$allowedFile = Join-Path $repo 'docs\evidence\m12\e2e23\allowed-changes.json'
$session = 'e23-u'
$keyPrefix = 'herdr-rea-connector'  # name-check: keep (the connector's credential prefix, kept since 0.8.0)

if ($Action -eq 'fetch') {
    if (-not $Tag) { $Tag = (gh release view --repo iampmpksamy/OpTermix --json tagName -q .tagName) }
    if ($Tag -cnotmatch '^v0\.[0-9]+\.[0-9]+$') { throw "bad release tag $Tag" }
    $v = $Tag.Substring(1)
    if (Test-Path $rel) { Remove-Item $rel -Recurse -Force }
    New-Item -ItemType Directory -Force $rel | Out-Null
    gh release download $Tag --repo iampmpksamy/OpTermix --dir $rel --pattern "OpTermix-$v-x64.msi" --pattern 'SHA256SUMS-windows.txt'
    if ($LASTEXITCODE) { throw 'gh release download failed' }
    $want = (Select-String "$rel\SHA256SUMS-windows.txt" -Pattern ('^([0-9a-f]{64}) +\*?' + [regex]::Escape("OpTermix-$v-x64.msi") + '$')).Matches[0].Groups[1].Value
    if ((Get-FileHash "$rel\OpTermix-$v-x64.msi" -Algorithm SHA256).Hash.ToLower() -ne $want) { throw "OpTermix-$v-x64.msi checksum mismatch" }
    Set-Content "$rel\tag" $Tag -NoNewline
    Write-Output "release $Tag MSI verified against SHA256SUMS-windows.txt"
    exit 0
}

if ($Action -eq 'bump') {
    if ($Version -cnotmatch '^[0-9]+\.[0-9]+\.[0-9]+$') { throw 'Version must be a numeric x.y.z (an MSI version)' }
    $cur = ([regex]::Match([IO.File]::ReadAllText((Join-Path $repo 'Cargo.toml')), '(?ms)^\[package\][^\[]*?^version = "([^"]+)"')).Groups[1].Value
    if (-not $cur -or $cur -eq $Version) { throw "bump: the tree says '$cur'" }
    $ours = 'herdr-app', 'optermix-connector', 'optermix-hub', 'optermix-protocol', 'optermix-migrate', 'optermix-launcher'
    foreach ($f in 'Cargo.toml', 'connector/Cargo.toml', 'gateway/Cargo.toml', 'protocol/optermix-protocol/Cargo.toml', 'crates/optermix-migrate/Cargo.toml', 'crates/optermix-launcher/Cargo.toml') {
        $p = Join-Path $repo $f; $t = [IO.File]::ReadAllText($p)
        $n = [regex]::new('(?ms)^(\[package\][^\[]*?^version = )"' + [regex]::Escape($cur) + '"').Replace($t, "`$1`"$Version`"", 1)
        if ($n -eq $t) { throw "bump: nothing changed in $f" }
        [IO.File]::WriteAllText($p, $n)
    }
    foreach ($f in 'Cargo.lock', 'connector/Cargo.lock', 'gateway/Cargo.lock') {
        $p = Join-Path $repo $f; $t = [IO.File]::ReadAllText($p); $n = $t
        # \r?\n: a Windows checkout (core.autocrlf) has CRLF line ends.
        foreach ($c in $ours) { $n = [regex]::Replace($n, "(name = `"$([regex]::Escape($c))`"\r?\nversion = )`"$([regex]::Escape($cur))`"", "`${1}`"$Version`"") }
        if ($n -eq $t) { throw "bump: nothing changed in $f" }
        [IO.File]::WriteAllText($p, $n)
    }
    Write-Output "manifests bumped $cur -> $Version (runner checkout only)"
    exit 0
}

# ---- guards -------------------------------------------------------------------------------------------
if (-not $IsWindows) { throw 'e2e23-upgrade.ps1 run is for Windows' }
if ($env:GITHUB_ACTIONS -ne 'true') { throw 'e2e23-upgrade.ps1 run installs MSIs and writes HKCU: only on a disposable GitHub-hosted runner' }
$tagOld = (Get-Content "$rel\tag" -Raw -ErrorAction SilentlyContinue)
if (-not $tagOld) { throw 'no previous release (run -Action fetch first)' }
$oldV = $tagOld.Substring(1)
$OldMsi = "$rel\OpTermix-$oldV-x64.msi"
foreach ($p in $OldMsi, $NewMsi, $HubBin, "$coreDir\herdr-core.exe", $allowedFile) { if (-not $p -or -not (Test-Path $p)) { throw "missing input: $p" } }
if (-not $Out) { throw 'missing -Out' }
# Full paths: msiexec cannot open a relative package path (error 1619).
$OldMsi = (Resolve-Path $OldMsi).Path; $NewMsi = (Resolve-Path $NewMsi).Path; $HubBin = (Resolve-Path $HubBin).Path
$newV = [regex]::Match((Split-Path -Leaf $NewMsi), '^OpTermix-(.+)-x64\.msi$').Groups[1].Value
$Work = Join-Path $env:RUNNER_TEMP 'e2e23'
New-Item -ItemType Directory -Force $Work, "$Work\hub\data", "$Work\logs", "$Work\decoy", "$Work\ucore", $Out | Out-Null
# The harness's own hc client (the pinned core), as the MSI ships it: herdr-core.exe copied to hc.exe.
Copy-Item "$coreDir\*" "$Work\ucore\" -Recurse
Copy-Item "$coreDir\herdr-core.exe" "$Work\ucore\hc.exe"
$dir = Join-Path $env:LOCALAPPDATA 'Programs\OpTermix'
$cfg = Join-Path $env:USERPROFILE '.config\optermix'
foreach ($p in $dir, $cfg) { if (Test-Path $p) { throw "the runner is not clean: $p exists" } }
$hub = "http://127.0.0.1:$Port"
$env:HISTFILE = ''
# T1: a decoy hc, put first on the user's PATH at the end of the run (INFO).
Set-Content "$Work\decoy\hc.cmd" "@echo DECOY-HC %*`r`n@exit /b 0" -NoNewline
$userPathKept = $null  # the user's PATH as the MSI left it, while the decoy is in it
$env:HC_SESSION = $session

$checks = [System.Collections.Generic.List[object]]::new()
function Red([string]$s) { $s.Replace($Work, '<work>').Replace($env:LOCALAPPDATA, '%LOCALAPPDATA%').Replace($env:USERPROFILE, '~').Replace($repo, '<repo>') }
function Rec([string]$part, [string]$check, $ok, [string]$detail = '') {
    $r = if ($ok -is [string]) { $ok } elseif ($ok) { 'PASS' } else { 'FAIL' }
    $d = Red $detail; if ($d.Length -gt 900) { $d = $d.Substring(0, 900) }
    $checks.Add([ordered]@{ part = $part; check = $check; result = $r; detail = $d })
    Write-Output ("{0}  [{1}] {2}" -f $r, $part, $check)
}
function J([string]$text) { try { return ($text -split "`n" | Where-Object { $_.Trim() } | Select-Object -Last 1) | ConvertFrom-Json } catch { return $null } }
function Hub([string[]]$a) {
    $env:S8_HUB = $hub; $env:S8_OWNER = "$Work\owner.json"; $env:S8_CI = '1'
    return (& node "$repo\scripts\m09\s8-hub.mjs" @a 2>&1 | Out-String)
}
function Conn([string[]]$a) { return (& "$dir\optermix-connector.exe" --session $session --json @a 2>&1 | Out-String) }
function Hc([string[]]$a) { return (& "$Work\ucore\hc.exe" @a 2>&1 | Out-String) }
function CoreUp() { $s = J (Hc 'server', 'status', '--json'); return [bool]($s -and $s.core) }
function Msi([string]$verb, [string]$file, [string]$ui, [string]$log) {
    $p = Start-Process msiexec.exe -ArgumentList @($verb, "`"$file`"", $ui, '/l*v', "`"$log`"") -PassThru
    if (-not $p.WaitForExit(300000)) { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue; return -1 }
    return $p.ExitCode
}
function Arp() {
    $keys = @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
              'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Installer\UserData\*\Products\*\InstallProperties')
    $seen = @{}
    foreach ($k in $keys) {
        Get-ItemProperty $k -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -eq 'OpTermix' } | ForEach-Object {
            $code = if ("$($_.UninstallString)" -match '\{[0-9A-Fa-f-]{36}\}') { $Matches[0].ToUpper() } else { $_.PSChildName }
            if (-not $seen.ContainsKey($code)) { $seen[$code] = [ordered]@{ name = $_.DisplayName; version = $_.DisplayVersion; code = $code } }
        }
    }
    $seen.Values
}
function RunValue([string]$name) { (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name $name -ErrorAction SilentlyContinue).$name }
function Sha([string]$p) { try { (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash.ToLower() } catch { 'unreadable' } }
function Window() {  # the desktop program of the installed version, a bare launch as the Start menu does
    $exe = if (Test-Path "$dir\optermix-desktop.exe") { "$dir\optermix-desktop.exe" } else { "$dir\optermix.exe" }
    $p = Start-Process $exe -PassThru -RedirectStandardOutput "$Work\logs\window-$(Get-Random).out" -RedirectStandardError "$Work\logs\window-$(Get-Random).err"
    Start-Sleep -Seconds 8
    return $p
}
function StopWindows() { Get-Process 'optermix', 'optermix-desktop' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue }
function Status() { J (Conn 'status') }
function WaitOnline([int]$secs) { $s = $null; foreach ($i in 1..($secs * 2)) { $s = Status; if ($s.state -eq 'online') { break }; Start-Sleep -Milliseconds 500 }; return $s }
# Every file below the config folder and the app's local folders (the core's state included), as
# paths in the Linux harness's form, so one allow-list serves both.
$roots = [ordered]@{ 'home/.config/optermix' = $cfg; 'localappdata/OpTermix' = (Join-Path $env:LOCALAPPDATA 'OpTermix')
                     'localappdata/herdr-core' = (Join-Path $env:LOCALAPPDATA 'herdr-core'); 'appdata/herdr-core' = (Join-Path $env:APPDATA 'herdr-core')
                     'appdata/OpTermix' = (Join-Path $env:APPDATA 'OpTermix') }
function Snapshot() {
    $m = [ordered]@{}
    foreach ($k in $roots.Keys) {
        $r = $roots[$k]; if (-not (Test-Path $r)) { continue }
        Get-ChildItem -LiteralPath $r -Recurse -File -Force -ErrorAction SilentlyContinue | Sort-Object FullName | ForEach-Object {
            $m["$k/" + $_.FullName.Substring($r.Length + 1).Replace('\', '/')] = Sha $_.FullName
        }
    }
    return $m
}
# Credential Manager: every generic credential of the connector (target, last written, a hash of the
# secret kept in memory only for an equality check).
Add-Type -TypeDefinition @'
using System; using System.Runtime.InteropServices; using System.Collections.Generic;
public static class E23Cred {
  [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
  struct CREDENTIAL { public int Flags; public int Type; public string TargetName; public string Comment; public long LastWritten;
    public int CredentialBlobSize; public IntPtr CredentialBlob; public int Persist; public int AttributeCount; public IntPtr Attributes;
    public string TargetAlias; public string UserName; }
  [DllImport("advapi32", CharSet = CharSet.Unicode, SetLastError = true)] static extern bool CredEnumerate(string filter, int flags, out int count, out IntPtr creds);
  [DllImport("advapi32")] static extern void CredFree(IntPtr p);
  public static List<string[]> List(string filter) {
    var r = new List<string[]>(); int n; IntPtr p;
    if (!CredEnumerate(filter, 0, out n, out p)) return r;
    try { for (int i = 0; i < n; i++) {
      var c = (CREDENTIAL)Marshal.PtrToStructure(Marshal.ReadIntPtr(p, i * IntPtr.Size), typeof(CREDENTIAL));
      var blob = new byte[c.CredentialBlobSize]; if (c.CredentialBlobSize > 0) Marshal.Copy(c.CredentialBlob, blob, 0, blob.Length);
      var h = BitConverter.ToString(System.Security.Cryptography.SHA256.Create().ComputeHash(blob)).Replace("-", "");
      r.Add(new[] { c.TargetName, DateTime.FromFileTimeUtc(c.LastWritten).ToString("o"), h }); } }
    finally { CredFree(p); }
    return r; }
}
'@
function Creds() { [E23Cred]::List("$keyPrefix/*") | ForEach-Object { "$($_[0])|$($_[1])|$($_[2])" } | Sort-Object }
function DevIds([string]$json) { (@($json | ConvertFrom-Json -ErrorAction SilentlyContinue) | ForEach-Object { $_.device_id } | Sort-Object) -join ',' }
# A command for a terminal, without quoting trouble: pwsh -EncodedCommand.
function Enc([string]$script) { [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($script)) }
function Markers([string]$addr) {
    $lines = (Hc 'read', $addr, '--lines', '20000') -split "`r?`n" | ForEach-Object { $_.TrimEnd() }
    $m = @($lines | Where-Object { $_ -cmatch '^E23MARK-\d+$' })
    $t = @($lines | Where-Object { $_ -cmatch '^TICK-\d+$' } | ForEach-Object { [int]$_.Substring(5) })
    $sha = [BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash([Text.Encoding]::UTF8.GetBytes($m -join "`n"))).Replace('-', '').ToLower()
    return [ordered]@{ lines = $m.Count; first = ($m | Select-Object -First 1); last = ($m | Select-Object -Last 1); sha256 = $sha; tick = (($t | Measure-Object -Maximum).Maximum ?? 0) }
}
function T1Probe([string]$name) {  # a new terminal of the running core: which hc it finds, and its version
    $t = J (Hc 'run', '--bg', '--json', '--name', $name, '--', 'cmd.exe', '/d', '/c', 'where hc & hc --version & echo T1-END & ping -n 600 127.0.0.1 >nul')
    $o = ''; foreach ($i in 1..30) { Start-Sleep -Milliseconds 500; $o = Hc 'read', $t.address, '--lines', '50'; if ($o -match 'T1-END') { break } }
    Add-Content "$Out\terminals.txt" "== $name ($($t.address))`n$(Red $o)"
    $where = @($o -split "`r?`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ -match '\\hc(\.exe|\.cmd)?$' })
    return [ordered]@{ first = ($where | Select-Object -First 1); all = $where; text = $o }
}

$hubProc = $null; $markAddr = $null
try {
    Rec setup "the $tagOld MSI matches its SHA256SUMS-windows.txt" $true "$(Split-Path -Leaf $OldMsi) -> $(Split-Path -Leaf $NewMsi)"
    # ---- the Hub (this tree) ------------------------------------------------------------------------
    $env:REA_GW_BIND = "127.0.0.1:$Port"; $env:REA_GW_DATA = "$Work\hub\data"; $env:REA_GW_ROOTS = $null
    $env:REA_GW_COOKIE_SECURE = '0'; $env:REA_HUB_CONNECTORS = '1'; $env:REA_GW_CORE_SESSION = 'e23-hub'
    New-Item -ItemType Directory -Force "$Work\hubcore" | Out-Null
    Copy-Item "$coreDir\*" "$Work\hubcore\" -Recurse
    Copy-Item "$coreDir\herdr-core.exe" "$Work\hubcore\hc.exe"
    $env:REA_GW_HC = "$Work\hubcore\hc.exe"; $env:REA_HUB_NAME = 'E2E-23 Hub'
    $hubProc = Start-Process $HubBin -PassThru -NoNewWindow -RedirectStandardOutput "$Work\logs\hub.out" -RedirectStandardError "$Work\logs\hub.err"
    foreach ($i in 1..100) { try { if ((Invoke-WebRequest "$hub/api/v1/health" -UseBasicParsing -TimeoutSec 2).StatusCode -eq 200) { break } } catch {}; Start-Sleep -Milliseconds 200 }
    $setup = J (Hub 'setup', "$Work\hub\data\setup-token")
    Rec setup 'Hub (this tree) up on 127.0.0.1: owner, step-up, desktop connections on' ([bool]$setup.ok) ($setup | ConvertTo-Json -Compress)
    if (-not $setup.ok) {
        foreach ($f in 'hub.out', 'hub.err') { Get-Content "$Work\logs\$f" -Tail 30 -ErrorAction SilentlyContinue | ForEach-Object { Write-Output "  $f| $_" } }
        throw 'the Hub did not come up: nothing after this can pass'
    }
    $hubBefore = J (Hub 'hub')

    # ---- 1. the previous release: installed, paired, autostart on --------------------------------------
    $rc = Msi '/i' $OldMsi '/qn' "$Work\logs\msi-old.log"
    $v = J (Conn 'version')
    Rec setup "the $oldV MSI installed per user; its connector answers $oldV" ($rc -eq 0 -and $v.connector_version -eq $oldV) "exit $rc; $($v | ConvertTo-Json -Compress)"
    $win = J (Hub 'window')
    $pair = J (Conn 'pair', '--hub', $hub, '--code', $win.code, '--name', 'E2E-23 Windows desk', '--allow-insecure-loopback')
    $ap = J (Hub 'approve', $pair.request_id)
    $machine = $ap.machine_id
    $st = WaitOnline 30
    Hub 'review', $machine | Out-Null
    Rec conn "the $oldV connector pairs (Credential Manager), is approved and online" ($pair.key_store -eq 'credman' -and $st.state -eq 'online' -and $ap.device_id) "key store $($pair.key_store); state $($st.state)"
    if ($st.state -ne 'online') { throw "the $oldV connector is not online: the upgrade cannot be checked" }
    Conn 'autostart', 'enable' | Out-Null

    # ---- 2. the person's files, the previous window, the kept terminal --------------------------------
    New-Item -ItemType Directory -Force "$cfg\layouts", "$cfg\mods\e23-note" | Out-Null
    Set-Content "$cfg\settings.json" "{`n  `"theme`": `"graphite`",`n  `"font_size`": 15,`n  `"e23_marker`": `"kept`"`n}`n" -NoNewline
    Set-Content "$cfg\keys.json" "{`n  `"global`": {`n    `"ctrl-alt-2`": `"space.select:2`"`n  }`n}`n" -NoNewline
    Set-Content "$cfg\layouts\e23.json" "{`"name`":`"E23 layout`",`"panes`":[{`"split`":`"h`",`"size`":0.5}]}`n" -NoNewline
    Set-Content "$cfg\mods\e23-note\main.js" "export default function main(herdr) { /* e2e23 fixture mod */ }`n" -NoNewline
    $w = Window
    foreach ($i in 1..60) { if (CoreUp) { break }; Start-Sleep -Milliseconds 500 }
    $coreBefore = J (Hc 'server', 'status', '--json')
    Rec setup "the $oldV window opens (alive: $(-not $w.HasExited)); the core runs (pid $($coreBefore.pid))" ([bool]$coreBefore.core) "window exit: $(if ($w.HasExited) { $w.ExitCode } else { 'running' }); $($coreBefore | ConvertTo-Json -Compress -Depth 3)"
    $p0 = T1Probe 'e23t1old'
    Rec T1 "a terminal of the core the $oldV programs started finds '$($p0.first)' first (it runs on across the upgrade)" 'INFO' ($p0.all -join '; ')
    $mark = J (Hc 'run', '--bg', '--keep', '--json', '--name', 'e23mark', '--', 'pwsh', '-NoProfile', '-EncodedCommand',
        (Enc '1..2000 | ForEach-Object { "E23MARK-$_" }; $i = 0; while ($true) { $i++; "TICK-$i"; Start-Sleep -Seconds 2 }'))
    $markAddr = $mark.address
    Start-Sleep -Seconds 8
    $beforeT = J (Hc 'get', '--json', 'e23mark'); $beforeM = Markers $markAddr
    Rec T3 'the kept terminal printed 2,000 marker lines and ticks' ($beforeM.lines -eq 2000 -and $beforeM.tick -ge 1) "$markAddr $($beforeM | ConvertTo-Json -Compress)"

    # ---- 3. before: every file, the credentials, the Hub's devices ------------------------------------------
    Start-Sleep -Seconds 2
    $filesBefore = Snapshot; $credsBefore = @(Creds); $devsBefore = DevIds (Hub 'devices')
    $runOld = RunValue 'OpTermixConnector'

    # ---- 4. the new MSI with /qb over the running window, connector and core ------------------------------
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $rc = Msi '/i' $NewMsi '/qb' "$Work\logs\msi-new.log"
    $sw.Stop()
    if ($rc -notin 0, 3010) {
        Get-Content "$Work\logs\msi-new.log" -ErrorAction SilentlyContinue | Select-String -Pattern 'Return value 3|Error \d{4}|FilesInUse|RESTART' | Select-Object -First 25 | ForEach-Object { Write-Output "  msi! $($_.Line)" }
    }
    Rec msi "the $newV MSI completes without a prompt (/qb): exit 0 or 3010" ($rc -in 0, 3010) "exit $rc in $([int]$sw.Elapsed.TotalSeconds) s"
    # 3010: Windows Installer noted a file in use for the next restart (REBOOT=ReallySuppress never asks);
    # the check below says whether that file belongs to the new install.
    Rec msi 'no restart request (exit 0)' $(if ($rc -eq 0) { 'PASS' } else { 'INFO' }) "exit $rc"
    $arp = @(Arp)
    Rec msi "one Programs and Features entry: OpTermix $newV" ($arp.Count -eq 1 -and $arp[0].version -eq $newV) ($arp | ConvertTo-Json -Compress)
    # A file of the new install left for the next restart (in use during the upgrade) would be replaced or deleted later.
    $pending = @((Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' -Name PendingFileRenameOperations -ErrorAction SilentlyContinue).PendingFileRenameOperations |
        Where-Object { $_ -and $_.ToLower().Contains($dir.ToLower()) })
    Rec msi 'no file of the install folder is left for the next restart' ($pending.Count -eq 0) ($pending -join '; ')
    Rec msi 'the MSI closed the previous window and connector (the core is never closed)' (-not (Get-Process 'optermix', 'optermix-desktop', 'optermix-connector' -ErrorAction SilentlyContinue)) ''
    $v = J (Conn 'version')
    Rec setup "the installed connector answers $newV" ($v.connector_version -eq $newV) ($v | ConvertTo-Json -Compress)

    # ---- 5. the new window: it starts the new connector ---------------------------------------------------
    $w = Window
    $wc = J (Hub 'wait-conn', $machine, $newV, '60000')
    $how = 'the window'
    if (-not $wc.ok) { Conn 'ensure-running' | Out-Null; $wc = J (Hub 'wait-conn', $machine, $newV, '30000'); $how = 'ensure-running (what the window runs; the window did not on the runner)' }
    Rec conn "the $newV connector is online on the same Hub as the same machine, not paired again (started by $how)" ([bool]$wc.ok) ($wc | ConvertTo-Json -Compress)
    if ($how -ne 'the window') { Rec conn "the $newV window started its connector" 'INFO' "window exit: $(if ($w.HasExited) { $w.ExitCode } else { 'running' })" }

    # T3: the same terminal, the same lines, still ticking.
    Start-Sleep -Seconds 5
    $afterT = J (Hc 'get', '--json', 'e23mark'); $afterM = Markers $markAddr
    Rec T3 'the kept terminal survives the upgrade: same address and pid' ($beforeT.pid -and $beforeT.address -and $afterT.pid -eq $beforeT.pid -and $afterT.address -eq $beforeT.address) "before $($beforeT | ConvertTo-Json -Compress); after $($afterT | ConvertTo-Json -Compress)"
    Rec T3 'its 2,000 marker lines are unchanged and new output still arrives' ($afterM.sha256 -eq $beforeM.sha256 -and $afterM.lines -eq 2000 -and $afterM.tick -gt $beforeM.tick) "before $($beforeM | ConvertTo-Json -Compress); after $($afterM | ConvertTo-Json -Compress)"

    $bundled = Sha "$dir\core\herdr-core.exe"; $pinned = Sha "$coreDir\herdr-core.exe"
    Rec T1 "the bundled core of the $newV MSI is the pinned 0.1.22 binary" ($bundled -eq $pinned) "$bundled"
    $devsAfter = DevIds (Hub 'devices')
    Rec conn 'the Hub lists the same devices (no new pairing)' ([bool]$devsBefore -and $devsAfter -eq $devsBefore) "before $devsBefore; after $devsAfter"
    $credsAfter = @(Creds)
    Rec conn "the connector's Credential Manager items are unchanged (targets, last written, secrets)" ($credsBefore.Count -ge 1 -and ($credsAfter -join "`n") -eq ($credsBefore -join "`n")) (($credsAfter | ForEach-Object { ($_ -split '\|')[0] }) -join '; ')
    $hubAfter = J (Hub 'hub')
    Rec conn "the Hub's identity is unchanged" ($hubBefore.hub_id -and $hubAfter.hub_id -eq $hubBefore.hub_id) "hub_id $($hubAfter.hub_id)"
    $runNew = RunValue 'OpTermixConnector'
    Rec conn 'autostart: the Run value starts the installed connector' ([bool]$runNew -and $runNew.Contains("$dir\optermix-connector.exe")) "before: $runOld; after: $runNew"

    # ---- 6. T1 after the next log-in: everything stops, then the connector starts the core ------------------
    StopWindows
    Conn 'stop' | Out-Null
    Hc 'server', 'stop', '--json' | Out-Null
    $gone = $false; foreach ($i in 1..40) { if (-not (CoreUp)) { $gone = $true; break }; Start-Sleep -Milliseconds 250 }
    Conn 'ensure-running' | Out-Null
    foreach ($i in 1..60) { if (CoreUp) { break }; Start-Sleep -Milliseconds 500 }
    $wc = J (Hub 'wait-conn', $machine, $newV, '30000')
    $core2 = J (Hc 'server', 'status', '--json')
    Rec T1 "after a log-in the $newV connector is online and has started the core (pid $($core2.pid))" ($gone -and [bool]$core2.core -and $wc.ok) "stopped first: $gone; hub $($wc | ConvertTo-Json -Compress)"
    $p1 = T1Probe 'e23t1new'
    $ok = $p1.first -and ([IO.Path]::GetFullPath($p1.first) -ieq [IO.Path]::GetFullPath("$dir\bin\hc.cmd")) -and ($p1.text -match '0\.1\.22') -and ($p1.text -notmatch 'DECOY') -and ($p1.text -match 'T1-END')
    Rec T1 'a new terminal of that core finds hc = bin\hc.cmd (the shim of the bundled core) and it is core 0.1.22' $ok (($p1.all -join '; ') + ' | ' + ($p1.text -replace "`r?`n", ' '))
    # A person's own hc first on the user's PATH: the PATH order is theirs (INFO).
    $userPathKept = [Environment]::GetEnvironmentVariable('Path', 'User')
    [Environment]::SetEnvironmentVariable('Path', "$Work\decoy;$userPathKept", 'User')
    $p2 = T1Probe 'e23t1decoy'
    [Environment]::SetEnvironmentVariable('Path', $userPathKept, 'User'); $userPathKept = $null
    Rec T1 "with another hc first on the user's PATH, a new terminal finds '$($p2.first)' first (the person's PATH order is kept)" 'INFO' ($p2.all -join '; ')

    # ---- 7. config: every file byte-identical unless allowed -------------------------------------------
    Start-Sleep -Seconds 1
    $filesAfter = Snapshot
    $rules = (Get-Content $allowedFile -Raw | ConvertFrom-Json).allowed
    $rows = [System.Collections.Generic.List[object]]::new(); $bad = @()
    foreach ($p in (@($filesBefore.Keys) + @($filesAfter.Keys) | Sort-Object -Unique)) {
        $b = $filesBefore[$p]; $a = $filesAfter[$p]
        $kind = if ($b -eq $a) { 'same' } elseif ($null -eq $b) { 'added' } elseif ($null -eq $a) { 'removed' } else { 'changed' }
        $row = [ordered]@{ path = $p; kind = $kind; before = $b; after = $a }
        if ($kind -ne 'same') {
            $r = $rules | Where-Object { $p -like $_.path -and $kind -in $_.kinds } | Select-Object -First 1
            $row.allowed_by = $r.why
            if (-not $r -and $kind -ne 'added') { $bad += $p }
        }
        $rows.Add($row)
    }
    [ordered]@{ files = $rows; not_allowed = $bad } | ConvertTo-Json -Depth 5 | Set-Content "$Out\config-hashes.json" -Encoding utf8
    $sum = [ordered]@{ files = $rows.Count; same = @($rows | Where-Object { $_.kind -eq 'same' }).Count
                       changed = @($rows | Where-Object { $_.kind -eq 'changed' } | ForEach-Object { $_.path }); added = @($rows | Where-Object { $_.kind -eq 'added' } | ForEach-Object { $_.path })
                       removed = @($rows | Where-Object { $_.kind -eq 'removed' } | ForEach-Object { $_.path }); not_allowed = $bad }
    Rec config 'every config and app-local file is byte-identical, or named in allowed-changes.json (added files listed)' ($bad.Count -eq 0 -and $rows.Count -gt 0) ($sum | ConvertTo-Json -Compress)
    $fix = 'settings.json', 'keys.json', 'layouts/e23.json', 'mods/e23-note/main.js' | Where-Object { $filesBefore["home/.config/optermix/$_"] -ne $filesAfter["home/.config/optermix/$_"] -or -not $filesAfter["home/.config/optermix/$_"] }
    Rec config "the person's settings, keys, layout and mod are byte-identical" (@($fix).Count -eq 0) "differ: $($fix -join ' ')"

    # ---- 8. part C of E2E-24 (#233): the previous release reinstalled over this one ----------------------
    # As the release notes say for going back: the core is stopped first (its kept terminals come back
    # when it starts again), OpTermix is uninstalled, the previous MSI installed; then a log-in.
    StopWindows
    Conn 'stop' | Out-Null
    Hc 'server', 'stop', '--json' | Out-Null
    foreach ($i in 1..40) { if (-not (CoreUp)) { break }; Start-Sleep -Milliseconds 250 }
    $code = (@(Arp) | Select-Object -First 1).code
    $rcx = Msi '/x' $code '/qn' "$Work\logs\msi-uninstall.log"
    $rco = Msi '/i' $OldMsi '/qn' "$Work\logs\msi-old-again.log"
    $v = J (Conn 'version')
    Rec partC "OpTermix $newV uninstalled and $oldV installed again (no prompt); its connector answers $oldV" ($rcx -eq 0 -and $rco -eq 0 -and $v.connector_version -eq $oldV) "uninstall $rcx, install $rco; $($v | ConvertTo-Json -Compress)"
    $pending = @((Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' -Name PendingFileRenameOperations -ErrorAction SilentlyContinue).PendingFileRenameOperations |
        Where-Object { $_ -and $_.ToLower().Contains($dir.ToLower()) })
    Rec partC 'no file of the install folder is left for the next restart' ($pending.Count -eq 0) ($pending -join '; ')
    Conn 'ensure-running' | Out-Null
    foreach ($i in 1..60) { if (CoreUp) { break }; Start-Sleep -Milliseconds 500 }
    $wc = J (Hub 'wait-conn', $machine, $oldV, '30000')
    Rec partC "after a log-in the $oldV connector is online on the same Hub as the same machine, not paired again" ([bool]$wc.ok) ($wc | ConvertTo-Json -Compress)
    $devsC = DevIds (Hub 'devices'); $credsC = @(Creds)
    Rec partC "the Hub lists the same devices; the connector's Credential Manager items are unchanged" ($devsC -eq $devsBefore -and ($credsC -join "`n") -eq ($credsBefore -join "`n")) "devices $devsC"
    $cT = J (Hc 'get', '--json', 'e23mark')
    Rec partC "the kept terminal is still listed by the core the $oldV connector started (same address $markAddr)" ($cT -and $cT.address -eq $beforeT.address) ($cT | ConvertTo-Json -Compress)
    Rec partC 'autostart after the reinstall (the Run value)' 'INFO' "$(RunValue 'OpTermixConnector')"
}
catch {
    Rec run "the run stopped: $($_.Exception.Message)" $false "$($_.ScriptStackTrace)"
}
finally {
    if ($null -ne $userPathKept) { [Environment]::SetEnvironmentVariable('Path', $userPathKept, 'User') }
    StopWindows
    if (Test-Path "$dir\optermix-connector.exe") { Conn 'stop' | Out-Null }
    if (Test-Path "$Work\ucore\hc.exe") { Hc 'server', 'stop' | Out-Null }
    if ($hubProc -and -not $hubProc.HasExited) { Stop-Process -Id $hubProc.Id -Force -ErrorAction SilentlyContinue }
    $env:HC_SESSION = 'e23-hub'; if (Test-Path "$Work\hubcore\hc.exe") { & "$Work\hubcore\hc.exe" server stop 2>$null | Out-Null }
    $pass = @($checks | Where-Object { $_.result -eq 'PASS' }).Count; $fail = @($checks | Where-Object { $_.result -eq 'FAIL' }).Count
    $doc = [ordered]@{
        test = 'E2E-23 (#232) Windows: upgrade without destructive configuration changes'; core = '0.1.22 (pinned); candidate run pending M12-S4'
        GITHUB_RUN_ID = $env:GITHUB_RUN_ID; GITHUB_SHA = $env:GITHUB_SHA
        from = [ordered]@{ release = $tagOld; msi = (Split-Path $OldMsi -Leaf); sha256 = (Sha $OldMsi) }
        to = [ordered]@{ msi = (Split-Path $NewMsi -Leaf); sha256 = (Sha $NewMsi) }
        passed = $pass; failed = $fail; observed = @($checks | Where-Object { $_.result -eq 'INFO' }).Count; checks = $checks
        result = $(if ($fail -eq 0 -and $pass -gt 0) { 'PASS' } else { 'FAIL' })
    }
    $doc | ConvertTo-Json -Depth 6 | Set-Content "$Out\e2e23-windows.json" -Encoding utf8
    Copy-Item "$Work\logs" "$Out\logs" -Recurse -ErrorAction SilentlyContinue
    Write-Output "E2E-23 Windows: $($doc.result), $pass passed, $fail failed -> $Out\e2e23-windows.json"
}
if ($fail -gt 0 -or $pass -eq 0) { exit 1 }
