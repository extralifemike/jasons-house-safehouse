# Own Jason's House - gives Jason his Key Lento house back in a GTA VI (VODKA) story save.
# Part of "Jason's House - A Post-Chapter 1 Safehouse" v1.3.
#
# What it changes in the save you pick (nothing else):
#   1. Adds the house to Lucia's inventory as an owned property, exactly as every Chapter 1 save has it:
#      property 0x85e736e9 under property_storage, with its parking container 0x29a5f3a0 and garage 0xb614395b.
#   2. Sets the house's estate entry (0x4fdf20e8) flag 0x67d26872 from 0 to 1, as in Chapter 1.
# The save is decrypted and encrypted again by jh-savepack.exe (next to this file): a C port of the packer from
# GTA6SaveEditor (Astra XO by JazzBuzz, GPL-3.0), which uses your own game_scarlett_master.exe. No save editor needed. It is written as a NEW version of
# the slot (v<N+1>) next to the old one, so the old version stays on disk; a backup of every save is made first.
#
# Usage: double-click Own-JasonsHouse.bat, or
#   powershell -ExecutionPolicy Bypass -File Own-JasonsHouse.ps1 [-Slot SARC0012] [-Game <game_scarlett_master.exe>] [-Data <VODKA data folder>]
param(
    [string]$Slot = '',
    [string]$Editor = '',
    [string]$Game = '',
    [string]$Data = '',
    [switch]$KeepWork
)
$ErrorActionPreference = 'Stop'
$L1 = [Text.Encoding]::GetEncoding(28591)   # Latin-1: one char per byte, so text edits keep every byte
$TITLE = '7952987A'
$M32 = [long]4294967295

function Say($t) { Write-Host $t }
function Fail($t) { Write-Host ''; Write-Host "STOPPED: $t" -ForegroundColor Red; Write-Host 'Nothing was written to your saves.'; exit 1 }

# ---------------- where things are ----------------
# No fixed folder names: VODKA builds name their AppData folder differently (app.skuza.vodka, app.vglalala.vodka-rdna,
# larp, ...). Every launcher-config.json and every data\7952987A\saves under AppData\Roaming and AppData\Local is
# looked at; the saves folder with the most recently written save is the one in use. If there is more than one,
# the player is shown them all and can pick another. -Data / -Game override, and a path typed once is remembered in
# jh-paths.json next to this tool.
function Read-Json($p) { try { return Get-Content -LiteralPath $p -Raw -Encoding UTF8 | ConvertFrom-Json } catch { return $null } }
$Remember = Join-Path $PSScriptRoot 'jh-paths.json'
$kept = Read-Json $Remember
$found = @()   # @{ Data; Game; Newest }
function Add-Found([string]$d, [string]$g) {
    if (-not $d) { return }
    $sr = Join-Path $d "$TITLE\saves"
    if (-not (Test-Path -LiteralPath $sr -PathType Container)) { return }
    $full = (Resolve-Path -LiteralPath $d).Path
    foreach ($f in $script:found) { if ($f.Data -eq $full) { if ($g -and -not $f.Game) { $f.Game = $g }; return } }
    $newest = Get-ChildItem -LiteralPath $sr -Recurse -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    $script:found += [pscustomobject]@{ Data = $full; Game = $g; Newest = $(if ($newest) { $newest.LastWriteTime } else { [datetime]::MinValue }) }
}
if (-not $Data) {
    if ($kept -and $kept.data) { Add-Found ([string]$kept.data) ([string]$kept.game) }
    foreach ($root in @($env:APPDATA, $env:LOCALAPPDATA)) {
        if (-not $root -or -not (Test-Path -LiteralPath $root)) { continue }
        foreach ($app in Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue) {
            $c = Read-Json (Join-Path $app.FullName 'launcher-config.json')
            $cd = $null; $cg = $null
            if ($c) {
                $pp = if ($c.paths) { $c.paths } else { $c }
                if ($pp.dataDir) { $cd = [string]$pp.dataDir }
                if ($pp.gameDir) { $cg = [string]$pp.gameDir }
                if (-not $cd -and $pp.larpExe) { $cd = Join-Path (Split-Path ([string]$pp.larpExe)) 'data' }
            }
            if ($cd) { Add-Found $cd $cg }
            Add-Found (Join-Path $app.FullName 'data') $cg
        }
    }
    $found = @($found | Sort-Object Newest -Descending)
    if ($found.Count -eq 1) { $Data = $found[0].Data; if (-not $Game) { $Game = $found[0].Game } }
    elseif ($found.Count -gt 1) {
        Say 'Found GTA VI saves in more than one place (newest first):'
        for ($i = 0; $i -lt $found.Count; $i++) { Say ('  {0}. {1}   (last save {2:yyyy-MM-dd HH:mm})' -f ($i + 1), $found[$i].Data, $found[$i].Newest) }
        $ans = Read-Host 'Press Enter for 1 (the one you played last), or type another number'
        $k = 0; if ($ans -match '^\d+$' -and [int]$ans -ge 1 -and [int]$ans -le $found.Count) { $k = [int]$ans - 1 }
        $Data = $found[$k].Data; if (-not $Game) { $Game = $found[$k].Game }
    }
}
$asked = $false
if (-not $Data) { $Data = Read-Host 'VODKA data folder (the one with 7952987A\saves inside)'; $asked = $true }
$SavesRoot = Join-Path $Data "$TITLE\saves"
if (-not (Test-Path -LiteralPath $SavesRoot)) { Fail "no saves found in $SavesRoot" }

