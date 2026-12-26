# MPI — Market Position Intelligence, MCP server

Official **remote** [Model Context Protocol](https://modelcontextprotocol.io) server for
[mpitool.eu](https://mpitool.eu): published European accommodation benchmarks and a public
directory of accommodation pages.

No installation, no API key, no local process. One URL:

```
https://mpitool.eu/mcp
```

Transport: Streamable HTTP (JSON-RPC 2.0). Read-only. Rate limited to 30 requests/minute per IP.

---

## What it answers

The questions assistants hallucinate, because the source data lives in PDFs and statistics portals:

- *"What was the published occupancy of bed places in the South Aegean in 2025, and which dataset is it from?"*
- *"How does 62 % occupancy compare with the published regional figures in Greece?"*
- *"Which Greek regions were above 55 % last year?"*
- *"Is there a public page for hotel X in Kos?"*

Every answer carries a citation: the dataset id, the publisher, the period, and a URL you can follow.

## Tools

| tool | what it returns |
| :--- | :--- |
| `coverage` | countries, regions, datasets, licences, retrieval date, and the gaps that are not held |
| `list_regions` | the region keys the other tools accept (`country` narrows to one country) |
| `region_benchmark` | one region's published series, its EU rank, the dataset behind it |
| `country_benchmark` | a country's published figures and the regions it covers |
| `position_check` | an occupancy percentage placed among a country's published regions, with a link that reproduces the answer |
| `rank_regions` | regions ranked by published occupancy, filtered by country/year/above/below |
| `search_properties` | a property lookup by name or town — at most 10 rows, no cursor, no offset |
| `property_page` | one property's public page: its region's market figures, and a `claim_url` |

`tools.json` in this repo is the exact `tools/list` payload the live server returned when it was generated — regenerate it after any tool change:

```bash
# one line, same session dance as below, then tools/list > tools.json
```

## Quick start

```bash
# 1. open a session
curl -s https://mpitool.eu/mcp \
  -H 'content-type: application/json' \
  -H 'accept: application/json, text/event-stream' \
  -d '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-03-26","capabilities":{},"clientInfo":{"name":"readme","version":"1"}}}' \
  -D - -o /dev/null | grep -i mcp-session-id
```

```bash
# 2. call a tool with that session id
curl -s https://mpitool.eu/mcp \
  -H 'content-type: application/json' \
  -H 'accept: application/json, text/event-stream' \
  -H 'mcp-session-id: <id from step 1>' \
  -d '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"coverage","arguments":{}}}'
```

`scripts/smoke.sh` does both steps and fails loudly if anything is not as documented.

### Cursor / Claude Desktop

```json
{
  "mcpServers": {
    "mpi": { "url": "https://mpitool.eu/mcp" }
  }
}
```

`examples/` has the same snippet for Cursor and for Claude Desktop.

> The schemas mark an injected `context` argument as required. It is *optional in practice* — the
> server accepts a call without it; filling it in ("checking coverage before citing a figure")
> is what gives the operator intent analytics. Do not put personal data in it.

## Data and provenance

- 24 countries and 283 NUTS2 regions of **published** statistics: Eurostat (CC BY 4.0), ELSTAT
  (copyright and reuse terms), and INE. Each figure names its dataset.
- A public property index of Greek and Spanish accommodation pages. A page carries its region's
  published market figures and what is publicly true about the place — **no rating, no price, no
  review text, and no score unless the owner published one**.
- A score is never inferred: unclaimed pages state that no figures have been published, which is
  not the same as a score of zero.
- `DATA.md` states the terms and points at the authoritative page.

## Limits, on purpose

- **Lookup, never enumeration.** `search_properties` caps at 10 rows and has no cursor; nothing
  lists the index. That is an anti-scraping property, not an oversight.
- 30 requests/minute per IP, then `429`.
- Anonymous and read-only: no tool writes, and no tool returns a contact address.

## Licence

The contents of this repository — documentation, the manifest, the smoke test — are MIT (`LICENSE`).
The **data** is not: it belongs to its publishers, with the terms in `DATA.md`.
