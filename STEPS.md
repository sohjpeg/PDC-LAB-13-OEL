# Step-by-Step Execution Guide — Lab 13

All commands are run from the `lab13` directory in **PowerShell**.

---

## Prerequisites

- Java 23 is already installed (confirmed)
- Internet connection (to download Solr ~200 MB)

---

## PART 1 — Solr Setup, Indexing, and Queries

### Step 1: Run the setup script

Open PowerShell, navigate to the lab13 folder, and run:

```powershell
cd "c:\Users\sohai\OneDrive - National University of Sciences & Technology\Desktop\nust work\sem6\paralleldistributedcomputing\labs\lab13"
.\setup_solr.ps1
```

This will:
1. Confirm Solr 9.10.1 is already extracted (already done)
2. Copy Solr to `C:\solr-9.10.1` (space-free path) — already done
3. Start Solr on port 8983 using Java 23
4. Create the `books` core
5. Define all schema fields via the Schema API
6. Index `dataset/books.csv` (50 books) via the Update REST API
7. Verify the count

**Expected final output:**
```
[6/6] Total documents indexed: 50
Setup complete!
Solr Admin UI : http://localhost:8983/solr/
Core          : books
```

> **Screenshot to take:** The terminal output showing "Total documents indexed: 50"

---

### Step 2: Open Solr Admin UI

Open your browser and go to: **http://localhost:8983/solr/**

- Click on `books` in the Core Selector dropdown on the left
- Click **Schema** in the left menu → screenshot the fields list
- Click **Query** in the left menu → run `q=*:*` → screenshot the result (numFound: 50)

> **Screenshots to take:**
> - Solr Admin homepage
> - Schema page with all fields
> - Query result showing numFound: 50

---

### Step 3: Run the sample queries script

```powershell
.\sample_queries.ps1
```

This runs 15 queries (keyword search, filters, facets, highlighting, stats, pagination, boolean, ranges).

> **Screenshots to take:** Scroll through the output and take screenshots of each query result section. The terminal labels them Q1 through Q15 clearly.

---

## PART 2 — Flask Web Application

### Step 4: Install Flask

```powershell
cd web-app
pip install flask
```

### Step 5: Start the Flask app

```powershell
python app.py
```

Expected output:
```
 * Running on http://127.0.0.1:5000
 * Debug mode: on
```

> Keep this terminal open.

### Step 6: Open the web app and take screenshots

Open your browser and go to: **http://localhost:5000**

Take screenshots of the following pages/actions:

| # | What to do | URL |
|---|-----------|-----|
| 1 | Homepage | http://localhost:5000 |
| 2 | Click any genre chip (e.g. Fantasy) | auto |
| 3 | Search for `dystopian` | http://localhost:5000/search?q=dystopian |
| 4 | Search for `tolkien` | http://localhost:5000/search?q=tolkien |
| 5 | Type `har` in search bar → see autocomplete dropdown | http://localhost:5000 |
| 6 | Filter by genre "Science Fiction" from sidebar | sidebar dropdown |
| 7 | Sort by "Rating ↓" | sidebar sort |
| 8 | Set price range $10–$20 then click Apply | sidebar |
| 9 | Click any book card to open detail page | any book card |
| 10 | Search for `*:*` to show all books with pagination | http://localhost:5000/search?q=*:* |

---

## PART 3 — After taking all screenshots

### Step 7: Paste screenshots into report.md

Every `[SCREENSHOT: ...]` placeholder in `report.md` corresponds to a screenshot above. Replace each placeholder with the actual image.

### Step 8: Generate PDF via Claude.ai

1. Go to **claude.ai**
2. Upload `report.md` (from the lab13 folder)
3. Tell Claude: *"Please convert this Markdown file into a well-formatted academic report PDF. Follow the formatting instructions at the top of the file."*
4. Download the PDF

### Step 9: Stop Solr (when done)

```powershell
C:\solr-9.10.1\bin\solr.cmd stop -p 8983
```

---

## Troubleshooting

| Problem | Fix |
|---------|-----|
| `setup_solr.ps1` is blocked | Run: `Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass` then retry |
| Solr port 8983 already in use | Run `C:\solr-9.10.1\bin\solr.cmd stop -all` first |
| `sample_queries.ps1` shows connection errors | Make sure Solr is running: open http://localhost:8983/solr/ in browser |
| Flask shows "Connection refused" | Make sure Solr is running before starting Flask |
| `pip` not found | Try `python -m pip install flask` |
| Solr fails to start (Java error) | The script handles this — ensure you run `.\setup_solr.ps1` not `solr.cmd` directly |

---

## File Structure Summary

```
lab13/
├── dataset/
│   └── books.csv            ← 50-book dataset (CSV)
├── solr-config/
│   ├── schema.xml           ← Reference schema
│   └── solrconfig.xml       ← Reference Solr config
├── web-app/
│   ├── app.py               ← Flask app (main file)
│   ├── requirements.txt     ← pip dependencies
│   ├── templates/
│   │   ├── base.html        ← Shared layout + autocomplete JS
│   │   ├── index.html       ← Homepage
│   │   ├── results.html     ← Search results + filters
│   │   └── book_detail.html ← Book detail page
│   └── static/css/
│       └── style.css        ← Dark theme responsive CSS
├── setup_solr.ps1           ← Automated Solr setup (run first)
├── sample_queries.ps1       ← 15 demo queries (run second)
├── report.md                ← Full report (give to Claude.ai for PDF)
└── STEPS.md                 ← This file
```
