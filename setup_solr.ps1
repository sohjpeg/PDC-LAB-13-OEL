# =============================================================================
# Lab 13 - Apache Solr Setup Script
# CS-347 Parallel & Distributed Computing
# Run this from the lab13 directory
# =============================================================================

$ErrorActionPreference = "Stop"
$LAB_DIR   = $PSScriptRoot
$SOLR_VER  = "9.10.1"
$SOLR_TGZ  = "solr-$SOLR_VER.tgz"
$SOLR_URL  = "https://downloads.apache.org/solr/solr/$SOLR_VER/$SOLR_TGZ"
$SOLR_DIR  = "$LAB_DIR\solr-$SOLR_VER"
# Solr cannot run from a path with spaces — copy to C:\solr
$SOLR_SAFE = "C:\solr-$SOLR_VER"
$SOLR_BIN  = "$SOLR_SAFE\bin\solr.cmd"
$CORE_NAME = "books"

Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "  Lab 13 - Apache Solr Setup" -ForegroundColor Cyan
Write-Host "========================================`n" -ForegroundColor Cyan

# ── 1. Download / Extract / Copy to safe path ────────────────────────────────
if (-not (Test-Path $SOLR_DIR)) {
    Write-Host "[1/6] Downloading Solr $SOLR_VER (~371 MB, please wait)..." -ForegroundColor Yellow
    if (-not (Test-Path "$LAB_DIR\$SOLR_TGZ")) {
        Invoke-WebRequest -Uri $SOLR_URL -OutFile "$LAB_DIR\$SOLR_TGZ" -UseBasicParsing
    }
    Write-Host "[1/6] Extracting Solr (using tar)..." -ForegroundColor Yellow
    & tar -xzf "$LAB_DIR\$SOLR_TGZ" -C "$LAB_DIR"
    Write-Host "[1/6] Solr extracted." -ForegroundColor Green
} else {
    Write-Host "[1/6] Solr already extracted at $SOLR_DIR" -ForegroundColor Green
}

# Copy to C:\solr-9.10.1 (no spaces) so solr.cmd works
if (-not (Test-Path $SOLR_SAFE)) {
    Write-Host "[1/6] Copying Solr to $SOLR_SAFE (no spaces in path)..." -ForegroundColor Yellow
    Copy-Item -Path $SOLR_DIR -Destination $SOLR_SAFE -Recurse -Force
    Write-Host "[1/6] Copy done." -ForegroundColor Green
} else {
    Write-Host "[1/6] Safe path already exists: $SOLR_SAFE" -ForegroundColor Green
}

# ── 2. Start Solr (skip if already running) ───────────────────────────────────
# Must set JAVA_HOME before spawning solr.cmd; Start-Process does NOT inherit
# the parent's env unless we pass it explicitly via -Environment.
$env:JAVA_HOME = "C:\Program Files\Java\jdk-23"
$env:PATH      = "$env:JAVA_HOME\bin;$env:PATH"
# Explicit env dict passed to every Start-Process call so Java 23 wins over Java 8 on PATH
$childEnv = @{ JAVA_HOME = $env:JAVA_HOME; PATH = $env:PATH }

$solrRunning = $false
try { Invoke-RestMethod "http://localhost:8983/solr/admin/cores?action=STATUS" | Out-Null; $solrRunning = $true } catch {}

if ($solrRunning) {
    Write-Host "[2/6] Solr is already running on port 8983." -ForegroundColor Green
} else {
    Write-Host "[2/6] Starting Solr on port 8983 (using Java 23)..." -ForegroundColor Yellow
    Start-Process -FilePath $SOLR_BIN -ArgumentList "start", "-p", "8983" -NoNewWindow -Environment $childEnv
    # Poll up to 90 s (Solr JVM startup can be slow on first run)
    $deadline = (Get-Date).AddSeconds(90)
    $started  = $false
    while ((Get-Date) -lt $deadline) {
        Start-Sleep -Seconds 5
        try {
            Invoke-RestMethod "http://localhost:8983/solr/admin/cores?action=STATUS" | Out-Null
            $started = $true; break
        } catch {}
    }
    if ($started) {
        Write-Host "[2/6] Solr is running." -ForegroundColor Green
    } else {
        Write-Host "[2/6] ERROR: Solr did not start after 90 s. Check C:\solr-9.10.1\server\logs\solr.log" -ForegroundColor Red; exit 1
    }
}