if (-not $Game) {
    $tries = @()
    if ($kept -and $kept.game) { $tries += [string]$kept.game }
    $tries += (Join-Path (Split-Path (Split-Path $PSScriptRoot)) 'game')   # <game folder>\Vodka\JasonsHouse-Tools -> <game folder>\game
    $tries += (Split-Path (Split-Path $PSScriptRoot))
    foreach ($t in $tries) { if ($t -and (Test-Path -LiteralPath (Join-Path $t 'game_scarlett_master.exe'))) { $Game = $t; break } }
}
if ($Game -and (Test-Path -LiteralPath $Game -PathType Container)) { $Game = Join-Path $Game 'game_scarlett_master.exe' }
if (-not $Game -or -not (Test-Path -LiteralPath $Game)) { $Game = Read-Host 'Full path of game_scarlett_master.exe'; $asked = $true }
if (-not (Test-Path -LiteralPath $Game)) { Fail "game exe not found: $Game" }
if ($asked) { try { @{ data = $Data; game = $Game } | ConvertTo-Json | Set-Content -LiteralPath $Remember -Encoding UTF8 } catch {} }

$Packer = Join-Path $PSScriptRoot 'jh-savepack.exe'
if (-not (Test-Path -LiteralPath $Packer)) { Fail "jh-savepack.exe is missing next to this tool ($Packer)" }
Say "Saves : $SavesRoot"
Say "Game  : $Game"
Say "Packer: $Packer"

foreach ($p in 'vodka','vodka-official','vodka-launcher','game_scarlett_master') {
    if (Get-Process -Name $p -ErrorAction SilentlyContinue) { Fail "$p is running. Close the game and VODKA first." }
}

# ---------------- the story slots ----------------
function Read-Manifest($path) {
    $b = [IO.File]::ReadAllBytes($path); $at = 0; $out = @()
    while ($at + 4 -le $b.Length) {
        $n = [BitConverter]::ToUInt32($b, $at); $at += 4
        if ($at + $n -gt $b.Length) { return $null }
        $out += [Text.Encoding]::UTF8.GetString($b, $at, $n); $at += $n
    }
    return ,$out
}
$slots = @()
foreach ($user in Get-ChildItem -LiteralPath $SavesRoot -Directory) {
    foreach ($cont in Get-ChildItem -LiteralPath $user.FullName -Directory) {
        foreach ($sdir in Get-ChildItem -LiteralPath $cont.FullName -Directory) {
            $vers = Get-ChildItem -LiteralPath $sdir.FullName -Directory | Where-Object { $_.Name -match '^v[1-9][0-9]*$' } |
                Sort-Object { [int]$_.Name.Substring(1) } -Descending
            foreach ($v in $vers) {
                $mf = Join-Path $v.FullName 'manifest'
                if (-not (Test-Path -LiteralPath $mf)) { continue }
                $m = Read-Manifest $mf
                if (-not $m -or $m.Count -lt 4 -or $m[0] -notmatch '^SARC\d{4}$') { break }
                $blobs = $m[2..($m.Count - 1)]
                $di = [array]::IndexOf($blobs, 'Save Game Data'); $hi = [array]::IndexOf($blobs, 'Save Game Header')
                if ($di -lt 0 -or $hi -lt 0) { break }
                $f0 = Join-Path $v.FullName "$di"; $f1 = Join-Path $v.FullName "$hi"
                if (-not (Test-Path -LiteralPath $f0) -or -not (Test-Path -LiteralPath $f1)) { break }
                $fs = [IO.File]::OpenRead($f0); $h = New-Object byte[] 0x170; [void]$fs.Read($h, 0, 0x170); $fs.Close()
                if ($L1.GetString($h, 0, 4) -ne 'ASAV') { break }
                $title = [Text.Encoding]::Unicode.GetString($h, 0x28, 0x100).Split([char]0)[0]
                $pct = [BitConverter]::ToSingle($h, 0x158)
                $time = [DateTimeOffset]::FromUnixTimeSeconds([long][BitConverter]::ToUInt64($h, 0x20)).LocalDateTime
                $slots += [pscustomobject]@{ Name = $m[0]; Title = $title; Pct = $pct; Time = $time; Dir = $sdir.FullName;
                    Ver = $v; N = [int]$v.Name.Substring(1); Data = $di; Head = $hi; Manifest = $m }
                break
            }
        }
    }
}
$slots = $slots | Sort-Object Name
if (-not $slots) { Fail 'no story saves found' }

