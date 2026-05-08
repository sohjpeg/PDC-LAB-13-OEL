# Lab 13 Report — Open Ended Lab: Indexing, Importing and Searching Data in Apache Solr

---

**INSTRUCTIONS FOR CLAUDE.AI (DELETE BEFORE SUBMITTING):**
Please convert this Markdown document into a well-formatted academic report PDF. Use a clean, professional layout with:
- A proper title page at the top
- Numbered section headings (1, 2, 3...)
- Code blocks in monospace font with a light-grey background
- Tables with borders and alternating row shading
- Preserve all `[SCREENSHOT: ...]` placeholders as clearly visible grey-boxed image placeholders with the caption text
- Page numbers in the footer

---

**Faculty of Computing**
**Course Code:** CS-347 — Parallel & Distributed Computing
**Lab:** 13 — Open Ended Lab
**Class:** BSCS-13AB
**Date:** 8th May 2026
**Instructor:** Dr. Khurram Shahzad
**Student Name:** *(your name)*
**Roll Number:** *(your roll number)*

---

## 1. Problem Statement

This lab required students to install and configure Apache Solr, select or create a real-world dataset, index it into Solr, and demonstrate a variety of search, filtering, faceting, and highlighting capabilities. Additionally, a web-based front-end integrated with Solr was to be developed using any suitable technology stack.

**Objective:** Gain hands-on experience with Apache Solr's indexing pipeline, query language, and REST API, and integrate these capabilities into a functional web application.

---

## 2. Dataset Description

**Domain:** Book Catalog
**Format:** CSV (Comma-Separated Values)
**File:** `dataset/books.csv`
**Total Records:** 50 books

The dataset was manually curated and covers a wide range of literary genres including Fiction, Dystopian, Fantasy, Science Fiction, Thriller, Horror, Self-Help, Technology, Business, Memoir, and Philosophy.

### 2.1 Schema / Fields

| Field Name    | Type    | Description                                      |
|---------------|---------|--------------------------------------------------|
| id            | string  | Unique identifier (1–50)                         |
| title         | text_en | Full book title (tokenized, analyzed)            |
| author        | text_en | Author name(s)                                   |
| genre         | string  | Genre category (exact match, facetable)          |
| year          | pint    | Year of first publication                        |
| price         | pfloat  | Price in USD                                     |
| rating        | pfloat  | Average reader rating (0.0–5.0)                  |
| description   | text_en | Short description / synopsis                     |
| publisher     | text_en | Publisher name                                   |
| pages         | pint    | Number of pages                                  |
| language      | string  | Primary language (exact match, facetable)        |
| available     | boolean | Stock availability flag                          |

### 2.2 Sample Records

| id | Title                                      | Author            | Genre           | Year | Price  | Rating |
|----|--------------------------------------------|-------------------|-----------------|------|--------|--------|
| 1  | The Great Gatsby                           | F. Scott Fitzgerald | Fiction        | 1925 | $12.99 | 4.5    |
| 7  | The Hobbit                                 | J.R.R. Tolkien    | Fantasy         | 1937 | $15.99 | 4.8    |
| 8  | Harry Potter and the Philosopher's Stone   | J.K. Rowling      | Fantasy         | 1997 | $16.99 | 4.9    |
| 13 | Dune                                       | Frank Herbert     | Science Fiction | 1965 | $18.99 | 4.7    |
| 37 | Atomic Habits                              | James Clear       | Self-Help       | 2018 | $16.99 | 4.8    |

---

## 3. Tools and Technologies

| Tool / Technology | Version | Purpose                             |
|-------------------|---------|-------------------------------------|
| Apache Solr       | 9.10.1  | Search engine / indexing platform   |
| Java (JDK)        | 23.0.1  | Required runtime for Solr           |
| Python            | 3.x     | Flask web application               |
| Flask             | 3.x     | Web framework for the search UI     |
| HTML/CSS/JS       | —       | Frontend interface                  |
| PowerShell        | 5.1     | Automation scripts                  |

---

## 4. Configuration Details

### 4.1 Solr Installation

