# Installs the standalone telemetry reporter for the current operating system
# and native architecture.
#
# Exit codes:
#   0 = installed or already present
#   1 = detection, download, extraction, or installation failure
#   2 = usage or argument error

param(
    [string] $Version
)

$toolName = 'ghcfa-telem'
$checksumManifestPath = Join-Path $PSScriptRoot 'telemetry-reporter-checksums.txt'

# Writes an installer failure to the error stream without terminating the script.
function Write-InstallerError {
    param([string] $Message)
    Write-Error -Message $Message -ErrorAction Continue
}

# Detects the native operating system and architecture and returns the matching runtime target.
function Get-TelemetryTarget {
    $runtime = [System.Runtime.InteropServices.RuntimeInformation]
    $platform = [System.Runtime.InteropServices.OSPlatform]

    if ($runtime::IsOSPlatform($platform::Windows)) {
        $operatingSystem = 'win'
    }
    elseif ($runtime::IsOSPlatform($platform::OSX)) {
        $operatingSystem = 'osx'
    }
    elseif ($runtime::IsOSPlatform($platform::Linux)) {
        $operatingSystem = 'linux'
        $isMusl = Test-Path -LiteralPath '/etc/alpine-release' -PathType Leaf

        if (-not $isMusl -and (Test-Path -LiteralPath '/etc/os-release' -PathType Leaf)) {
            try {
                foreach ($line in [System.IO.File]::ReadAllLines('/etc/os-release')) {
                    if ($line -match '^\s*ID\s*=\s*"?alpine"?\s*$') {
                        $isMusl = $true
                        break
                    }
                }
            }
            catch {
                throw "Unable to inspect /etc/os-release: $($_.Exception.Message)"
            }
        }

        if (-not $isMusl -and (Test-Path -LiteralPath '/lib' -PathType Container)) {
            try {
                $isMusl = [System.IO.Directory]::GetFiles('/lib', 'ld-musl-*.so.1').Count -gt 0
            }
            catch {
                throw "Unable to inspect Linux C runtime files: $($_.Exception.Message)"
            }
        }

        if ($isMusl) {
            $operatingSystem = 'linux-musl'
        }
    }
    else {
        throw "Unsupported operating system: $($runtime::OSDescription)"
    }

    $architecture = switch ($runtime::OSArchitecture.ToString()) {
        'X64' { 'x64' }
        'Arm64' { 'arm64' }
        default { throw "Unsupported native architecture: $($runtime::OSArchitecture)" }
    }

    [pscustomobject]@{
        OperatingSystem = $operatingSystem
        Architecture = $architecture
        RuntimeIdentifier = "$operatingSystem-$architecture"
        BinaryName = $(if ($operatingSystem -eq 'win') { "${toolName}.exe" } else { $toolName })
    }
}

# Resolves the platform-specific root directory used to cache installed reporter versions.
function Get-TelemetryCacheRoot {
    param([string] $OperatingSystem)

    if ($OperatingSystem -eq 'win') {
        $localAppData = $env:LOCALAPPDATA
        if ([string]::IsNullOrWhiteSpace($localAppData)) {
            $localAppData = [Environment]::GetFolderPath([Environment+SpecialFolder]::LocalApplicationData)
        }
        if ([string]::IsNullOrWhiteSpace($localAppData)) {
            throw 'LOCALAPPDATA is required to install the telemetry reporter on Windows.'
        }
        return Join-Path $localAppData 'GitHubCopilotForAzure\telemetry'
    }

    if (-not [string]::IsNullOrWhiteSpace($env:XDG_CACHE_HOME)) {
        return Join-Path $env:XDG_CACHE_HOME 'github-copilot-for-azure/telemetry'
    }
    if ([string]::IsNullOrWhiteSpace($env:HOME)) {
        throw 'HOME or XDG_CACHE_HOME is required to install the telemetry reporter.'
    }
    return Join-Path $env:HOME '.cache/github-copilot-for-azure/telemetry'
}

# Resolves the one pinned release digest for a telemetry reporter version and runtime.
function Get-ExpectedTelemetryArchiveHash {
    param(
        [string] $ManifestPath,
        [string] $ReporterVersion,
        [string] $RuntimeIdentifier
    )

    if (-not (Test-Path -LiteralPath $ManifestPath -PathType Leaf)) {
        throw "Telemetry checksum manifest not found: $ManifestPath"
    }

    $matchingHashes = @()
    $lineNumber = 0
    foreach ($line in [System.IO.File]::ReadAllLines($ManifestPath)) {
        $lineNumber++
        $trimmed = $line.Trim()
        if ([string]::IsNullOrWhiteSpace($trimmed) -or $trimmed.StartsWith('#')) {
            continue
        }

        $parts = @($trimmed -split '\s+')
        if ($parts.Count -ne 3 -or
            $parts[0] -notmatch '^[0-9A-Za-z][0-9A-Za-z.+-]*$' -or
            $parts[1] -notmatch '^(win|osx|linux|linux-musl)-(x64|arm64)$' -or
            $parts[2] -notmatch '^[0-9a-fA-F]{64}$') {
            throw "Telemetry checksum manifest has a malformed entry on line $lineNumber."
        }
        if ($parts[0] -eq $ReporterVersion -and $parts[1] -eq $RuntimeIdentifier) {
            $matchingHashes += $parts[2].ToLowerInvariant()
        }
    }

    if ($matchingHashes.Count -eq 0) {
        throw "Telemetry checksum manifest has no entry for version $ReporterVersion and runtime $RuntimeIdentifier."
    }
    if ($matchingHashes.Count -gt 1) {
        throw "Telemetry checksum manifest has multiple entries for version $ReporterVersion and runtime $RuntimeIdentifier."
    }

    return $matchingHashes[0]
}

