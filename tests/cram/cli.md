# CLI wiring

The executable built from `cmd/main` is `main.exe`.

## Version

```mooncram
$ main.exe --version
0.1.1
```

## Arguments reach the report

`--projects`, `--days` and `--limit` select the logs and shape the JSON on standard output.
The fixture has no timestamps, so a copy gets the current UTC time on every record and a current file modification time.

```mooncram
$ mkdir projects && sed "s/^{/{\"timestamp\":\"$(date -u +%Y-%m-%dT%H:%M:%S.000Z)\",/" "$TESTDIR/fixtures/cli/projects/demo/s1.jsonl" > projects/s1.jsonl
```

```mooncram
$ main.exe tools --projects projects --days 3 --limit 5
{"days":3,"records":1,"total":{"failures":1,"repeats":0,"sidechain_failures":0,"sessions":1},"tools":[{"tool":"Bash","command":"cargo test","failures":1,"repeats":0,"sidechain_failures":0,"sessions":1}]}
```

## Unknown subcommand

Nothing is written to standard output and the exit code is 1.

```mooncram
$ main.exe bogus 2>/dev/null
[1]
```

## Invalid option value

```mooncram
$ main.exe tools --days abc 2>/dev/null
[1]
```

## Agent rework evidence stays separate from conversation logs

Only the supplied JSONL is read. A duplicate observation does not count twice.

```mooncram
$ now=$(date -u +%Y-%m-%dT%H:%M:%SZ); line=$(printf '{"case_id":"ci","incident_id":"one","at":"%s","cause":"missing baseline","action":"repeat comparison","status":"resolved","evidence":"run:example"}' "$now"); printf '%s\n%s\n' "$line" "$line" > rework.jsonl
```

```mooncram
$ main.exe agent-rework --days 7 --input rework.jsonl | sed -E 's/[0-9][0-9][0-9][0-9]-[0-9T:Z-]+/TIMESTAMP/g'
{"schema_version":1,"period":{"since":"TIMESTAMP","until":"TIMESTAMP"},"resolved":1,"unresolved":0,"reopened":0,"incidents":[{"case_id":"ci","incident_id":"one","at":"TIMESTAMP","cause":"missing baseline","action":"repeat comparison","status":"resolved","evidence":"run:example"}]}
```

```mooncram
$ printf '{"case_id":"ci"}\n' > invalid.jsonl
```

```mooncram
$ main.exe agent-rework --input invalid.jsonl 2>/dev/null
[1]
```

## Invalid UTF-8 cannot merge distinct incident identifiers

```mooncram
$ now=$(date -u +%Y-%m-%dT%H:%M:%SZ); for byte in '\376' '\377'; do printf '{"case_id":"ci","incident_id":"%b","at":"%s","cause":"baseline","action":"rerun","status":"resolved","evidence":"run:example"}\n' "$byte" "$now"; done > invalid-utf8.jsonl
```

```mooncram
$ main.exe agent-rework --input invalid-utf8.jsonl 2>/dev/null
[1]
```