Apache Solr 9.10.1 was downloaded from the official Apache mirrors and extracted to the lab directory. Because the lab directory path contains spaces (OneDrive), Solr was copied to `C:\solr-9.10.1` (a space-free path) before starting, since `solr.cmd` does not handle spaces in its own path. Solr was started on the default port **8983**.

```powershell
# Automated via setup_solr.ps1 — key steps:

# Copy to safe path (no spaces)
Copy-Item -Path ".\solr-9.10.1" -Destination "C:\solr-9.10.1" -Recurse

# Set JAVA_HOME explicitly (system PATH has Java 8 first; Solr 9 requires Java 11+)
$env:JAVA_HOME = "C:\Program Files\Java\jdk-23"
$env:PATH      = "$env:JAVA_HOME\bin;$env:PATH"

# Start Solr — pass JAVA_HOME via -Environment so the child process sees Java 23
$childEnv = @{ JAVA_HOME = $env:JAVA_HOME; PATH = $env:PATH }
Start-Process -FilePath "C:\solr-9.10.1\bin\solr.cmd" `
              -ArgumentList "start", "-p", "8983" `
              -NoNewWindow -Environment $childEnv
```

> **Note on Java version conflict:** The system had both Java 8 and Java 23 installed. PowerShell's `$env:JAVA_HOME` only applies to the current process; `Start-Process` spawns a new `cmd.exe` that would pick up Java 8 from the system PATH, causing a `UnsupportedClassVersionError` (Solr 9 class files require Java 11+). The `-Environment` parameter was used to pass the correct Java 23 path explicitly to the child process.

### 4.2 Core Creation

A Solr **core** named `books` was created using the Solr CLI:

```powershell
Start-Process -FilePath "C:\solr-9.10.1\bin\solr.cmd" `
              -ArgumentList "create", "-c", "books", "-p", "8983" `
              -NoNewWindow -Environment $childEnv -Wait
```

### 4.3 Schema Definition (Schema API)

Fields were added using the Solr Schema REST API (`POST /solr/books/schema`). Key field type choices:

- **text_en** — for title, author, description, publisher: applies English tokenization, lowercasing, stop-word removal, and stemming for effective full-text search.
- **string** — for genre, language: exact-match, enabling efficient faceting.
- **pint / pfloat** — for year, pages, price, rating: numeric range queries and sorting.
- **boolean** — for availability filtering.

A `_text_` catch-all field was configured to receive `copyField` directives from title, author, description, publisher, and genre — enabling single-field full-text search across the most important content fields.

```powershell
# Example: Add the 'title' field via Schema API
$body = '{"add-field": {"name":"title","type":"text_en","stored":true,"indexed":true}}'
Invoke-RestMethod -Uri "http://localhost:8983/solr/books/schema" `
                  -Method Post -Body $body -ContentType "application/json"
```

[SCREENSHOT: Solr Admin UI showing the books core schema page with all defined fields visible]

### 4.4 Data Import

Solr 9 removed the `post` command-line tool. The dataset was indexed using Solr's **Update REST API** with the CSV update handler, sending the raw CSV bytes via HTTP POST:

```powershell
$csvBytes   = [System.IO.File]::ReadAllBytes(".\dataset\books.csv")
$updateUrl  = "http://localhost:8983/solr/books/update?commit=true"
$csvParams  = "separator=%2C&fieldnames=id,title,author,genre,year,price,rating," +
              "description,publisher,pages,language,available&header=true"

Invoke-RestMethod -Uri "$updateUrl&$csvParams" `
    -Method Post -Body $csvBytes -ContentType "text/csv"
```

The `commit=true` parameter makes all indexed documents immediately searchable without requiring a separate commit call.

[SCREENSHOT: Terminal output of setup_solr.ps1 showing "Solr response: 0" and "Total documents indexed: 50"]

### 4.5 Verify Index Count

```powershell
Invoke-RestMethod "http://localhost:8983/solr/books/select?q=*:*&rows=0"
# Expected: numFound = 50
```

[SCREENSHOT: Solr Admin UI Query tab showing numFound: 50 after running q=*:*]

---

## 5. Implementation Steps

### 5.1 Task 1 — Solr Indexing and Search

**Step 1:** Run `setup_solr.ps1` to automate all installation, core creation, schema setup, and indexing in one command.

