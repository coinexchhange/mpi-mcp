#!/usr/bin/env bash
# Call the live MCP server the way a client does, and fail if its shape has changed.
#
#   ./scripts/smoke.sh                 # against https://mpitool.eu/mcp
#   MPI_MCP_URL=http://localhost:8000/mcp ./scripts/smoke.sh
#
# Needs curl and python3. Read-only: it initialises a session and calls `coverage`.
set -euo pipefail

URL="${MPI_MCP_URL:-https://mpitool.eu/mcp}"
ACCEPT="application/json, text/event-stream"

say() { printf '%s\n' "$*"; }

say "endpoint: $URL"

# 1. initialize — the server answers as server-sent events and always sends a session id.
headers="$(mktemp)"
body="$(mktemp)"
trap 'rm -f "$headers" "$body"' EXIT

code="$(curl -sS -m 30 -o "$body" -D "$headers" -w '%{http_code}' "$URL" \
  -H 'content-type: application/json' -H "accept: $ACCEPT" \
  -d '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-03-26","capabilities":{},"clientInfo":{"name":"mpi-smoke","version":"1"}}}')"
[ "$code" = "200" ] || { say "FAIL initialize -> $code"; exit 1; }

session="$(grep -i '^mcp-session-id:' "$headers" | tr -d '\r' | awk '{print $2}')"
[ -n "$session" ] || { say "FAIL initialize returned no mcp-session-id"; exit 1; }
say "initialize: 200, session ok"

# 2. tools/list — eight tools, including the two that carry a call to action.
curl -sS -m 30 "$URL" \
  -H 'content-type: application/json' -H "accept: $ACCEPT" -H "mcp-session-id: $session" \
  -d '{"jsonrpc":"2.0","id":2,"method":"tools/list"}' > "$body"

python3 - "$body" <<'PY'
import json, sys
raw = open(sys.argv[1]).read()
frames = [l[6:] for l in raw.splitlines() if l.startswith("data: ")]
data = json.loads(frames[-1]) if frames else json.loads(raw)
tools = {t["name"] for t in data["result"]["tools"]}
expected = {"coverage","list_regions","region_benchmark","country_benchmark",
            "position_check","rank_regions","search_properties","property_page"}
missing = expected - tools
if missing:
    print("FAIL missing tools:", sorted(missing)); sys.exit(1)
print(f"tools/list: {len(tools)} tools")
PY

# 3. a real call — the catalogue, with its citation.
curl -sS -m 30 "$URL" \
  -H 'content-type: application/json' -H "accept: $ACCEPT" -H "mcp-session-id: $session" \
  -d '{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"coverage","arguments":{"context":"checking coverage before citing a figure"}}}' > "$body"

python3 - "$body" <<'PY'
import json, sys
raw = open(sys.argv[1]).read()
frames = [l[6:] for l in raw.splitlines() if l.startswith("data: ")]
data = json.loads(frames[-1]) if frames else json.loads(raw)
result = data["result"]
if result.get("isError"):
    print("FAIL coverage returned an error:", result); sys.exit(1)
body = json.loads(result["content"][0]["text"])
assert body["citation"]["url"], "coverage must carry a citation url"
print(f"coverage: {body['countries']} countries, {body['regions']} regions, citation ok")
PY

say "SMOKE OK"
