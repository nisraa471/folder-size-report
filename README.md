# folder-size-report

A small PowerShell module that shows which subfolders and files take up the most space in a folder. It prints a bar chart in the console or JSON for scripts.

- Works on Windows PowerShell 5.1 and PowerShell 7+
- No dependencies, one `.psm1` file
- Folder sizes are recursive, and items it can't read are skipped quietly

## Install / run

```powershell
git clone https://github.com/nisraa471/folder-size-report.git
cd folder-size-report
Import-Module .\FolderSizeReport.psm1
```

To load it automatically, copy the folder into a path listed in `$env:PSModulePath` as `FolderSizeReport\FolderSizeReport.psm1`.

## Usage

```powershell
Show-FolderSizeReport C:\Projects -Top 5
```

```
Folder: C:\Projects
Total:  53.1 KB in 6 item(s)

maze-solver-lab\      15.6 KB  29.4% ##############################
readability-meter\    14.3 KB  26.9% ###########################...
cron-explainer\       13.5 KB  25.4% ##########################....
folder-size-report\    8.6 KB  16.2% ################..............
LOG.md                  639 B   1.2% #.............................
... and 1 more item(s)
```

Bars are scaled to the largest item shown. Percentages are of the folder total.

| Parameter | Default | Meaning |
|---|---|---|
| `-Path` | `.` | Folder to measure |
| `-Top` | `10` | How many items to show |
| `-BarWidth` | `30` | Bar length in characters |
| `-IncludeHidden` | off | Also count hidden and system items |
| `-AsJson` | off | Output JSON instead of text |

Other exported functions:

```powershell
Get-FolderSize . | Format-Table        # raw objects: Name, Type, Bytes, Files, Percent
Format-ByteSize 1572864                # -> 1.5 MB
Show-FolderSizeReport . -AsJson | Out-File sizes.json
```

## Tests

```powershell
powershell -NoProfile -File tests\run-tests.ps1
```

The runner needs no test framework. It builds a temporary folder tree, checks the results and exits with code 1 if any test fails.

## License

MIT, see [LICENSE](LICENSE).
