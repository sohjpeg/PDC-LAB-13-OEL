# =============================================================================
# Lab 13 - Apache Solr Sample Queries
# Run AFTER setup_solr.ps1 has completed
# =============================================================================

$BASE = "http://localhost:8983/solr/books/select"

function Invoke-SolrQuery {
    param([string]$Description, [string]$Url)
    Write-Host "`n─────────────────────────────────────────" -ForegroundColor DarkCyan
    Write-Host "  $Description" -ForegroundColor Cyan
    Write-Host "  URL: $Url" -ForegroundColor DarkGray
    Write-Host "─────────────────────────────────────────" -ForegroundColor DarkCyan
    $r = Invoke-RestMethod $Url
    Write-Host "  Found: $($r.response.numFound) document(s)" -ForegroundColor Green
    foreach ($doc in $r.response.docs) {
        $avail = if ($doc.available) { "Yes" } else { "No" }
        Write-Host ("  [{0}] {1} by {2} | {3} | ${4} | Rating: {5} | Available: {6}" -f `
            $doc.id, $doc.title, $doc.author, $doc.genre, $doc.price, $doc.rating, $avail) -ForegroundColor White
    }
}

Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "  Lab 13 - Apache Solr Query Demos" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan

# Q1 - Match all documents
Invoke-SolrQuery "Q1: All documents (first 5)" `
    "$BASE`?q=*:*&rows=5&wt=json"

# Q2 - Full-text keyword search
Invoke-SolrQuery "Q2: Full-text search for 'dystopian'" `
    "$BASE`?q=dystopian&df=_text_&rows=10&wt=json"

# Q3 - Search by specific field (author)
Invoke-SolrQuery "Q3: Books by George Orwell" `
    "$BASE`?q=author:%22George+Orwell%22&rows=10&wt=json"

# Q4 - Range filter on price
Invoke-SolrQuery "Q4: Books with price between 10 and 15" `
    "$BASE`?q=*:*&fq=price:[10+TO+15]&rows=10&wt=json"

# Q5 - Filter by genre
Invoke-SolrQuery "Q5: Fantasy genre books" `
    "$BASE`?q=*:*&fq=genre:Fantasy&rows=10&wt=json"

# Q6 - Sort by rating descending
Invoke-SolrQuery "Q6: Top 5 highest-rated books" `
    "$BASE`?q=*:*&sort=rating+desc&rows=5&wt=json"

# Q7 - Faceted search on genre
Write-Host "`n─────────────────────────────────────────" -ForegroundColor DarkCyan
Write-Host "  Q7: Faceted search - count by genre" -ForegroundColor Cyan
Write-Host "─────────────────────────────────────────" -ForegroundColor DarkCyan
$r = Invoke-RestMethod "$BASE`?q=*:*&facet=true&facet.field=genre&rows=0&wt=json"
Write-Host "  Genre facet counts:" -ForegroundColor Green
$counts = $r.facet_counts.facet_fields.genre
for ($i = 0; $i -lt $counts.Count; $i += 2) {
    Write-Host ("    {0,-30} : {1}" -f $counts[$i], $counts[$i+1]) -ForegroundColor White
}

# Q8 - Faceted search on language
Write-Host "`n─────────────────────────────────────────" -ForegroundColor DarkCyan
Write-Host "  Q8: Faceted search - count by language" -ForegroundColor Cyan
Write-Host "─────────────────────────────────────────" -ForegroundColor DarkCyan
$r = Invoke-RestMethod "$BASE`?q=*:*&facet=true&facet.field=language&rows=0&wt=json"
$counts = $r.facet_counts.facet_fields.language
for ($i = 0; $i -lt $counts.Count; $i += 2) {
    Write-Host ("    {0,-20} : {1}" -f $counts[$i], $counts[$i+1]) -ForegroundColor White
}

# Q9 - Highlighting
Write-Host "`n─────────────────────────────────────────" -ForegroundColor DarkCyan
Write-Host "  Q9: Search 'wizard' with highlighting in description" -ForegroundColor Cyan
Write-Host "─────────────────────────────────────────" -ForegroundColor DarkCyan
$url = "$BASE`?q=wizard&df=description&hl=true&hl.fl=description&hl.simple.pre=>>>>&hl.simple.post=<<<<&rows=3&wt=json"
$r   = Invoke-RestMethod $url
Write-Host "  Found: $($r.response.numFound) document(s)" -ForegroundColor Green
foreach ($doc in $r.response.docs) {
    Write-Host "  - $($doc.title)" -ForegroundColor White
    $hl = $r.highlighting.($doc.id).description
    if ($hl) { Write-Host "    Snippet: $($hl[0])" -ForegroundColor DarkYellow }
}

# Q10 - Boolean search
Invoke-SolrQuery "Q10: Books with 'society' OR 'empire' in description" `
    "$BASE`?q=description:(society+OR+empire)&rows=5&wt=json"

# Q11 - Range filter on year + sort
Invoke-SolrQuery "Q11: Books published 2010-2020, sorted newest first" `
    "$BASE`?q=*:*&fq=year:[2010+TO+2020]&sort=year+desc&rows=10&wt=json"

# Q12 - Available books only, high rating
Invoke-SolrQuery "Q12: Available books with rating >= 4.7" `
    "$BASE`?q=*:*&fq=available:true&fq=rating:[4.7+TO+*]&sort=rating+desc&rows=10&wt=json"

# Q13 - Pagination demo (page 2, 5 per page)
Invoke-SolrQuery "Q13: Pagination - page 2 (rows=5, start=5)" `
    "$BASE`?q=*:*&sort=id+asc&rows=5&start=5&wt=json"

# Q14 - Field-specific multi-keyword
Invoke-SolrQuery "Q14: Title contains 'war' or 'peace'" `
    "$BASE`?q=title:(war+OR+peace)&rows=5&wt=json"

# Q15 - Stats component
Write-Host "`n─────────────────────────────────────────" -ForegroundColor DarkCyan
Write-Host "  Q15: Stats - price and rating statistics" -ForegroundColor Cyan
Write-Host "─────────────────────────────────────────" -ForegroundColor DarkCyan
$r = Invoke-RestMethod "$BASE`?q=*:*&stats=true&stats.field=price&stats.field=rating&rows=0&wt=json"
$ps = $r.stats.stats_fields.price
$rs = $r.stats.stats_fields.rating
Write-Host "  Price  - min: $($ps.min)  max: $($ps.max)  mean: $([math]::Round($ps.mean,2))  stddev: $([math]::Round($ps.stddev,2))" -ForegroundColor White
Write-Host "  Rating - min: $($rs.min)  max: $($rs.max)  mean: $([math]::Round($rs.mean,2))  stddev: $([math]::Round($rs.stddev,2))" -ForegroundColor White

Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "  All queries complete!" -ForegroundColor Green
Write-Host "========================================`n" -ForegroundColor Cyan
