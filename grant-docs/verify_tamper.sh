#!/usr/bin/env bash
set -euo pipefail

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

CHAIN="$TMP/chain.jsonl"
python3 - "$CHAIN" <<'PY'
import hashlib, json, sys

prev = "0" * 64
rows = []
for i, msg in enumerate(["genesis", "pod-seal", "audit-ok"], 1):
    rec = {"seq": i, "msg": msg, "prev": prev}
    h = hashlib.sha256(json.dumps(rec, sort_keys=True).encode()).hexdigest()
    rec["hash"] = h
    rows.append(rec)
    prev = h

# Mutate middle record without rehashing chain -> verifier MUST reject
rows[1]["msg"] = "tampered"

def verify(recs):
    exp_prev = "0" * 64
    for r in recs:
        body = {k: v for k, v in r.items() if k != "hash"}
        if body["prev"] != exp_prev:
            return False
        if hashlib.sha256(json.dumps(body, sort_keys=True).encode()).hexdigest() != r["hash"]:
            return False
        exp_prev = r["hash"]
    return True

assert verify(rows) is False, "Expected tamper detection failure"
print("PASS: injected ledger tamper rejected (fail-closed)")
PY
