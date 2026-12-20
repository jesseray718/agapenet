#!/usr/bin/env bash
set -euo pipefail

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

DB="$TMP_DIR/verify_demo.db"
CHAIN="$TMP_DIR/chain.jsonl"

python3 - "$DB" "$CHAIN" <<'PY'
import hashlib, json, sqlite3, sys, time

db_path, chain_path = sys.argv[1], sys.argv[2]
con = sqlite3.connect(db_path)
cur = con.cursor()
cur.execute("CREATE VIRTUAL TABLE IF NOT EXISTS pods USING fts5(id, title, body)")
rows = [
    ("m1", "Offline Ledger", "Append-only JSONL with SHA-256 links."),
    ("m2", "Edge Retrieval", "SQLite3 FTS5 lookup without network calls."),
]
cur.executemany("INSERT INTO pods VALUES (?, ?, ?)", rows)
con.commit()

prev = "0" * 64
with open(chain_path, "w", encoding="utf-8") as f:
    for doc_id, title, body in rows:
        rec = {"id": doc_id, "title": title, "ts": int(time.time()), "prev": prev}
        digest = hashlib.sha256(json.dumps(rec, sort_keys=True).encode()).hexdigest()
        rec["hash"] = digest
        f.write(json.dumps(rec) + "\n")
        prev = digest

hits = cur.execute("SELECT id, title FROM pods WHERE pods MATCH 'ledger'").fetchall()
print(f"fts5_hits={len(hits)} chain_rows=2 head_hash={prev[:16]}")
con.close()
PY
