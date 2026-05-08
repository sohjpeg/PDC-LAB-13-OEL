from flask import Flask, render_template, request, jsonify
import urllib.request
import urllib.parse
import json

app = Flask(__name__)
SOLR_URL = "http://localhost:8983/solr/books"


def solr_query(params: dict) -> dict:
    query_string = urllib.parse.urlencode(params, doseq=True)
    url = f"{SOLR_URL}/select?{query_string}&wt=json"
    with urllib.request.urlopen(url, timeout=5) as response:
        return json.loads(response.read().decode())


@app.route("/")
def index():
    # Load genre/language facets for sidebar on homepage
    try:
        facet_data = solr_query({
            "q": "*:*", "rows": 0,
            "facet": "true",
            "facet.field": ["genre", "language"],
            "facet.mincount": 1,
        })
        genres    = _parse_facet(facet_data, "genre")
        languages = _parse_facet(facet_data, "language")
        total     = facet_data["response"]["numFound"]
    except Exception:
        genres, languages, total = [], [], 0

    return render_template("index.html", genres=genres, languages=languages, total=total)


@app.route("/search")
def search():
    query     = request.args.get("q", "*:*").strip() or "*:*"
    genre     = request.args.get("genre", "")
    language  = request.args.get("language", "")
    min_price = request.args.get("min_price", "")
    max_price = request.args.get("max_price", "")
    min_rating= request.args.get("min_rating", "")
    sort      = request.args.get("sort", "score desc")
    page      = int(request.args.get("page", 1))
    rows      = 9
    start     = (page - 1) * rows

    fq = []
    if genre:
        fq.append(f"genre:{urllib.parse.quote(genre)}")
    if language:
        fq.append(f"language:{urllib.parse.quote(language)}")
    price_lo = min_price if min_price else "*"
    price_hi = max_price if max_price else "*"
    if min_price or max_price:
        fq.append(f"price:[{price_lo} TO {price_hi}]")
    if min_rating:
        fq.append(f"rating:[{min_rating} TO *]")

    params = {
        "q": query,
        "defType": "edismax",
        "qf": "title^3 author^2 description genre publisher",
        "rows": rows,
        "start": start,
        "sort": sort,
        "hl": "true",
        "hl.fl": "description,title",
        "hl.simple.pre": "<mark>",
        "hl.simple.post": "</mark>",
        "hl.fragsize": 150,
        "facet": "true",
        "facet.field": ["genre", "language"],
        "facet.mincount": 1,
        "stats": "true",
        "stats.field": ["price", "rating"],
    }
    if fq:
        params["fq"] = fq

    try:
        data       = solr_query(params)
        docs       = data["response"]["docs"]
        num_found  = data["response"]["numFound"]
        highlights = data.get("highlighting", {})
        genres     = _parse_facet(data, "genre")
        languages  = _parse_facet(data, "language")
        stats      = data.get("stats", {}).get("stats_fields", {})

        # Attach highlight snippets to docs
        for doc in docs:
            hl = highlights.get(doc["id"], {})
            doc["hl_description"] = hl.get("description", [""])[0]
            doc["hl_title"]       = hl.get("title", [doc.get("title", "")])[0]

        total_pages = (num_found + rows - 1) // rows
        error = None
    except Exception as e:
        docs = []; num_found = 0; total_pages = 0
        genres = []; languages = []; stats = {}
        error = f"Solr connection error: {e}"

    return render_template(
        "results.html",
        docs=docs,
        num_found=num_found,
        query=query,
        genre=genre,
        language=language,
        min_price=min_price,
        max_price=max_price,
        min_rating=min_rating,
        sort=sort,
        page=page,
        total_pages=total_pages,
        genres=genres,
        languages=languages,
        stats=stats,
        error=error,
    )


@app.route("/autocomplete")
def autocomplete():
    """Return title suggestions for the autocomplete feature."""
    q = request.args.get("q", "").strip()
    if len(q) < 2:
        return jsonify([])
    try:
        data = solr_query({
            "q": f"title:{q}*",
            "fl": "title,author",
            "rows": 8,
        })
        suggestions = [
            {"title": d["title"], "author": d.get("author", "")}
            for d in data["response"]["docs"]
        ]
    except Exception:
        suggestions = []
    return jsonify(suggestions)


@app.route("/book/<book_id>")
def book_detail(book_id):
    try:
        data = solr_query({"q": f"id:{book_id}", "rows": 1})
        doc  = data["response"]["docs"][0] if data["response"]["docs"] else None
    except Exception:
        doc = None
    return render_template("book_detail.html", book=doc)


def _parse_facet(data: dict, field: str) -> list:
    raw = data.get("facet_counts", {}).get("facet_fields", {}).get(field, [])
    return [(raw[i], raw[i + 1]) for i in range(0, len(raw) - 1, 2)]


if __name__ == "__main__":
    app.run(debug=True, port=5000)