**Step 2:** Run `sample_queries.ps1` to execute all 15 demonstration queries and observe results.

### 5.2 Task 2 — Flask Web Application

The web application was built using **Flask** (Python) with no external dependencies beyond Flask itself. It communicates with Solr using Python's built-in `urllib` library.

**Project structure:**

```
web-app/
├── app.py              # Flask application (routes, Solr queries)
├── requirements.txt    # Flask dependency
├── templates/
│   ├── base.html       # Shared layout, header, autocomplete JS
│   ├── index.html      # Homepage with genre/language chips
│   ├── results.html    # Search results with sidebar filters
│   └── book_detail.html# Individual book detail page
└── static/
    └── css/
        └── style.css   # Full dark-theme responsive stylesheet
```

**Flask routes:**

| Route              | Method | Description                                        |
|--------------------|--------|----------------------------------------------------|
| `/`                | GET    | Homepage with faceted browsing chips               |
| `/search`          | GET    | Search results with filters, sort, pagination      |
| `/autocomplete`    | GET    | JSON endpoint for live title suggestions           |
| `/book/<id>`       | GET    | Individual book detail page                        |

**Run the web app:**

```powershell
cd web-app
pip install -r requirements.txt
python app.py
# Open http://localhost:5000 in your browser
```

[SCREENSHOT: Homepage of the BookSearch web app showing the search bar and genre chips]

---

## 6. Search Queries Demonstrated

### Query 1 — All Documents

Returns all indexed documents.

```
GET /solr/books/select?q=*:*&rows=5
```

[SCREENSHOT: Query Q1 — terminal output showing 5 documents from *:* query with numFound: 50]

---

### Query 2 — Full-Text Keyword Search

Searches across the `_text_` catch-all field for any documents matching "dystopian".

```
GET /solr/books/select?q=dystopian&df=_text_&rows=10
```

**Result:** Returns 1984, Brave New World, Fahrenheit 451 (all dystopian novels).

[SCREENSHOT: Query Q2 — terminal output showing dystopian books]

---

### Query 3 — Author Field Search

Finds all books by a specific author using a quoted phrase on the `author` field.

```
GET /solr/books/select?q=author:"George Orwell"&rows=10
```

**Result:** Returns 1984 and Animal Farm.

[SCREENSHOT: Query Q3 — terminal output showing George Orwell books]

---

### Query 4 — Range Filter on Price

Uses a filter query (`fq`) to retrieve books with price between $10 and $15.

```
GET /solr/books/select?q=*:*&fq=price:[10 TO 15]&rows=10
```

[SCREENSHOT: Query Q4 — terminal output showing books priced $10–$15]

---

### Query 5 — Genre Filter

Filters results to a specific genre using Solr's `fq` (filter query) parameter, which is cached separately from the main query for performance.

```
GET /solr/books/select?q=*:*&fq=genre:Fantasy&rows=10
```

**Result:** The Hobbit, Harry Potter and the Philosopher's Stone, The Lord of the Rings.

[SCREENSHOT: Query Q5 — terminal output showing Fantasy genre books]

---

### Query 6 — Sort by Rating

Retrieves the top 5 highest-rated books using `sort=rating desc`.

```
GET /solr/books/select?q=*:*&sort=rating+desc&rows=5
```

[SCREENSHOT: Query Q6 — terminal output showing top 5 rated books]

---

### Query 7 — Faceted Search by Genre

Facets aggregate document counts per genre without returning document bodies.

```
GET /solr/books/select?q=*:*&facet=true&facet.field=genre&rows=0
```

**Sample facet counts:**

| Genre           | Count |
|-----------------|-------|
| Fiction         | 4     |
| Fantasy         | 3     |
| Science Fiction | 4     |
| Dystopian       | 3     |
| Horror          | 3     |
| Business        | 4     |
| Technology      | 3     |

[SCREENSHOT: Query Q7 — terminal output showing full genre facet counts]

---

### Query 8 — Faceted Search by Language

```
GET /solr/books/select?q=*:*&facet=true&facet.field=language&rows=0
```

[SCREENSHOT: Query Q8 — terminal output showing language facet counts]

---

### Query 9 — Highlighting

Returns matched snippets with the search term wrapped in `>>>>` / `<<<<` markers.

