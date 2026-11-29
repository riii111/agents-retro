# Agent rework input

Each nonblank line has a case ID, an incident ID that stays the same across retries, a UTC timestamp to the second, a cause, an action, a status (`resolved` or `unresolved`), and an evidence reference:

```json
{"case_id":"ci","incident_id":"baseline","at":"2026-11-29T07:00:00Z","cause":"Cache conditions differed","action":"Reran with matching cache conditions","status":"resolved","evidence":"run:comparison-2"}
```

The schema-version 1 JSON report includes incidents updated in the selected UTC period, using the latest observation per case and incident. Identical observations count once; contradictory observations at the same timestamp fail the report. A resolved incident that returns to unresolved in the period counts once as reopened, even if resolved again before the period ends. Keep earlier observations to capture a reopening across a period boundary.

Write a new observation only when the state or evidence changes. Re-deliveries must preserve the original timestamp and fields. Use original evidence references and do not include secrets or raw private transcript content. The tool validates required fields but does not verify the source or follow any evidence links.
