param([string]$in, [string]$outDocx, [string]$outPdf)
$w = New-Object -ComObject Word.Application
$w.Visible = $false; $w.DisplayAlerts = 0
try {
  $d = $w.Documents.Open($in, $false, $false)
  foreach ($m in $d.OMaths) { $m.BuildUp() }                       # linear text -> real Word equations
  $d.Fields.Update() | Out-Null
  foreach ($t in $d.TablesOfContents) { $t.Update() | Out-Null }
  $d.Repaginate()
  foreach ($t in $d.TablesOfContents) { $t.UpdatePageNumbers() | Out-Null }
  $d.SaveAs2($outDocx, 16)
  $d.ExportAsFixedFormat($outPdf, 17, $false, 0, 0, 1, 1, 0, $true, $true, 1)   # headings become PDF bookmarks
  $d.Close($false)
} finally { $w.Quit() }