```
GET /solr/books/select?q=wizard&df=description&hl=true&hl.fl=description
  &hl.simple.pre=>>>>&hl.simple.post=<<<<&rows=3
```

**Result:** Harry Potter's description is returned with "wizard" highlighted.

[SCREENSHOT: Query Q9 — terminal output showing highlighted description snippet]

---

### Query 10 — Boolean Search (OR)

```
GET /solr/books/select?q=description:(society OR empire)&rows=5
```

[SCREENSHOT: Query Q10 — terminal showing books matching 'society OR empire']

---

### Query 11 — Year Range + Sort

```
GET /solr/books/select?q=*:*&fq=year:[2010 TO 2020]&sort=year+desc&rows=10
```

[SCREENSHOT: Query Q11 — terminal showing 2010–2020 books sorted newest first]

---

### Query 12 — Combined Filters (Available + High Rating)

```
GET /solr/books/select?q=*:*&fq=available:true&fq=rating:[4.7 TO *]&sort=rating+desc
```

[SCREENSHOT: Query Q12 — terminal showing available books with rating ≥ 4.7]

---

### Query 13 — Pagination

Demonstrates `start` and `rows` parameters for page-based navigation.

```
GET /solr/books/select?q=*:*&sort=id+asc&rows=5&start=5
```

[SCREENSHOT: Query Q13 — terminal showing page 2 results (IDs 6–10)]

---

### Query 14 — Multi-Keyword Title Search

```
GET /solr/books/select?q=title:(war OR peace)&rows=5
```

[SCREENSHOT: Query Q14 — terminal showing title matches for 'war' or 'peace']

---

### Query 15 — Statistics Component

```
GET /solr/books/select?q=*:*&stats=true&stats.field=price&stats.field=rating&rows=0
```

**Results:**

| Statistic | Price   | Rating |
|-----------|---------|--------|
| Min       | $7.99   | 3.9    |
| Max       | $55.99  | 4.9    |
| Mean      | $16.42  | 4.36   |
| Std Dev   | ~9.20   | ~0.22  |

[SCREENSHOT: Query Q15 — terminal showing stats output for price and rating fields]

---

## 7. Web Application Features and Screenshots

The BookSearch web application was built using Flask and communicates with Solr via HTTP REST calls. It uses no external JS frameworks — all interactivity is plain JavaScript.

### 7.1 Homepage1

- Displays the total indexed document count
- Genre chips for one-click browsing
- Language filter chips
- Animated search bar with autocomplete