# Which saves already have the house: the same test as the edit below (house property 0x85e736e9 in the property
# slot of the inventory's main list, and no estate entry 0x4fdf20e8 left with its flag at 0), on each save's newest
# version, decrypted by jh-savepack into a temp file that is deleted right after.
function Get-HouseMark($s) {
    $tmp = Join-Path $env:TEMP ("jh-look-" + [guid]::NewGuid().ToString('N') + '.jsav')
    try {
        $o = & $Packer unpack $Game (Join-Path $s.Ver.FullName "$($s.Data)") $tmp 2>&1 | Out-String
        if ($o -notmatch '"ok":\s*true' -or -not (Test-Path -LiteralPath $tmp)) { return '?' }
        $b = [IO.File]::ReadAllBytes($tmp)
        if ($L1.GetString($b, 0, 4) -ne 'JSAV') { return '?' }
        $n = [BitConverter]::ToUInt32($b, 8) + [BitConverter]::ToUInt32($b, 12)
        $inv = $null; $flagOff = $false
        for ($i = 0; $i -lt $n; $i++) {
            $o2 = 16 + 20 * $i
            $txt = $L1.GetString($b, [BitConverter]::ToUInt32($b, $o2 + 12), [BitConverter]::ToUInt32($b, $o2 + 16))
            if ([BitConverter]::ToUInt32($b, $o2) -eq [uint32]3556088414) { $inv = $txt }
            if ($txt.Contains('{"$key":"0x4fdf20e8","$0x67d26872":0,')) { $flagOff = $true }
        }
        if (-not $inv) { return '?' }
        $p0 = $inv.IndexOf('"$0x789bdd41":'); if ($p0 -lt 0) { return '?' }
        $m0 = $inv.IndexOf('"$0xfc8f2620":', $p0 + 1); if ($m0 -lt 0) { return '?' }
        $cols = @{}
        foreach ($key in '$0xbe8e255c', '$0x12ae4287') {
            $k = $inv.IndexOf('"' + $key + '":', $m0); if ($k -lt 0) { return '?' }
            $a = $inv.IndexOf('[', $k); $z = $inv.IndexOf(']', $a)
            $cols[$key] = @($inv.Substring($a + 1, $z - $a - 1).Split(',') | ForEach-Object { $_.Trim() })
        }
        $it = $cols['$0xbe8e255c']; $sl = $cols['$0x12ae4287']
        if ($it.Count -ne $sl.Count) { return '?' }
        for ($i = 0; $i -lt $it.Count; $i++) {
            if ($it[$i] -eq '2246522601' -and $sl[$i] -eq '3919519363') { if ($flagOff) { return 'part' } else { return 'yes' } }
        }
        return 'no'
    } catch { return '?' } finally { Remove-Item -LiteralPath $tmp -ErrorAction SilentlyContinue }
}
if (-not $Slot) {
    Say ''
    Write-Host -NoNewline ('Checking which of your {0} saves already have the house' -f $slots.Count)
    foreach ($s in $slots) { $s | Add-Member -NotePropertyName House -NotePropertyValue (Get-HouseMark $s) -Force; Write-Host -NoNewline '.' }
    Say ''
    Say ''
    Say 'Your story saves:'
    $i = 0
    foreach ($s in $slots) {
        $i++
        $mark = switch ($s.House) { 'yes' { '[has the house]' } 'part' { '[house, not finished]' } '?' { '[could not check]' } default { '' } }
        $line = '  {0,2}. {1}  {2,-40} {3,5:N1}%  {4:yyyy-MM-dd HH:mm}  {5}' -f $i, $s.Name, $s.Title, $s.Pct, $s.Time, $mark
        if ($s.House -eq 'yes') { Write-Host $line -ForegroundColor Green } else { Say $line }
    }
    Say ''
    Say 'Tip: when the game starts it loads your newest save (often the autosave). Pick that one, or pick any save and load it from the Load menu.'
    $pick = Read-Host 'Number of the save to give Jason his house'
    if ($pick -notmatch '^\d+$' -or [int]$pick -lt 1 -or [int]$pick -gt $slots.Count) { Fail 'no such number' }
    $S = $slots[[int]$pick - 1]
} else {
    $S = $slots | Where-Object { $_.Name -eq $Slot } | Select-Object -First 1
    if (-not $S) { Fail "no story save named $Slot" }
}
Say "Save: $($S.Name)  $($S.Title)  ($($S.Ver.FullName))"