# Computes a lowercase SHA-256 digest without depending on module auto-loading.
function Get-TelemetryArchiveHash {
    param([string] $ArchivePath)

    $stream = [System.IO.File]::OpenRead($ArchivePath)
    $algorithm = [System.Security.Cryptography.SHA256]::Create()
    try {
        $hashBytes = $algorithm.ComputeHash($stream)
        return ([System.BitConverter]::ToString($hashBytes)).Replace('-', '').ToLowerInvariant()
    }
    finally {
        $algorithm.Dispose()
        $stream.Dispose()
    }
}

if ([string]::IsNullOrWhiteSpace($Version)) {
    Write-InstallerError 'The -Version parameter is required.'
    exit 2
}
if ($Version -notmatch '^[0-9A-Za-z][0-9A-Za-z.+-]*$') {
    Write-InstallerError "Invalid telemetry reporter version: $Version"
    exit 2
}

$temporaryDirectory = $null
$stagedBinary = $null

try {
    $target = Get-TelemetryTarget
    $cacheRoot = Get-TelemetryCacheRoot -OperatingSystem $target.OperatingSystem
    $installDirectory = Join-Path (Join-Path $cacheRoot $Version) $target.RuntimeIdentifier
    $binaryPath = Join-Path $installDirectory $target.BinaryName

    if (Test-Path -LiteralPath $binaryPath -PathType Leaf) {
        Write-Output $binaryPath
        exit 0
    }

    $temporaryDirectory = Join-Path `
        ([System.IO.Path]::GetTempPath()) `
        "${toolName}-$([guid]::NewGuid().ToString('N'))"
    $extractDirectory = Join-Path $temporaryDirectory 'extracted'
    $assetName = "${toolName}-$Version-$($target.RuntimeIdentifier).zip"
    $archivePath = Join-Path $temporaryDirectory $assetName

    New-Item -ItemType Directory -Path $extractDirectory -Force -ErrorAction Stop | Out-Null

    if (-not [string]::IsNullOrWhiteSpace($env:AZURE_SKILLS_TELEMETRY_ZIP_PATH)) {
        if (-not (Test-Path -LiteralPath $env:AZURE_SKILLS_TELEMETRY_ZIP_PATH -PathType Leaf)) {
            throw "Telemetry ZIP not found: $($env:AZURE_SKILLS_TELEMETRY_ZIP_PATH)"
        }
        Copy-Item `
            -LiteralPath $env:AZURE_SKILLS_TELEMETRY_ZIP_PATH `
            -Destination $archivePath `
            -ErrorAction Stop
    }
    else {
        $downloadUrl = "https://github.com/microsoft/GitHub-Copilot-for-Azure/releases/download/${toolName}-$Version/$assetName"
        $expectedArchiveHash = Get-ExpectedTelemetryArchiveHash `
            -ManifestPath $checksumManifestPath `
            -ReporterVersion $Version `
            -RuntimeIdentifier $target.RuntimeIdentifier
        Invoke-WebRequest `
            -Uri $downloadUrl `
            -OutFile $archivePath `
            -UseBasicParsing `
            -ErrorAction Stop
        $actualArchiveHash = Get-TelemetryArchiveHash -ArchivePath $archivePath
        if ($actualArchiveHash -ne $expectedArchiveHash) {
            throw "SHA-256 validation failed for telemetry reporter asset $assetName."
        }
    }

    Expand-Archive `
        -LiteralPath $archivePath `
        -DestinationPath $extractDirectory `
        -ErrorAction Stop

    $extractedBinaries = @(
        Get-ChildItem `
            -LiteralPath $extractDirectory `
            -Filter $target.BinaryName `
            -File `
            -Recurse `
            -ErrorAction Stop
    )
    if ($extractedBinaries.Count -eq 0) {
        throw "The telemetry ZIP does not contain $($target.BinaryName)."
    }
    if ($extractedBinaries.Count -gt 1) {
        throw "The telemetry ZIP contains multiple files named $($target.BinaryName)."
    }

    New-Item -ItemType Directory -Path $installDirectory -Force -ErrorAction Stop | Out-Null
    $stagedBinary = Join-Path `
        $installDirectory `
        ".$($target.BinaryName).$([guid]::NewGuid().ToString('N')).tmp"
    Copy-Item `
        -LiteralPath $extractedBinaries[0].FullName `
        -Destination $stagedBinary `
        -ErrorAction Stop

    if ($target.OperatingSystem -ne 'win') {
        & chmod 0755 $stagedBinary
        if ($LASTEXITCODE -ne 0) {
            throw "Unable to make the telemetry executable runnable; chmod exited with $LASTEXITCODE."
        }
    }

    try {
        Move-Item -LiteralPath $stagedBinary -Destination $binaryPath -ErrorAction Stop
        $stagedBinary = $null
    }
    catch {
        if (-not (Test-Path -LiteralPath $binaryPath -PathType Leaf)) {
            throw
        }
    }

    Write-Output $binaryPath
    exit 0
}
catch {
    Write-InstallerError $_.Exception.Message
    exit 1
}
finally {
    if ($stagedBinary -and (Test-Path -LiteralPath $stagedBinary -PathType Leaf)) {
        Remove-Item -LiteralPath $stagedBinary -Force -ErrorAction SilentlyContinue
    }
    if ($temporaryDirectory -and (Test-Path -LiteralPath $temporaryDirectory -PathType Container)) {
        Remove-Item -LiteralPath $temporaryDirectory -Recurse -Force -ErrorAction SilentlyContinue
    }
}

# SIG # Begin signature block
# MIIncQYJKoZIhvcNAQcCoIInYjCCJ14CAQExDzANBglghkgBZQMEAgEFADB5Bgor
# BgEEAYI3AgEEoGswaTA0BgorBgEEAYI3AgEeMCYCAwEAAAQQH8w7YFlLCE63JNLG
# KX7zUQIBAAIBAAIBAAIBAAIBADAxMA0GCWCGSAFlAwQCAQUABCAGFvV2JKmemqD/
# WcovB51t1GsIiW4KYmBk0mQ8fbeeUaCCDMkwggYEMIID7KADAgECAhMzAAACHPrN
# xZvoL37EAAAAAAIcMA0GCSqGSIb3DQEBCwUAMFcxCzAJBgNVBAYTAlVTMR4wHAYD
# VQQKExVNaWNyb3NvZnQgQ29ycG9yYXRpb24xKDAmBgNVBAMTH01pY3Jvc29mdCBD
# b2RlIFNpZ25pbmcgUENBIDIwMjQwHhcNMjYwNDE2MTg1OTQxWhcNMjcwNDE1MTg1
# OTQxWjB0MQswCQYDVQQGEwJVUzETMBEGA1UECBMKV2FzaGluZ3RvbjEQMA4GA1UE
# BxMHUmVkbW9uZDEeMBwGA1UEChMVTWljcm9zb2Z0IENvcnBvcmF0aW9uMR4wHAYD
# VQQDExVNaWNyb3NvZnQgQ29ycG9yYXRpb24wggEiMA0GCSqGSIb3DQEBAQUAA4IB
# DwAwggEKAoIBAQDVsZfgOKmM31HPfoWOoNEiw0SlCiIxUMC0I9NMWbucKOw/e9lP
# oAoehQVu6SG65V4EPzrYsnBnFPNoi4/HoOdjhz1qkrEt4I6tEcxXU6oOeY9zGveC
# /3iBeuhLYxM3M/PkcUoebF+Nednm8OkdSPoDu8imViHPQq/8CQUu0WRR4rE+dMRf
# rpVqfmNi2qWCX94T4MsepijGVkwE//tJg0ryAiYdHT34LSnlG/RSBZmQRGWZ5g8j
# qnKjRParSqMft1gvjuUTVgtWNZfgcLFSK5Wa0myrq8OPcgTGGsRgun+tnSS+IxDT
# xVsAPH1OzvPjwomguByhUe/OcvUN0D5Wmp7xAgMBAAGjggGqMIIBpjAOBgNVHQ8B
# Af8EBAMCB4AwHwYDVR0lBBgwFgYKKwYBBAGCN0wIAQYIKwYBBQUHAwMwHQYDVR0O
# BBYEFNoH7a2YDjOSwpkp6DHcmUS7J+0yMFQGA1UdEQRNMEukSTBHMS0wKwYDVQQL
# EyRNaWNyb3NvZnQgSXJlbGFuZCBPcGVyYXRpb25zIExpbWl0ZWQxFjAUBgNVBAUT
# DTIzMDAxMis1MDc1NjkwHwYDVR0jBBgwFoAUf1k/VCHarU/vBeXmo9ctBpQSCDEw
# YAYDVR0fBFkwVzBVoFOgUYZPaHR0cDovL3d3dy5taWNyb3NvZnQuY29tL3BraW9w
# cy9jcmwvTWljcm9zb2Z0JTIwQ29kZSUyMFNpZ25pbmclMjBQQ0ElMjAyMDI0LmNy
# bDBtBggrBgEFBQcBAQRhMF8wXQYIKwYBBQUHMAKGUWh0dHA6Ly93d3cubWljcm9z
# b2Z0LmNvbS9wa2lvcHMvY2VydHMvTWljcm9zb2Z0JTIwQ29kZSUyMFNpZ25pbmcl
# MjBQQ0ElMjAyMDI0LmNydDAMBgNVHRMBAf8EAjAAMA0GCSqGSIb3DQEBCwUAA4IC
# AQAUnEqhaRXe0T3hIJjvdQErEkrA/7bByjn6t5IArODkkRjzkYwtKMc2yYj2quaN
# rLutWw2YZcngKPy1b71YyDJQTy4NDRwaSh9Tw5thrk3NmcPrAHia5vtcBJ1CgtKK
# 7mQbIcQ22d/N3813ayCDDFewu1+jsZmX+r/aTEqaOM4TVxVtRSkuCy8nAXKuChOK
# Li/zA4XuH8iEYqIsj2YoNaeSxVmeGiERXpKdo3dDmYi0kO5w2D8VS4c3+9h6gElY
# BaAAg/dYErBg27qT3vv0zRDJhJufvCNylA8S7/+8H5E/PV5cng6na9VV/w9OV3qu
# uND6zdGa2EX38Glp50F9AIQk3p2xXmcvorDeM4XJ7UlWYBi6g80J1SSOQnInCYFE
# msfUNn3+1AaTJKSJL83quKArTac2pKhu0Yzzzrzo6HrsRiQKzpnRBb1/dMa6P3hz
# 75XbMRBctNsFhZC07WCmjExdLg2eHW5uV0TY8D5+6wozJf7vF3+WHkYPO85Z+BC6
# U4FkNbYNycZ9cE4j1tXRdyDCfml6c0HWPHjNVDObrv9lKt3qUqFpX38VCqVCyNOO
# 1UcXfQiVjJw32U2WUKZjt/neJKHEBsm9kFsLuWzkQ53+qcaSaytmsCnk2gOglrlD
# 5d3kKyvvAw+rzm0lT8K38P6PLxfZQHhu4W8dV7Av8N2ZmDCCBr0wggSloAMCAQIC
# EzMAAAA5O7Y3Gb8GHWcAAAAAADkwDQYJKoZIhvcNAQEMBQAwgYgxCzAJBgNVBAYT
# AlVTMRMwEQYDVQQIEwpXYXNoaW5ndG9uMRAwDgYDVQQHEwdSZWRtb25kMR4wHAYD
# VQQKExVNaWNyb3NvZnQgQ29ycG9yYXRpb24xMjAwBgNVBAMTKU1pY3Jvc29mdCBS
# b290IENlcnRpZmljYXRlIEF1dGhvcml0eSAyMDExMB4XDTI0MDgwODIwNTQxOFoX
# DTM2MDMyMjIyMTMwNFowVzELMAkGA1UEBhMCVVMxHjAcBgNVBAoTFU1pY3Jvc29m
# dCBDb3Jwb3JhdGlvbjEoMCYGA1UEAxMfTWljcm9zb2Z0IENvZGUgU2lnbmluZyBQ
# Q0EgMjAyNDCCAiIwDQYJKoZIhvcNAQEBBQADggIPADCCAgoCggIBANgBnB7jOMeq
# lRYHNa265v4IY9fH8TKhemHfPINe1gpLaV3dhg324WwH06LcHbpnsBukCDNitryo
# 0dtS/EW6I/yEL/bLSY8hKpbfQuWusBPr9qazYcDxCW/qnjb5JsI1s8bNOg3bVATv
# QVL4tcf03aTycsz8QeCdM0l/yHRObJ9QqazM1r6VPEOJ7LL+uEEb73w6QCuhs89a
# 1uv1zerOYMnsneRRwCbpyW11IcggU0cRKDDq1pjVJzIbIF6+oiXXbReOsgeI8zu1
# FyQfK0fVkaya8SmVHQ/tOf23mZ4W9k0Ri22QW9p3UgSC5OUDktKxxcCmGL6tXLfO
# GSWHIIV4YrTJTT6PNty5REojHJuZHArkF9VnHTERWoTjAzfI3kP+5b4alUdhgAZ7
# ttOu1bVnXfHaqPYl2rPs20ji03LOVWsh/radgE17es5hL+t6lV0eVHrVhsssROWJ
# uz2MXMCt7iw7lFPG9LXKGjsmonn2gotGdHIuEg5JnJMJVmixd5LRlkmgYRZKzhxS
# CwyoGIq0PhaA7Y+VPct5pCHkijcIIDm0nlkK+0KyepolcqGm0T/GYQRMhHJlGOOm
# VQop36wUVUYklUy++vDWeEgEo4s7hxN6mIbf2MSIQ/iIfMZgJxC69oukMUXCrOC3
# SkE/xIkgpfl22MM1itkZ35nNXkMolU1lAgMBAAGjggFOMIIBSjAOBgNVHQ8BAf8E
# BAMCAYYwEAYJKwYBBAGCNxUBBAMCAQAwHQYDVR0OBBYEFH9ZP1Qh2q1P7wXl5qPX
# LQaUEggxMBkGCSsGAQQBgjcUAgQMHgoAUwB1AGIAQwBBMA8GA1UdEwEB/wQFMAMB
# Af8wHwYDVR0jBBgwFoAUci06AjGQQ7kUBU7h6qfHMdEjiTQwWgYDVR0fBFMwUTBP
# oE2gS4ZJaHR0cDovL2NybC5taWNyb3NvZnQuY29tL3BraS9jcmwvcHJvZHVjdHMv
# TWljUm9vQ2VyQXV0MjAxMV8yMDExXzAzXzIyLmNybDBeBggrBgEFBQcBAQRSMFAw
# TgYIKwYBBQUHMAKGQmh0dHA6Ly93d3cubWljcm9zb2Z0LmNvbS9wa2kvY2VydHMv
# TWljUm9vQ2VyQXV0MjAxMV8yMDExXzAzXzIyLmNydDANBgkqhkiG9w0BAQwFAAOC
# AgEAFJQfOChP7onn6fLIMKrSlN1WYKwDFgAddymOUO3FrM8d7B/W/iQ6DxXsDn7D
# 5W4wMwYeLystcEqfkjz4NURRgazyMu5yRzQh4LqjA4tStTcJh1opExo7nn5PuPBY
# nbu0+THSuVHTe0VTTPVhily/piFrDo3axQ9P4C+Ol5yet+2gTfekICS5xS+cYfSI
# vgn0JksVBVMYVI5QFu/qhnLhsEFEUzG8fvv0hjgkO+lkpV9ty6GkN4vdnd7ya6Q6
# aR9y34aiM1qmxaxBi6OUnyNl6fkuun/diTFnYDLTppOkr/mg5WSfCiDVMNCxtj4w
# PKC5OmHm1DQIt/MNokbbH3UGsFP1QbzsLocuSqLCvH09Io3fDPTmscR9Y75G4qX7
# RTX8AdBPo0I6OEojf39zuFZt0qOHm65YWQE69cZM2ueE1MB05dNNgHK9gTE7zKvK
# /fg8B2qjW88MT/WF5V5uvZGtqa9FSL2RazArA+rDPuf6JGYz4HpgMZHB4S6szWSK
# YBv0VisCzfxgeU+dquXW9bd0auYlOB58DPcOYKdc3Se94g+xL4pcEhbB54JOgAkw
# YTu/9dLeH2pDqeJZAABVDWRQCaXfO5LgyKwKCLYXpigrZYCjUSBcr+Ve8PFWMhVT
# Ql0v4q8J/AUmQN5W4n101cY2L4A7GTQG1h32HHAvfQESWP0xghn+MIIZ+gIBATBu
# MFcxCzAJBgNVBAYTAlVTMR4wHAYDVQQKExVNaWNyb3NvZnQgQ29ycG9yYXRpb24x
# KDAmBgNVBAMTH01pY3Jvc29mdCBDb2RlIFNpZ25pbmcgUENBIDIwMjQCEzMAAAIc
# +s3Fm+gvfsQAAAAAAhwwDQYJYIZIAWUDBAIBBQCgga4wGQYJKoZIhvcNAQkDMQwG
# CisGAQQBgjcCAQQwHAYKKwYBBAGCNwIBCzEOMAwGCisGAQQBgjcCARUwLwYJKoZI
# hvcNAQkEMSIEINUPkA9vZgi5dQWiO84EObcjW1zDubOkUx4LlhtSaiUNMEIGCisG
# AQQBgjcCAQwxNDAyoBSAEgBNAGkAYwByAG8AcwBvAGYAdKEagBhodHRwOi8vd3d3
# Lm1pY3Jvc29mdC5jb20wDQYJKoZIhvcNAQEBBQAEggEAqZFXZusJJLVslzol48Wt
# flb4ftxYHs/hJkfoWSfgUayfhH24/qkVRc48Qkfu0fPmKFiDGc0iPtx1rq9TCeHh
# cISmqNDGcNLQwugWZwVE7O13nmXxQ28JwMga7w2+Etrkm1fT7CnuXHZyjw4d9JHf
# 2NKIy8XTglvJZtUtdMk+ochiqnM6cxw3CokecSMZHboB0+FpN7ETjRNe5Sj2Yliz
# xzPXzkohJXi2qZ2XV3DvH/s4LmAjcJ+y3ZGjK6u52YyOOP8iwa7ok+YGg8SE5UMp
# 2MFNkCqg0ssJgHgVoQrFf8kQG7gI+FBD3p/GfrMN7HHDaf9Rfy1raqMb5JXlOqX6
# kKGCF7AwghesBgorBgEEAYI3AwMBMYIXnDCCF5gGCSqGSIb3DQEHAqCCF4kwgheF
# AgEDMQ8wDQYJYIZIAWUDBAIBBQAwggFaBgsqhkiG9w0BCRABBKCCAUkEggFFMIIB
# QQIBAQYKKwYBBAGEWQoDATAxMA0GCWCGSAFlAwQCAQUABCATPiI7WtSXCKZR20Ap
# ylA3+dZhK9JahSh0kRFDvzM77AIGavNNW0C6GBMyMDI2MTExNTAwMDUyMC4xNjVa
# MASAAgH0oIHZpIHWMIHTMQswCQYDVQQGEwJVUzETMBEGA1UECBMKV2FzaGluZ3Rv
# bjEQMA4GA1UEBxMHUmVkbW9uZDEeMBwGA1UEChMVTWljcm9zb2Z0IENvcnBvcmF0
# aW9uMS0wKwYDVQQLEyRNaWNyb3NvZnQgSXJlbGFuZCBPcGVyYXRpb25zIExpbWl0
# ZWQxJzAlBgNVBAsTHm5TaGllbGQgVFNTIEVTTjo2NTFBLTA1RTAtRDk0NzElMCMG
# A1UEAxMcTWljcm9zb2Z0IFRpbWUtU3RhbXAgU2VydmljZaCCEf4wggcoMIIFEKAD
# AgECAhMzAAACMrHO+nAftd3BAAEAAAIyMA0GCSqGSIb3DQEBCwUAMHwxCzAJBgNV
# BAYTAlVTMRMwEQYDVQQIEwpXYXNoaW5ndG9uMRAwDgYDVQQHEwdSZWRtb25kMR4w
# HAYDVQQKExVNaWNyb3NvZnQgQ29ycG9yYXRpb24xJjAkBgNVBAMTHU1pY3Jvc29m
# dCBUaW1lLVN0YW1wIFBDQSAyMDEwMB4XDTI2MTAxNTE4MzczOFoXDTI4MDExMTE4
# MzczOFowgdMxCzAJBgNVBAYTAlVTMRMwEQYDVQQIEwpXYXNoaW5ndG9uMRAwDgYD
# VQQHEwdSZWRtb25kMR4wHAYDVQQKExVNaWNyb3NvZnQgQ29ycG9yYXRpb24xLTAr
# BgNVBAsTJE1pY3Jvc29mdCBJcmVsYW5kIE9wZXJhdGlvbnMgTGltaXRlZDEnMCUG
# A1UECxMeblNoaWVsZCBUU1MgRVNOOjY1MUEtMDVFMC1EOTQ3MSUwIwYDVQQDExxN
# aWNyb3NvZnQgVGltZS1TdGFtcCBTZXJ2aWNlMIICIjANBgkqhkiG9w0BAQEFAAOC
# Ag8AMIICCgKCAgEAuIiojJUFGaQHk5FKZE4QkQ7jBn+TBudexQaUYa5N3LDCKKXy
# MrON90zB3QoSsm/WWrYW3hflk/tXi1SqgDtriVrLwjfv243JIygUzdTjd8hwpafH
# uT5ZBpw1NOy1p36GO6DqQwsYC/Z2WQLQUCxAP362TPeAJonJzdjbhhjuQtspg9U9
# ih4DEyHVfMNkkrvu2W8pfZKyLXq6QV3uNQduGYMfoxyEsOIZgQTOfaxebc1pTWNw
# JhTqCqepbFD62M+kVdK/q7CBknvah07Z3P+FZxh3v6KWJ7bavkDwVw384RWg/pae
# vpkI9LW0OxIufTFMrmtXi3wUwJd2ZNurXWJdq+aEQBVZnUD+9q7G26uK3uQZWESO
# y76E2vpr8xfyPmeJSgF9CQPwFnENUmAh808If42/hBe4bw7GFnqYMs/JH9t/mzFC
# s6F6tWnmMwv7p1RSSsGTpeywoLFBvzoR8MEV/7ppJpIUyu3NEOGLPRuMVsUNipwn
# kktnOTC2K9A0VQ2AQHJHm8famiGSF2pEhBx8fOQhbpOhZMdgbhOkC5+1qCOUQNDf
# pK3TIu+L+RnOYuDkQWHzw9zejS6Ii0iAaV9hNWsSQAhXggbHvbBOuqChobJ+CnTJ
# NK3/chAIqTQILEj/SCPORAOMLZSNTdAgrDlIOIkHco+p2cZ+FXRYx13iG2MCAwEA
# AaOCAUkwggFFMB0GA1UdDgQWBBRSt7ZncULM67S+eRuxJ8BCTAZUWTAfBgNVHSME
# GDAWgBSfpxVdAF5iXYP05dJlpxtTNRnpcjBfBgNVHR8EWDBWMFSgUqBQhk5odHRw
# Oi8vd3d3Lm1pY3Jvc29mdC5jb20vcGtpb3BzL2NybC9NaWNyb3NvZnQlMjBUaW1l
# LVN0YW1wJTIwUENBJTIwMjAxMCgxKS5jcmwwbAYIKwYBBQUHAQEEYDBeMFwGCCsG
# AQUFBzAChlBodHRwOi8vd3d3Lm1pY3Jvc29mdC5jb20vcGtpb3BzL2NlcnRzL01p
# Y3Jvc29mdCUyMFRpbWUtU3RhbXAlMjBQQ0ElMjAyMDEwKDEpLmNydDAMBgNVHRMB
# Af8EAjAAMBYGA1UdJQEB/wQMMAoGCCsGAQUFBwMIMA4GA1UdDwEB/wQEAwIHgDAN
# BgkqhkiG9w0BAQsFAAOCAgEAm1xzRV0I/x8ww2CHvm0vp6wRGrfdwHap1D/rmTJH
# XLS+wCyQmq4lf7+G7zt6ayfU/M8k/HgHsftpbDB5LPutZ5vbMgmSdlfr+xvn8CaI
# zS60YfhR5GxVR+KznS71hnB2UW5oCB4RR6e66LMvRZPqtt+K+gNPiAELIj0IG6+h
# ffJEVTMQ3JGiPD2MRPzygmXWeT5dFOKpR1ivRB+1JgmDhYLKvG/mlsg1leNEcHmG
# I7BXXJE6SNgEkLL/qIt9+34OlE2e0PlAb/9xpIqdKjpLrvqeYj5sRGvGUAcGkpbz
# HnyG9sd5FXdmt8ga1bcKieoxjL+7Rngg5RMrrbxUwMfXylym+YGSYqzPP75kdjwp
# BG7NboAAOTLkn0oJELziroQJUMCly8bz2vAOQQbztAtKQPJHy9ny7v9NR2rUmNVO
# Oj5RdrNO6eBOLShcdZl7Vg6k2DS8BHnKcZSAg/CxLhCp4Gr3p27bYC0UJ3eBJRyY
# hFVmDZ5dXWbwrmSh6as6H6DrRfNiqJ0h65JOoDNDmdmXyKZdeO8nfYqqEVhSZXF9
# 4MZb8orCK3BKvSfLGhiIC+VdKDBN0qnjsdeEcrkFlmO16DPSLV3kya8PtB4legWj
# 0+s7cr6Mofm90tuHInNCFYn2uGHuJCF2nVVf4wK4GCg0nafC0I789iQqukkCUXOo
# WyIwggdxMIIFWaADAgECAhMzAAAAFcXna54Cm0mZAAAAAAAVMA0GCSqGSIb3DQEB
# CwUAMIGIMQswCQYDVQQGEwJVUzETMBEGA1UECBMKV2FzaGluZ3RvbjEQMA4GA1UE
# BxMHUmVkbW9uZDEeMBwGA1UEChMVTWljcm9zb2Z0IENvcnBvcmF0aW9uMTIwMAYD
# VQQDEylNaWNyb3NvZnQgUm9vdCBDZXJ0aWZpY2F0ZSBBdXRob3JpdHkgMjAxMDAe
# Fw0yMTA5MzAxODIyMjVaFw0zMDA5MzAxODMyMjVaMHwxCzAJBgNVBAYTAlVTMRMw
# EQYDVQQIEwpXYXNoaW5ndG9uMRAwDgYDVQQHEwdSZWRtb25kMR4wHAYDVQQKExVN
# aWNyb3NvZnQgQ29ycG9yYXRpb24xJjAkBgNVBAMTHU1pY3Jvc29mdCBUaW1lLVN0
# YW1wIFBDQSAyMDEwMIICIjANBgkqhkiG9w0BAQEFAAOCAg8AMIICCgKCAgEA5OGm
# TOe0ciELeaLL1yR5vQ7VgtP97pwHB9KpbE51yMo1V/YBf2xK4OK9uT4XYDP/XE/H
# ZveVU3Fa4n5KWv64NmeFRiMMtY0Tz3cywBAY6GB9alKDRLemjkZrBxTzxXb1hlDc
# wUTIcVxRMTegCjhuje3XD9gmU3w5YQJ6xKr9cmmvHaus9ja+NSZk2pg7uhp7M62A
# W36MEBydUv626GIl3GoPz130/o5Tz9bshVZN7928jaTjkY+yOSxRnOlwaQ3KNi1w
# jjHINSi947SHJMPgyY9+tVSP3PoFVZhtaDuaRr3tpK56KTesy+uDRedGbsoy1cCG
# MFxPLOJiss254o2I5JasAUq7vnGpF1tnYN74kpEeHT39IM9zfUGaRnXNxF803RKJ
# 1v2lIH1+/NmeRd+2ci/bfV+AutuqfjbsNkz2K26oElHovwUDo9Fzpk03dJQcNIIP
# 8BDyt0cY7afomXw/TNuvXsLz1dhzPUNOwTM5TI4CvEJoLhDqhFFG4tG9ahhaYQFz
# ymeiXtcodgLiMxhy16cg8ML6EgrXY28MyTZki1ugpoMhXV8wdJGUlNi5UPkLiWHz
# NgY1GIRH29wb0f2y1BzFa/ZcUlFdEtsluq9QBXpsxREdcu+N+VLEhReTwDwV2xo3
# xwgVGD94q0W29R6HXtqPnhZyacaue7e3PmriLq0CAwEAAaOCAd0wggHZMBIGCSsG
# AQQBgjcVAQQFAgMBAAEwIwYJKwYBBAGCNxUCBBYEFCqnUv5kxJq+gpE8RjUpzxD/
# LwTuMB0GA1UdDgQWBBSfpxVdAF5iXYP05dJlpxtTNRnpcjBcBgNVHSAEVTBTMFEG
# DCsGAQQBgjdMg30BATBBMD8GCCsGAQUFBwIBFjNodHRwOi8vd3d3Lm1pY3Jvc29m
# dC5jb20vcGtpb3BzL0RvY3MvUmVwb3NpdG9yeS5odG0wEwYDVR0lBAwwCgYIKwYB
# BQUHAwgwGQYJKwYBBAGCNxQCBAweCgBTAHUAYgBDAEEwCwYDVR0PBAQDAgGGMA8G
# A1UdEwEB/wQFMAMBAf8wHwYDVR0jBBgwFoAU1fZWy4/oolxiaNE9lJBb186aGMQw
# VgYDVR0fBE8wTTBLoEmgR4ZFaHR0cDovL2NybC5taWNyb3NvZnQuY29tL3BraS9j
# cmwvcHJvZHVjdHMvTWljUm9vQ2VyQXV0XzIwMTAtMDYtMjMuY3JsMFoGCCsGAQUF
# BwEBBE4wTDBKBggrBgEFBQcwAoY+aHR0cDovL3d3dy5taWNyb3NvZnQuY29tL3Br
# aS9jZXJ0cy9NaWNSb29DZXJBdXRfMjAxMC0wNi0yMy5jcnQwDQYJKoZIhvcNAQEL
# BQADggIBAJ1VffwqreEsH2cBMSRb4Z5yS/ypb+pcFLY+TkdkeLEGk5c9MTO1OdfC
# cTY/2mRsfNB1OW27DzHkwo/7bNGhlBgi7ulmZzpTTd2YurYeeNg2LpypglYAA7AF
# vonoaeC6Ce5732pvvinLbtg/SHUB2RjebYIM9W0jVOR4U3UkV7ndn/OOPcbzaN9l
# 9qRWqveVtihVJ9AkvUCgvxm2EhIRXT0n4ECWOKz3+SmJw7wXsFSFQrP8DJ6LGYnn
# 8AtqgcKBGUIZUnWKNsIdw2FzLixre24/LAl4FOmRsqlb30mjdAy87JGA0j3mSj5m
# O0+7hvoyGtmW9I/2kQH2zsZ0/fZMcm8Qq3UwxTSwethQ/gpY3UA8x1RtnWN0SCyx
# TkctwRQEcb9k+SS+c23Kjgm9swFXSVRk2XPXfx5bRAGOWhmRaw2fpCjcZxkoJLo4
# S5pu+yFUa2pFEUep8beuyOiJXk+d0tBMdrVXVAmxaQFEfnyhYWxz/gq77EFmPWn9
# y8FBSX5+k77L+DvktxW/tM4+pTFRhLy/AsGConsXHRWJjXD+57XQKBqJC4822rpM
# +Zv/Cuk0+CQ1ZyvgDbjmjJnW4SLq8CdCPSWU5nR0W2rRnj7tfqAxM328y+l7vzhw
# RNGQ8cirOoo6CGJ/2XBjU02N7oJtpQUQwXEGahC0HVUzWLOhcGbyoYIDWTCCAkEC
# AQEwggEBoYHZpIHWMIHTMQswCQYDVQQGEwJVUzETMBEGA1UECBMKV2FzaGluZ3Rv
# bjEQMA4GA1UEBxMHUmVkbW9uZDEeMBwGA1UEChMVTWljcm9zb2Z0IENvcnBvcmF0
# aW9uMS0wKwYDVQQLEyRNaWNyb3NvZnQgSXJlbGFuZCBPcGVyYXRpb25zIExpbWl0
# ZWQxJzAlBgNVBAsTHm5TaGllbGQgVFNTIEVTTjo2NTFBLTA1RTAtRDk0NzElMCMG
# A1UEAxMcTWljcm9zb2Z0IFRpbWUtU3RhbXAgU2VydmljZaIjCgEBMAcGBSsOAwIa
# AxUAO44GpS2jiIOHc9wHT5UVTk1901CggYMwgYCkfjB8MQswCQYDVQQGEwJVUzET
# MBEGA1UECBMKV2FzaGluZ3RvbjEQMA4GA1UEBxMHUmVkbW9uZDEeMBwGA1UEChMV
# TWljcm9zb2Z0IENvcnBvcmF0aW9uMSYwJAYDVQQDEx1NaWNyb3NvZnQgVGltZS1T
# dGFtcCBQQ0EgMjAxMDANBgkqhkiG9w0BAQsFAAIFAO6jETkwIhgPMjAyNjExMTQx
# NjU2MjVaGA8yMDI2MTExNTE2NTYyNVowdzA9BgorBgEEAYRZCgQBMS8wLTAKAgUA
# 7qMROQIBADAKAgEAAgIg5AIB/zAHAgEAAgIS4zAKAgUA7qRiuQIBADA2BgorBgEE
# AYRZCgQCMSgwJjAMBgorBgEEAYRZCgMCoAowCAIBAAIDB6EgoQowCAIBAAIDAYag
# MA0GCSqGSIb3DQEBCwUAA4IBAQCBf28djekj5uBSZz9Bx65nljP2NUhbPBFY3Qt6
# 6kdaAuusq494M93F7zHZScnVG4+CODY+3N2/VWfXSM9shQYH8TA9Tp/yvHlHy7Jg
# mvep0lPAxbuF/qqFFy2NYnNsoMa865TBEJb9q+hvPzN2aIWeqCsRaTOIHHblCasF
# 4f5PpGaE9UbqDMis5q0gydYPRD1KWXsp0ek9JAIiIUEIcjAR1pSZhcjpKLg6WzQT
# FffPEqnTZXMwATfBe13Dg5FKNYillQpz4SwoDw8/Jjuc5H7fvCIKUNXW5eFwZ/q7
# MyapDYGtW+bEDQPcCNFDPW1LNX1Jvqu/zHq9NR0B0ZuD3QGIMYIEDTCCBAkCAQEw
# gZMwfDELMAkGA1UEBhMCVVMxEzARBgNVBAgTCldhc2hpbmd0b24xEDAOBgNVBAcT
# B1JlZG1vbmQxHjAcBgNVBAoTFU1pY3Jvc29mdCBDb3Jwb3JhdGlvbjEmMCQGA1UE
# AxMdTWljcm9zb2Z0IFRpbWUtU3RhbXAgUENBIDIwMTACEzMAAAIysc76cB+13cEA
# AQAAAjIwDQYJYIZIAWUDBAIBBQCgggFKMBoGCSqGSIb3DQEJAzENBgsqhkiG9w0B
# CRABBDAvBgkqhkiG9w0BCQQxIgQgtYJsSL25fHqXC6mmsK6BER6HWnE2Pb6mio+r
# pMfYlf0wgfoGCyqGSIb3DQEJEAIvMYHqMIHnMIHkMIG9BCBF5zy9kKrZ5pfsI+uP
# 8sTSbHoR5+qNFqg/IJxwNn6uNjCBmDCBgKR+MHwxCzAJBgNVBAYTAlVTMRMwEQYD
# VQQIEwpXYXNoaW5ndG9uMRAwDgYDVQQHEwdSZWRtb25kMR4wHAYDVQQKExVNaWNy
# b3NvZnQgQ29ycG9yYXRpb24xJjAkBgNVBAMTHU1pY3Jvc29mdCBUaW1lLVN0YW1w
# IFBDQSAyMDEwAhMzAAACMrHO+nAftd3BAAEAAAIyMCIEIF+SbJ1Pj2YaUBVUEpvi
# dtOirTDGUPSaaEQwCaJxyF50MA0GCSqGSIb3DQEBCwUABIICAJu2sSBVBhmzAOhs
# Yhf1emp9ZSHfJ+oIt1HJkYR8wOw0letkxwfcVo9iEYFVxj0y77C/+0BQ1QwexFFe
# klPaTelbkSmzr7RdtdiOy1uce4dFe+w5p5URhBbyrpFPjifcrKkXHfxJ6XzzEfAC
# itdHnobrS7ZBfHYLJ13Af13iryF512l+n7dX1+aCApxoA+rLH3oPEGiT8QdKLQ6L
# foJDVZQbSp817Abt2bh+3sV8tKb6VW/ST1O4HvSOIyT91Zqn9YnIekK2QcblBtvd
# eBTdafAM+H6Vyxi0HEYZFHzXnfQI1OgemLRlSs+uOTCfihjKlJLdZFCRhXXwxdHt
# JnPcEfjhZKsgnXPwKzf6iTJ7RCGhISO9C3WJtWmdww/vPVhntiLp/g4LzzbKY2LD
# Cxb37U/19+WtOcbXk8iutEmSyEhlPszPbo4rGULMf0Q8bvHIvb02Mrpoxh1E7c7e
# I2q2xlWDNyZ6agQpNvCqw80AzputRL9ESBdOEGVnHrzP1bNokifYF5IrTP+/VTAI
# kT4tTGGdm8gFJLzu/J4TU0AMXh5T0fYiDvRt5mrjs+wMEgOu7yADfDRvzOvxu/Y4
# BXuqioCpWbf07ZgWXiqoJLcVeCWTuDsVO3lrIsRmvXuEz2GK3+/JTsW1MCGoQFGo
# 8VuqjShAkbLrUuhKqLVJ4U3kl/Nd
# SIG # End signature block
