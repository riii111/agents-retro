# Task usage and cost

```sh
agents-retro task-cost --days 7 --input assignments.json
```

The command reads Claude Code and Codex usage logs and Crew launch and review state. Use `--projects`, `--sessions`, and `--crew` to select different directories. The default Crew directory is `~/.local/state/harnexus-crew`; pass `--crew` when Crew uses another state directory.

Crew links a Codex worker or reviewer session to the first task reference in its record. Supply a parent mapping when that reference has a known parent. Crew records do not establish a phase, attempt, outcome, or charge for each response. These fields remain null until supported by an assignment. Sessions with conflicting Crew references remain unassigned. The command does not infer a parent from a task number.

The optional JSON input has two arrays:

- `parents`: `manager` is the first Crew task reference, `parent` is the parent identifier, and `evidence` identifies the source of that relationship.
- `assignments`: `source` is `codex` or `claude`; `session` identifies the log session; optional `turn` restricts a Codex assignment to one turn. `parent`, `phase`, `attempt`, `outcome`, and `evidence` describe that scope. Phase is `implementation`, `ci_fix`, `verification`, `review`, or `unknown`; outcome is `success`, `failure`, `interrupted`, or `unknown`. Omit `turn` only when the whole session has the stated attribution. Claude assignments cover a session, not an individual turn.

Overlapping session and turn assignments are rejected. A manual parent that contradicts a mapped Crew reference is rejected. Do not reuse an assignment for multiple unrelated tasks. A missing assignment leaves attribution unknown.

An assignment may have a `cost` object with a unique `id`, `kind` (`actual` or `estimate`), `currency`, integer `amount_micros` (millionths of that currency), and `evidence`. Each cost must cover exactly the scope assigned to it and must not overlap another cost, even if the records have different IDs. Omit `cost` if no amount is known. Never distribute a shared invoice by token count. The command checks duplicate IDs, but cannot verify that distinct billing records do not overlap.

Usage is grouped by parent, task reference, phase, attempt, outcome, and model. `input` excludes cached reads; `cache_read`, `cache_creation`, and `output` are separate. Repeated response IDs are counted once per source; conflicting copies are excluded and counted in `conflicting_responses`. Records without the required identity or usage fields are excluded and counted in `missing_usage_records`. Missing model and attribution fields are null.

`cost_subtotals` separately sums supplied amounts by parent, currency, and kind. `costs` lists each assignment with its supplied amount and evidence, or null when the amount is unknown. They cover the supplied assignments, including sessions outside `--days`, not the report period. Cost completeness is unknown: an empty subtotal or a missing amount is not zero cost. The command does not look up prices or calculate estimates.

This example uses only fictional data:

```sh
dir=$(mktemp -d)
mkdir -p "$dir/sessions"
cat > "$dir/sessions/example.jsonl" <<'JSONL'
{"timestamp":"2025-01-01T00:00:00Z","type":"session_meta","payload":{"id":"example"}}
{"timestamp":"2025-01-01T00:00:01Z","type":"token_usage_record","payload":{"response_id":"r1","turn_id":"t1","model":"example-model","usage":{"input_tokens":100,"cached_input_tokens":80,"cache_write_input_tokens":0,"output_tokens":10}}}
JSONL
cat > "$dir/assignments.json" <<'JSON'
{"assignments":[{"source":"codex","session":"example","turn":"t1","parent":"parent-1","phase":"ci_fix","attempt":"1","outcome":"failure","evidence":"incident-1","cost":{"id":"bill-1","kind":"actual","currency":"USD","amount_micros":2500,"evidence":"invoice-line-1"}}]}
JSON
agents-retro task-cost --days 36500 --sessions "$dir/sessions" --projects "$dir/none" --crew "$dir/none" --input "$dir/assignments.json"
```

The usage row has 20 input, 80 cached-read, and 10 output tokens. The separately scoped actual-cost subtotal is 2,500 millionths of USD. Paths and evidence are private local inputs; reports can contain task identifiers and billing evidence.