# ---------------- work folder, backup ----------------
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$Work = Join-Path $env:TEMP "JasonsHouse-$stamp"
New-Item -ItemType Directory -Path $Work | Out-Null
$Backup = Join-Path ([Environment]::GetFolderPath('MyDocuments')) "JasonsHouse-backups\saves-$stamp"
Say "Backing up all saves to $Backup ..."
Copy-Item -LiteralPath $SavesRoot -Destination $Backup -Recurse
if (-not (Test-Path -LiteralPath (Join-Path $Backup (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $S.Dir)))))) { Fail 'the backup did not complete' }

function Helper([string[]]$a) {
    $o = & $Packer @a 2>&1 | Out-String
    if ($o -notmatch '"ok":\s*true') { Fail ("jh-savepack said: " + $o.Trim()) }
}
$old0 = Join-Path $S.Ver.FullName "$($S.Data)"; $old1 = Join-Path $S.Ver.FullName "$($S.Head)"
$inJ = Join-Path $Work 'in.jsav'; $outJ = Join-Path $Work 'out.jsav'
Say 'Decrypting the save...'
Helper @('unpack', $Game, $old0, $inJ)

# ---------------- the edit ----------------
$b = [IO.File]::ReadAllBytes($inJ)
if ($L1.GetString($b, 0, 4) -ne 'JSAV') { Fail 'not a JSAV save' }
$n = [BitConverter]::ToUInt32($b, 8) + [BitConverter]::ToUInt32($b, 12)
$ents = @(); for ($i = 0; $i -lt $n; $i++) { $o = 16 + 20 * $i; $ents += ,@([BitConverter]::ToUInt32($b, $o), [BitConverter]::ToUInt32($b, $o + 4), [BitConverter]::ToUInt32($b, $o + 8), [BitConverter]::ToUInt32($b, $o + 12), [BitConverter]::ToUInt32($b, $o + 16)) }
$secs = @(); $gaps = @()
for ($i = 0; $i -lt $n; $i++) {
    $secs += $L1.GetString($b, $ents[$i][3], $ents[$i][4])
    if ($i -lt $n - 1) { $e = $ents[$i][3] + $ents[$i][4]; $gaps += $L1.GetString($b, $e, $ents[$i + 1][3] - $e) }
}
$head = $L1.GetString($b, 0, $ents[0][3])
$end = $ents[$n - 1][3] + $ents[$n - 1][4]
$tail = $L1.GetString($b, $end, 4)
if ($tail -ne "]`r`n}") { Fail 'unexpected save layout (tail)' }

