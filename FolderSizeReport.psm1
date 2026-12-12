# FolderSizeReport - see which subfolders eat your disk, right in the console.
# Works on Windows PowerShell 5.1 and PowerShell 7+. No dependencies.

function Format-ByteSize {
    <#
    .SYNOPSIS
        Turns a byte count into a short human-readable string (e.g. 1.5 MB).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, ValueFromPipeline)]
        [long]$Bytes
    )
    process {
        $units = 'B', 'KB', 'MB', 'GB', 'TB', 'PB'
        $value = [double]$Bytes
        $i = 0
        while ([math]::Abs($value) -ge 1024 -and $i -lt $units.Count - 1) {
            $value /= 1024
            $i++
        }
        if ($i -eq 0) { return "$Bytes B" }
        # One decimal place, using invariant culture so output is stable everywhere.
        return ('{0} {1}' -f $value.ToString('0.0', [cultureinfo]::InvariantCulture), $units[$i])
    }
}

function Get-FolderSize {
    <#
    .SYNOPSIS
        Measures every direct child of a folder (subfolders recursively, files as-is).
    .OUTPUTS
        Objects with Name, Type, Bytes, Files and Percent, sorted largest first.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0)]
        [string]$Path = '.',

        # Skip hidden/system items unless asked for.
        [switch]$IncludeHidden
    )

    $root = Get-Item -LiteralPath $Path -ErrorAction Stop
    if (-not $root.PSIsContainer) { throw "Not a folder: $Path" }

    $children = Get-ChildItem -LiteralPath $root.FullName -Force:$IncludeHidden -ErrorAction SilentlyContinue
    $rows = foreach ($child in $children) {
        if ($child.PSIsContainer) {
            # Sum all files below this folder; unreadable folders are skipped quietly.
            $files = @(Get-ChildItem -LiteralPath $child.FullName -Recurse -File -Force:$IncludeHidden -ErrorAction SilentlyContinue)
            $sum = ($files | Measure-Object -Property Length -Sum).Sum
            [pscustomobject]@{
                Name  = $child.Name
                Type  = 'Folder'
                Bytes = [long]$(if ($sum) { $sum } else { 0 })
                Files = $files.Count
            }
        }
        else {
            [pscustomobject]@{
                Name  = $child.Name
                Type  = 'File'
                Bytes = [long]$child.Length
                Files = 1
            }
        }
    }

    $rows = @($rows)
    $total = ($rows | Measure-Object -Property Bytes -Sum).Sum
    foreach ($row in $rows) {
        $pct = if ($total -gt 0) { [math]::Round(100.0 * $row.Bytes / $total, 1) } else { 0 }
        $row | Add-Member -NotePropertyName Percent -NotePropertyValue $pct
    }
    $rows | Sort-Object -Property @{ Expression = 'Bytes'; Descending = $true }, Name
}

function Show-FolderSizeReport {
    <#
    .SYNOPSIS
        Prints a bar-chart report of the largest items in a folder.
    .EXAMPLE
        Show-FolderSizeReport C:\Projects -Top 5
    .EXAMPLE
        Show-FolderSizeReport . -AsJson | Out-File sizes.json
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0)]
        [string]$Path = '.',

        [ValidateRange(1, 1000)]
        [int]$Top = 10,

        [ValidateRange(5, 100)]
        [int]$BarWidth = 30,

        [switch]$IncludeHidden,

        # Emit JSON instead of the text report (handy for scripts).
        [switch]$AsJson
    )

    $all = @(Get-FolderSize -Path $Path -IncludeHidden:$IncludeHidden)
    $shown = @($all | Select-Object -First $Top)
    $total = [long]($all | Measure-Object -Property Bytes -Sum).Sum

    if ($AsJson) {
        return [pscustomobject]@{
            path       = (Resolve-Path -LiteralPath $Path).Path
            totalBytes = $total
            items      = @($shown | ForEach-Object {
                    [pscustomobject]@{ name = $_.Name; type = $_.Type; bytes = $_.Bytes; files = $_.Files; percent = $_.Percent }
                })
        } | ConvertTo-Json -Depth 4
    }

    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add("Folder: $((Resolve-Path -LiteralPath $Path).Path)")
    $lines.Add("Total:  $(Format-ByteSize $total) in $($all.Count) item(s)")
    $lines.Add('')

    if ($shown.Count -eq 0) {
        $lines.Add('(empty)')
        return $lines
    }

    $max = ($shown | Measure-Object -Property Bytes -Maximum).Maximum
    $nameWidth = [math]::Min(30, ($shown | ForEach-Object { $_.Name.Length } | Measure-Object -Maximum).Maximum + 1)

    foreach ($row in $shown) {
        # Bars are scaled to the largest shown item so small differences stay visible.
        $filled = if ($max -gt 0) { [int][math]::Round($BarWidth * $row.Bytes / $max) } else { 0 }
        $bar = ('#' * $filled).PadRight($BarWidth, '.')
        $name = if ($row.Type -eq 'Folder') { "$($row.Name)\" } else { $row.Name }
        if ($name.Length -gt $nameWidth) { $name = $name.Substring(0, $nameWidth - 1) + '~' }
        $size = (Format-ByteSize $row.Bytes).PadLeft(9)
        $pct = ('{0}%' -f $row.Percent.ToString('0.0', [cultureinfo]::InvariantCulture)).PadLeft(6)
        $lines.Add(('{0} {1} {2} {3}' -f $name.PadRight($nameWidth), $size, $pct, $bar))
    }

    if ($all.Count -gt $shown.Count) {
        $lines.Add("... and $($all.Count - $shown.Count) more item(s)")
    }
    return $lines
}

Export-ModuleMember -Function Format-ByteSize, Get-FolderSize, Show-FolderSizeReport