# ── 3. Create core (skip if already exists) ───────────────────────────────────
$coreStatus = Invoke-RestMethod "http://localhost:8983/solr/admin/cores?action=STATUS&core=$CORE_NAME"
if ($coreStatus.status.$CORE_NAME.instanceDir) {
    Write-Host "[3/6] Core '$CORE_NAME' already exists." -ForegroundColor Green
} else {
    Write-Host "[3/6] Creating core '$CORE_NAME'..." -ForegroundColor Yellow
    Start-Process -FilePath $SOLR_BIN -ArgumentList "create", "-c", $CORE_NAME, "-p", "8983" -NoNewWindow -Environment $childEnv -Wait
    Write-Host "[3/6] Core created." -ForegroundColor Green
}

# ── 4. Apply schema via Solr Schema API ───────────────────────────────────────
Write-Host "[4/6] Defining schema fields..." -ForegroundColor Yellow
$SCHEMA_API = "http://localhost:8983/solr/$CORE_NAME/schema"
$fields = @(
    @{ name="title";       type="text_en"; stored=$true; indexed=$true },
    @{ name="author";      type="text_en"; stored=$true; indexed=$true },
    @{ name="genre";       type="string";  stored=$true; indexed=$true },
    @{ name="year";        type="pint";    stored=$true; indexed=$true },
    @{ name="price";       type="pfloat";  stored=$true; indexed=$true },
    @{ name="rating";      type="pfloat";  stored=$true; indexed=$true },
    @{ name="description"; type="text_en"; stored=$true; indexed=$true },
    @{ name="publisher";   type="text_en"; stored=$true; indexed=$true },
    @{ name="pages";       type="pint";    stored=$true; indexed=$true },
    @{ name="language";    type="string";  stored=$true; indexed=$true },
    @{ name="available";   type="boolean"; stored=$true; indexed=$true }
)
foreach ($f in $fields) {
    $body = @{ "add-field" = $f } | ConvertTo-Json -Depth 5
    try {
        Invoke-RestMethod -Uri $SCHEMA_API -Method Post -Body $body -ContentType "application/json" | Out-Null
        Write-Host "  + field '$($f.name)' added" -ForegroundColor DarkGreen
    } catch {
        Write-Host "  ! field '$($f.name)' may already exist, skipping" -ForegroundColor DarkYellow
    }
}
Write-Host "[4/6] Schema defined." -ForegroundColor Green

# ── 5. Index dataset via Update REST API ──────────────────────────────────────
# Solr 9 removed post.cmd — index directly via the CSV update handler
Write-Host "[5/6] Indexing books.csv via REST API..." -ForegroundColor Yellow
$CSV_PATH  = "$LAB_DIR\dataset\books.csv"
$UPDATE_URL = "http://localhost:8983/solr/$CORE_NAME/update?commit=true"

# Read CSV as raw bytes and POST to Solr
$csvBytes = [System.IO.File]::ReadAllBytes($CSV_PATH)
$response = Invoke-RestMethod -Uri "$UPDATE_URL&separator=%2C&fieldnames=id,title,author,genre,year,price,rating,description,publisher,pages,language,available&header=true&f.available.map=true:true&f.available.map=false:false" `
    -Method Post `
    -Body $csvBytes `
    -ContentType "text/csv"
Write-Host "  Solr response: $($response.responseHeader.status)" -ForegroundColor DarkGreen
Write-Host "[5/6] Dataset indexed." -ForegroundColor Green

# ── 6. Verify ─────────────────────────────────────────────────────────────────
Write-Host "[6/6] Verifying index..." -ForegroundColor Yellow
$result = Invoke-RestMethod "http://localhost:8983/solr/$CORE_NAME/select?q=*:*&rows=0"
Write-Host "[6/6] Total documents indexed: $($result.response.numFound)" -ForegroundColor Green

Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "  Setup complete!" -ForegroundColor Green
Write-Host "  Solr Admin UI : http://localhost:8983/solr/" -ForegroundColor Cyan
Write-Host "  Core          : $CORE_NAME" -ForegroundColor Cyan
Write-Host "========================================`n" -ForegroundColor Cyan