$iv = -1; for ($i = 0; $i -lt $n; $i++) { if ($ents[$i][0] -eq [uint32]3556088414) { $iv = $i } }
if ($iv -lt 0) { Fail 'inventory section not found' }
$t = $secs[$iv]
$p0 = $t.IndexOf('"$0x789bdd41":'); if ($p0 -lt 0) { Fail 'inventory list not found' }
$m0 = $t.IndexOf('"$0xfc8f2620":', $p0 + 1); if ($m0 -lt 0) { Fail 'inventory main list not found' }
function ArrSpan([string]$txt, [string]$key) {
    $k = $txt.IndexOf('"' + $key + '":', $m0); if ($k -lt 0) { Fail "column $key not found" }
    $a = $txt.IndexOf('[', $k); $z = $txt.IndexOf(']', $a); return @(($a + 1), $z)
}
function Arr([string]$txt, [string]$key) {
    $sp = ArrSpan $txt $key; $inner = $txt.Substring($sp[0], $sp[1] - $sp[0]).Trim()
    if (-not $inner) { return ,@() }
    return ,($inner.Split(',') | ForEach-Object { $_.Trim() })
}
function Append([string]$txt, [string]$key, [string]$val) {
    $sp = ArrSpan $txt $key
    $sep = if ($txt.Substring($sp[0], $sp[1] - $sp[0]).Trim()) { ',' } else { '' }
    return $txt.Substring(0, $sp[1]) + $sep + $val + $txt.Substring($sp[1])
}
$K_GUID = '$0xb4bfeab1'; $K_PARENT = '$0xc5730137'; $K_ITEM = '$0xbe8e255c'; $K_SLOT = '$0x12ae4287'
$K_QTY = '$0xe3fead7a'; $K_FLAG = '$0x63b44f39'; $K_ITEMS = '$0xabb1e011'; $K_PARENTS = '$0xd558e4da'
$guids = Arr $t $K_GUID; $items = Arr $t $K_ITEM; $slotsCol = Arr $t $K_SLOT
foreach ($c in @($K_PARENT, $K_QTY, $K_FLAG)) { if ((Arr $t $c).Count -ne $guids.Count) { Fail 'inventory columns differ in length' } }
if ($items.Count -ne $guids.Count -or $slotsCol.Count -ne $guids.Count) { Fail 'inventory columns differ in length' }
$HOUSE = '2246522601'; $SP = '3919519363'; $STORAGE = '3134384386'   # 0x85e736e9, slotid_property, property_storage
$owned = $false; $sg = $null; $nStore = 0
for ($i = 0; $i -lt $guids.Count; $i++) {
    if ($items[$i] -eq $HOUSE -and $slotsCol[$i] -eq $SP) { $owned = $true }
    if ($items[$i] -eq $STORAGE) { $sg = [long]$guids[$i]; $nStore++ }
}
$estateOld = '{"$key":"0x4fdf20e8","$0x67d26872":0,"$0x8c060170":1}'
$estateNew = '{"$key":"0x4fdf20e8","$0x67d26872":1,"$0x8c060170":1}'
$estateIdx = -1; for ($i = 0; $i -lt $n; $i++) { if ($secs[$i].Contains($estateOld)) { $estateIdx = $i } }
if ($owned -and $estateIdx -lt 0) { Say ''; Say 'Jason already owns the house in this save. Nothing to do.'; Remove-Item -LiteralPath $Work -Recurse -Force; exit 0 }
$changes = @()
if (-not $owned) {
    if ($nStore -ne 1) { Fail "property_storage found $nStore times (expected once)" }
    # every GUID in use, in all inventories
    $used = New-Object 'System.Collections.Generic.HashSet[long]'
    foreach ($rx in @('"\$0xb4bfeab1":\{"\$content":"int64_array","\$data":\[([^\]]*)\]', '"\$0xd558e4da":\{"\$content":"int64_array","\$data":\[([^\]]*)\]')) {
        foreach ($mm in [regex]::Matches($t, $rx)) { foreach ($x in $mm.Groups[1].Value.Split(',')) { if ($x.Trim()) { [void]$used.Add([long]$x.Trim()) } } }
    }
    $hi = $sg -shr 32
    $maxLow = [long]-1
    foreach ($g in $used) { if (($g -shr 32) -eq $hi) { $lo = $g -band $M32; if ($lo -gt $maxLow) { $maxLow = $lo } } }
    $lo0 = $maxLow + 1000
    if ($lo0 + 2 -gt $M32) { Fail 'no room for new ids' }
    $new = @(); for ($k = 0; $k -lt 3; $k++) { $new += (($hi -shl 32) -bor ($lo0 + $k)) }
    foreach ($g in $new) { if ($used.Contains($g)) { Fail 'new id already in use' } }
    $pg, $cg, $gg = $new
    $parents = Arr $t $K_PARENTS
    $pStore = [array]::IndexOf($parents, [string]$sg)
    if ($pStore -lt 0) { $t = Append $t $K_PARENTS ([string]$sg); $pStore = $parents.Count; $parents = Arr $t $K_PARENTS }
    $t = Append $t $K_PARENTS ([string]$pg); $pProp = $parents.Count
    $t = Append $t $K_PARENTS ([string]$cg); $pCont = $parents.Count + 1
    # rows: house property, its parking container, the garage (as every Chapter 1 save has them)
    $rows = @(@($pg, $pStore, '2246522601', '3919519363'), @($cg, $pProp, '698741664', '3148509855'), @($gg, $pCont, '3054778715', '1220699669'))
    $row = $guids.Count
    foreach ($r in $rows) {
        $t = Append $t $K_GUID ([string]$r[0]); $t = Append $t $K_PARENT ([string]$r[1]); $t = Append $t $K_ITEM $r[2]
        $t = Append $t $K_SLOT $r[3]; $t = Append $t $K_QTY '1'; $t = Append $t $K_FLAG 'false'
        $t = Append $t $K_ITEMS ([string](($row -shl 4) -bor 1)); $row++
    }
    $secs[$iv] = $t
    $changes += 'house added as an owned property (3 rows)'
}
if ($estateIdx -ge 0) {
    $secs[$estateIdx] = $secs[$estateIdx].Replace($estateOld, $estateNew)
    $changes += 'estate flag set'
}
# rebuild the JSAV
$sb = New-Object Text.StringBuilder
[void]$sb.Append($head)
for ($i = 0; $i -lt $n; $i++) {
    $ents[$i][3] = [uint32]$sb.Length; $ents[$i][4] = [uint32]$secs[$i].Length
    [void]$sb.Append($secs[$i]); if ($i -lt $n - 1) { [void]$sb.Append($gaps[$i]) }
}
[void]$sb.Append($tail)
$pad = 2 + ((16 - (($sb.Length + 2) % 16)) % 16)
[void]$sb.Append([string]::new([char]0, $pad))
$nb = $L1.GetBytes($sb.ToString())
for ($i = 0; $i -lt $n; $i++) { for ($k = 0; $k -lt 5; $k++) { [BitConverter]::GetBytes([uint32]$ents[$i][$k]).CopyTo($nb, 16 + 20 * $i + 4 * $k) } }
[IO.File]::WriteAllBytes($outJ, $nb)
Say ('Edited: ' + ($changes -join ', '))

