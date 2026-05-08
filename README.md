# Lab 13 — Indexing, Importing and Searching Data in Apache Solr

**Course:** CS-347 Parallel & Distributed Computing  
**Class:** BSCS-13AB  
**Instructor:** Dr. Khurram Shahzad  

---

## Overview

This lab demonstrates full-text search indexing and querying using **Apache Solr 9.10.1**, applied to a 50-book catalog dataset. It also includes a **Flask web application** that integrates with Solr to provide a complete search interface with filtering, faceting, highlighting, autocomplete, and pagination.

---

## Project Structure

```
├── dataset/
│   └── books.csv            # 50-book dataset (CSV)
├── solr-config/
│   ├── schema.xml           # Reference schema definition
│   └── solrconfig.xml       # Reference Solr config
├── web-app/
│   ├── app.py               # Flask application
│   ├── requirements.txt     # Python dependencies
│   ├── templates/
│   │   ├── base.html        # Shared layout + autocomplete
│   │   ├── index.html       # Homepage with genre/language chips
│   │   ├── results.html     # Search results with sidebar filters
│   │   └── book_detail.html # Individual book detail page
│   └── static/css/
│       └── style.css        # Dark theme responsive stylesheet
├── setup_solr.ps1           # Automated Solr setup script
├── sample_queries.ps1       # 15 demonstration queries
├── report.md                # Full lab report
└── STEPS.md                 # Step-by-step execution guide
```

---

## Requirements

- Java JDK 23
- Apache Solr 9.10.1 (setup script handles installation)
- Python 3.x
- Flask (`pip install flask`)

---

## Setup & Run

### 1. Start Solr and index the dataset

```powershell
.\setup_solr.ps1
```

This downloads Solr, starts it on port 8983, creates the `books` core, defines the schema, and indexes all 50 books.

### 2. Run the sample queries

```powershell
.\sample_queries.ps1
```

Runs 15 queries demonstrating keyword search, filters, facets, highlighting, stats, and pagination.

### 3. Start the web app

```powershell
cd web-app
pip install flask
python app.py
```

Open **http://localhost:5000** in your browser.

---

## Features

**Solr (Task 1)**
- Full-text search across title, author, description, genre, publisher
- Filter queries: genre, language, price range, rating, availability
- Faceted search with counts per genre and language
- Search result highlighting
- Sorting by relevance, rating, price, year
- Pagination
- Statistics component (min/max/avg price and rating)

**Flask Web App (Task 2)**
- Search bar with live autocomplete suggestions
- Sidebar filters: genre, language, price range, min rating, sort order
- Book cards with highlighted description snippets
- Individual book detail pages
- Responsive dark-theme UI