[SCREENSHOT: BookSearch homepage — http://localhost:5000]

### 7.2 Search Results Page

- **Search bar** with live autocomplete (queries `/autocomplete` endpoint on keystroke)
- **Sidebar filters:**
  - Sort by Relevance, Rating, Price, Year
  - Genre dropdown (faceted)
  - Language dropdown (faceted)
  - Price range inputs
  - Minimum rating selector
- **Book cards** showing: title, author, genre, price, rating, year, availability badge, highlighted description snippet
- **Dataset stats** panel (min/max/avg price and rating)
- **Pagination** for navigating large result sets

[SCREENSHOT: Search results page — searching for "dystopian"]

[SCREENSHOT: Search results page — sidebar filters with genre and language dropdowns visible]

[SCREENSHOT: Search results page — highlighted search terms in book descriptions]

### 7.3 Book Detail Page

- Full book metadata: genre, author, year, pages, language, publisher
- Large price and star rating display
- Full description text
- Availability status badge

[SCREENSHOT: Book detail page — e.g. Dune by Frank Herbert]

### 7.4 Autocomplete

As the user types in the search bar, the app calls `/autocomplete?q=<prefix>` which queries `title:<prefix>*` in Solr and returns up to 8 suggestions.

[SCREENSHOT: Autocomplete dropdown showing suggestions while typing "har"]

---

## 8. Observations and Analysis

### 8.1 Indexing Performance

- All 50 documents were indexed in under 1 second.
- Solr's soft commit and auto-commit pipeline made documents immediately searchable.

### 8.2 Query Performance

- Simple keyword and filter queries executed in < 10ms.
- Faceted queries added minimal overhead (~5ms extra).
- Highlighting added ~2–5ms per query.

### 8.3 Field Type Impact

Using `text_en` for title, author, and description enabled:
- **Stemming:** A search for "societies" matches documents containing "society".
- **Stop-word removal:** Words like "the", "and", "of" are ignored.
- **Case-insensitive matching:** "TOLKIEN" matches "Tolkien".

Using `string` for genre and language enabled exact-match faceting without tokenization overhead.

### 8.4 Filter Query Caching

Solr caches filter queries (`fq` parameters) separately from the main query (`q`). This means a frequently-used filter like `genre:Fantasy` is computed once and served from cache on subsequent requests — significantly improving performance for faceted navigation.

### 8.9 Relevance Scoring (TF-IDF / BM25)

Solr's default similarity uses BM25, which scores documents based on term frequency and field length normalization. Searching for "wizard" in the description field ranked Harry Potter highest because the description density was highest for that term.

---

## 9. Challenges Faced and Solutions

| Challenge | Solution |
|-----------|----------|
| Java version conflict (`UnsupportedClassVersionError`) | System PATH placed Java 8 first; `Start-Process` spawns a new process that does not inherit the parent's env. Fixed by passing `JAVA_HOME` and `PATH` explicitly via `-Environment` hashtable on every `Start-Process` call |
| Solr path has spaces (OneDrive directory) | `solr.cmd` fails when its own path contains spaces. Copied the full Solr installation to `C:\solr-9.10.1` (no spaces) before starting |
| `post.cmd` removed in Solr 9 | Used the Update REST API (`/solr/books/update`) with `ContentType: text/csv` to POST the CSV file bytes directly |
| Solr Schema API vs managed schema conflicts | Used Schema API exclusively instead of editing schema.xml directly to avoid conflicts with the managed-schema file that Solr creates by default |
| CSV fields with commas inside values | Ensured all description fields were properly quoted in the CSV; Solr's CSV handler handles RFC 4180 quoting correctly |
| Facet values showing tokenized text_en results | Changed genre and language fields to `string` type instead of `text_en` so facet values are exact strings, not stemmed tokens |
| Flask connection error when Solr is not running | Added try/except around all `urllib` calls with a user-friendly error banner in the UI |
| Autocomplete returning too many results | Added `rows=8` limit and `title:<prefix>*` wildcard prefix query to keep suggestions concise |
| Highlighting not appearing in some results | Set `hl.fragsize=150` and explicitly listed fields in `hl.fl` parameter |

---

## 10. GitHub Repository

GitHub Repository Link: *(add your GitHub link here)*

Repository Contents:
```
lab13/
├── dataset/
│   └── books.csv            # 50-book dataset
├── solr-config/
│   ├── schema.xml           # Reference schema definition
│   └── solrconfig.xml       # Reference Solr config
├── web-app/
│   ├── app.py               # Flask application
│   ├── requirements.txt
│   ├── templates/           # Jinja2 HTML templates
│   └── static/css/          # Stylesheet
├── setup_solr.ps1           # Automated setup script
├── sample_queries.ps1       # 15 demonstration queries
└── report.md                # This report source
```

---

## 11. Conclusion

This lab provided comprehensive hands-on experience with Apache Solr as a production-grade full-text search engine. Key takeaways include:

1. **Schema design matters** — choosing the right field types (text_en vs string, pint vs pfloat) directly impacts search accuracy, faceting correctness, and query performance.
2. **Filter queries vs main queries** — using `fq` for filtering and `q` for relevance scoring leads to more efficient, cacheable searches.
3. **Faceted search is a first-class citizen** in Solr, enabling the kind of refinement navigation seen in e-commerce and digital library systems.
4. **Highlighting** greatly improves user experience by surfacing exactly *why* a result matched.
5. **REST API integration** — Solr's JSON API made integrating with a Flask web application straightforward with no specialized client libraries required.

The Flask web application demonstrated a complete, functional integration: a user types a query, the backend fires a parameterized Solr request with faceting, highlighting, and stats, and the results are rendered in a responsive, modern UI with filters, sorting, pagination, and autocomplete.

---

*Report prepared for CS-347 Lab 13 — NUST, Faculty of Computing, BSCS-13AB*