# ---------------- encrypt, read back, write as a new version ----------------
$new0 = Join-Path $Work 'new0'; $new1 = Join-Path $Work 'new1'; $back = Join-Path $Work 'back.jsav'
Say 'Encrypting with the save editor...'
Helper @('pack', $Game, $outJ, $old0, $old1, $new0, $new1)
Helper @('unpack', $Game, $new0, $back)
$h1 = (Get-FileHash -LiteralPath $outJ -Algorithm SHA256).Hash; $h2 = (Get-FileHash -LiteralPath $back -Algorithm SHA256).Hash
if ($h1 -ne $h2) { Fail 'the encrypted save did not read back the same' }
Say 'Read back: identical.'

$nn = (Get-ChildItem -LiteralPath $S.Dir -Directory | Where-Object { $_.Name -match '^v[1-9][0-9]*(\.new)?$' } |
    ForEach-Object { [int]($_.Name -replace '^v|\.new$', '') } | Measure-Object -Maximum).Maximum + 1
$staged = Join-Path $S.Dir "v$nn.new"; $final = Join-Path $S.Dir "v$nn"
New-Item -ItemType Directory -Path $staged | Out-Null
foreach ($f in Get-ChildItem -LiteralPath $S.Ver.FullName -File) {
    if ($f.Name -eq "$($S.Data)") { Copy-Item -LiteralPath $new0 -Destination (Join-Path $staged $f.Name) }
    elseif ($f.Name -eq "$($S.Head)") { Copy-Item -LiteralPath $new1 -Destination (Join-Path $staged $f.Name) }
    else { Copy-Item -LiteralPath $f.FullName -Destination (Join-Path $staged $f.Name) }
}
if ((Get-FileHash -LiteralPath (Join-Path $staged "$($S.Data)")).Hash -ne (Get-FileHash -LiteralPath $new0).Hash) {
    Remove-Item -LiteralPath $staged -Recurse -Force; Fail 'the copy into the save folder did not check out'
}
Rename-Item -LiteralPath $staged -NewName "v$nn"
if (-not $KeepWork) { Remove-Item -LiteralPath $Work -Recurse -Force }
Say ''
Write-Host "DONE. $($S.Name) now has Jason's house: $final" -ForegroundColor Green
Say "Load '$($S.Title)' in game. To undo, delete the folder v$nn (the old version $($S.Ver.Name) is still there),"
Say "or put back the backup in $Backup."
