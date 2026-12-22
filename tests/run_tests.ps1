# Runs every test of tigr_ramdisk_codec from a clean checkout.
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File tests\run_tests.ps1 [-Daomai PATH] [-Models G950,G960,G965] [-ReleaseModels PATH]
# Oracles: System.IO.Compression.GZipStream makes the gzip vectors and re-reads the module's output.
# Real ramdisks are cut from boot.img files under -ReleaseModels when that folder exists (optional).
param(
    [string]$Daomai = $(if ($env:DAOMAI) { $env:DAOMAI } else { 'daomai' }),
    [string[]]$Models = @('G950', 'G960', 'G965'),
    [string]$ReleaseModels = $(if ($env:RAMDISK_RELEASE_MODELS) { $env:RAMDISK_RELEASE_MODELS } else { 'E:\github\AOSP_16_R2\AOSP_16_R2\release_model' })
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression
$root = Split-Path $PSScriptRoot -Parent
$work = Join-Path $root ('work\t' + [guid]::NewGuid().ToString('N').Substring(0, 8))
$fix = Join-Path $root 'work\fixtures'
New-Item -ItemType Directory -Force $work | Out-Null
if (Test-Path $fix) { Remove-Item -Recurse -Force $fix }
New-Item -ItemType Directory -Force $fix | Out-Null
$failed = 0

function Get-Crc32([byte[]]$b, [int]$count) {
    $table = New-Object 'uint32[]' 256
    for ($i = 0; $i -lt 256; $i++) {
        [uint32]$c = $i
        for ($k = 0; $k -lt 8; $k++) { if ($c -band 1) { $c = [uint32](0xEDB88320 -bxor ($c -shr 1)) } else { $c = $c -shr 1 } }
        $table[$i] = $c
    }
    [uint32]$crc = [uint32]::MaxValue
    for ($i = 0; $i -lt $count; $i++) { $crc = $table[($crc -bxor $b[$i]) -band 255] -bxor ($crc -shr 8) }
    return [uint32]($crc -bxor [uint32]::MaxValue)
}
function Invoke-Gzip([byte[]]$data) {
    $ms = New-Object IO.MemoryStream
    $gz = New-Object IO.Compression.GZipStream($ms, [IO.Compression.CompressionMode]::Compress, $true)
    $gz.Write($data, 0, $data.Length); $gz.Dispose()
    return , $ms.ToArray()
}
function Invoke-Gunzip([byte[]]$data) {
    $gz = New-Object IO.Compression.GZipStream((New-Object IO.MemoryStream(, $data)), [IO.Compression.CompressionMode]::Decompress)
    $out = New-Object IO.MemoryStream
    $gz.CopyTo($out); $gz.Dispose()
    return , $out.ToArray()
}
function Invoke-Deflate([byte[]]$data) {
    $ms = New-Object IO.MemoryStream
    $d = New-Object IO.Compression.DeflateStream($ms, [IO.Compression.CompressionMode]::Compress, $true)
    $d.Write($data, 0, $data.Length); $d.Dispose()
    return , $ms.ToArray()
}
function Save([string]$name, [byte[]]$data) { [IO.File]::WriteAllBytes((Join-Path $fix $name), $data) }
function Same([byte[]]$a, [byte[]]$b) {
    if ($a.Length -ne $b.Length) { return $false }
    for ($i = 0; $i -lt $a.Length; $i++) { if ($a[$i] -ne $b[$i]) { return $false } }
    return $true
}

try {
    # ---- fixtures made by the .NET oracle
    $rng = New-Object System.Random 7
    $words = 'init', 'service', 'on', 'boot', 'class', 'main', 'user', 'root', 'setprop', 'write', 'mount', 'ext4', 'chmod', "`n"
    $sb = New-Object Text.StringBuilder
    while ($sb.Length -lt 300000) { [void]$sb.Append($words[$rng.Next($words.Length)]).Append(' ') }
    $raw = [Text.Encoding]::ASCII.GetBytes($sb.ToString())
    Save 'text.raw' $raw
    $gz = Invoke-Gzip $raw
    Save 'text.gz' $gz
    $raw2 = $raw[0..9999]
    Save 'multi.raw' ([byte[]]($raw + $raw2))
    Save 'multi.gz' ([byte[]]($gz + (Invoke-Gzip ([byte[]]$raw2))))
    Save 'padded.gz' ([byte[]]($gz + (New-Object byte[] 512)))
    $bad = $gz.Clone(); $bad[$bad.Length - 6] = $bad[$bad.Length - 6] -bxor 1; Save 'badcrc.gz' $bad
    Save 'trunc.gz' ([byte[]]$gz[0..($gz.Length - 20)])
    # header with FHCRC|FEXTRA|FNAME|FCOMMENT
    $part = [byte[]]$raw[0..4999]
    $hdr = [byte[]](31, 139, 8, 30, 1, 2, 3, 4, 0, 3, 4, 0, 65, 66, 67, 68) + [Text.Encoding]::ASCII.GetBytes('name.txt') + [byte]0 + [Text.Encoding]::ASCII.GetBytes('a comment') + [byte]0
    $h16 = (Get-Crc32 $hdr $hdr.Length) -band 65535
    $tail = [BitConverter]::GetBytes([uint32](Get-Crc32 $part $part.Length)) + [BitConverter]::GetBytes([uint32]$part.Length)
    Save 'flags.gz' ([byte[]]($hdr + [byte[]](($h16 -band 255), (($h16 -shr 8) -band 255)) + (Invoke-Deflate $part) + $tail))
    Save 'badhcrc.gz' ([byte[]]($hdr + [byte[]]((($h16 -bxor 1) -band 255), (($h16 -shr 8) -band 255)) + (Invoke-Deflate $part) + $tail))

    # ---- real ramdisks (boot.img header v0: kernel size @8, ramdisk size @16, page size @36)
    foreach ($m in $Models) {
        if (-not (Test-Path -LiteralPath $ReleaseModels)) { break }
        $bi = Join-Path $ReleaseModels "$m\ref\boot.img"
        if (-not (Test-Path $bi)) { continue }
        $b = [IO.File]::ReadAllBytes($bi)
        $k = [BitConverter]::ToUInt32($b, 8); $r = [BitConverter]::ToUInt32($b, 16); $pg = [BitConverter]::ToUInt32($b, 36)
        $off = $pg + [math]::Ceiling($k / $pg) * $pg
        $rd = New-Object byte[] $r
        [Array]::Copy($b, $off, $rd, 0, $r)
        Save "real_$m.rd" $rd
        if ($rd[0] -eq 31 -and $rd[1] -eq 139) { Save "real_$m.cpio" (Invoke-Gunzip $rd) } else { Save "real_$m.cpio" $rd }
    }

    # ---- dependencies for the scratch build
    # Dependencies are looked up beside this repository (../tigr_x), as the CI does; a missing one
    # (tigr_lz4 is used only as a cross-check oracle) is cloned from GitHub at the given tag.
    $parent = Split-Path $root -Parent
    $paths = @('--path', $root)
    $deps = [ordered]@{ tigr_compression = 'v0.3.1'; tigr_deflate = 'v0.4.0'; tigr_base64 = 'v0.2.1'; tigr_bytesutil = 'v0.2.1'; tigr_lz4 = 'v0.1.5'; tigr_fs = 'v0.2.2'; tigr_win32 = 'v0.2.2' }
    foreach ($name in $deps.Keys) {
        $dir = Join-Path $parent $name
        if (-not (Test-Path $dir)) {
            $dir = Join-Path $work $name
            git clone --quiet --depth 1 --branch $deps[$name] "https://github.com/conkiubebong/$name.git" $dir
            if ($LASTEXITCODE -ne 0) { throw "cannot get $name" }
        }
        $paths += @('--path', $dir)
    }
    $exe = Join-Path $work 'test_codec.exe'
    & $Daomai build (Join-Path $PSScriptRoot 'test_codec.tg') @paths --target=windows -o $exe
    if ($LASTEXITCODE -ne 0) { Write-Host 'FAILED test_codec (build)'; $failed++ }
    else {
        Push-Location $root
        try { & $exe; if ($LASTEXITCODE -ne 0) { Write-Host "FAILED test_codec (exit $LASTEXITCODE)"; $failed++ } } finally { Pop-Location }

        # ---- the module's output must be readable by the standard gunzip
        $checks = @(@('mine_text_1.gz', 'text.raw'), @('mine_text_6.gz', 'text.raw'), @('mine_text_9.gz', 'text.raw'))
        foreach ($m in $Models) { foreach ($l in 6, 9) { $checks += , @("mine_${m}_$l.gz", "real_$m.cpio") } }
        $n = 0
        foreach ($c in $checks) {
            $a = Join-Path $fix $c[0]; $e = Join-Path $fix $c[1]
            if (-not (Test-Path $a)) { continue }
            if (Same (Invoke-Gunzip ([IO.File]::ReadAllBytes($a))) ([IO.File]::ReadAllBytes($e))) { $n++ } else { Write-Host "FAILED GZipStream cannot read $($c[0])"; $failed++ }
        }
        Write-Host "GZipStream read $n of the module's gzip outputs"
    }
} finally {
    Remove-Item -Recurse -Force $work -ErrorAction SilentlyContinue
    Remove-Item -Recurse -Force $fix -ErrorAction SilentlyContinue
}
if ($failed -gt 0) { Write-Host "FAILED: $failed step(s)"; exit 1 }
Write-Host 'ALL TEST FILES PASSED'
exit 0
