///|
test "attribution preserves retries, unknowns, cached tokens and distinct costs" {
  let manifest =
    #|{"assignments":[
    #| {"source":"codex","session":"s","turn":"t1","parent":"parent","phase":"ci_fix","attempt":"1","outcome":"failure","evidence":"incident","cost":{"id":"bill1","kind":"actual","currency":"USD","amount_micros":100,"evidence":"invoice line 1"}},
    #| {"source":"codex","session":"s","turn":"t2","parent":"parent","phase":"verification","attempt":"2","outcome":"success","evidence":"incident","cost":{"id":"estimate1","kind":"estimate","currency":"USD","amount_micros":200,"evidence":"estimate"}}
    #|]}
  let report = @analysis.Report::new(manifest, since="2026-01-01T00:00:00Z")
  let log = report.codex_log(session="s")
  let first =
    #|{"timestamp":"2026-10-01T00:00:00Z","type":"token_usage_record","payload":{"response_id":"r1","turn_id":"t1","model":"m","usage":{"input_tokens":100,"cached_input_tokens":90,"cache_write_input_tokens":0,"output_tokens":10}}}
  let second =
    #|{"timestamp":"2026-10-01T00:00:01Z","type":"token_usage_record","payload":{"response_id":"r2","turn_id":"t2","model":"m","usage":{"input_tokens":100,"cached_input_tokens":0,"cache_write_input_tokens":0,"output_tokens":10}}}
  let unknown =
    #|{"timestamp":"2026-10-01T00:00:02Z","type":"token_usage_record","payload":{"response_id":"r3","turn_id":"t3","usage":{"input_tokens":2,"cached_input_tokens":0,"cache_write_input_tokens":0,"output_tokens":1}}}
  for line in [first, first, second, unknown] {
    log.read_line(line)
  }
  let output = report.to_json(days=7L).stringify()
  assert_true(output.contains("\"conflicting_responses\":0"))
  assert_true(
    output.contains(
      "\"outcome\":\"failure\",\"model\":\"m\",\"responses\":1,\"input\":10,\"cache_read\":90",
    ),
  )
  assert_true(
    output.contains(
      "\"outcome\":\"success\",\"model\":\"m\",\"responses\":1,\"input\":100",
    ),
  )
  assert_true(
    output.contains("\"parent\":null,\"manager\":null,\"phase\":null"),
  )
  assert_true(output.contains("\"kind\":\"actual\",\"amount_micros\":100"))
  assert_true(output.contains("\"kind\":\"estimate\",\"amount_micros\":200"))
}

///|
test "conflicting repeated response and incomplete usage are excluded" {
  let report = @analysis.Report::new("{}", since="2026-01-01T00:00:00Z")
  let log = report.codex_log(session="s")
  for
    line in [
      (
        #|{"timestamp":"2026-10-01T00:00:00Z","type":"token_usage_record","payload":{"response_id":"r","usage":{"input_tokens":2,"cached_input_tokens":0,"cache_write_input_tokens":0,"output_tokens":1}}}
      ),
      (
        #|{"timestamp":"2026-10-01T00:00:00Z","type":"token_usage_record","payload":{"response_id":"r","usage":{"input_tokens":3,"cached_input_tokens":0,"cache_write_input_tokens":0,"output_tokens":1}}}
      ),
      (
        #|{"timestamp":"2026-10-01T00:00:00Z","type":"token_usage_record","payload":{"response_id":"missing","usage":{"input_tokens":3,"output_tokens":1}}}
      ),
    ] {
    log.read_line(line)
  }
  let output = report.to_json(days=7L).stringify()
  assert_true(output.contains("\"conflicting_responses\":1"))
  assert_true(output.contains("\"missing_usage_records\":1"))
  assert_true(output.contains("\"usage\":[]"))
}

///|
test "crew task requires an explicit parent and never invents a phase" {
  let report = @analysis.Report::new(
    (
      #|{"parents":[{"manager":"issue","parent":"parent","evidence":"hierarchy"}]}
    ),
    since="2026-01-01T00:00:00Z",
  )
  report.read_crew(
    (
      #|{"threadId":"worker","request":{"documentRefs":["issue"]}}
    ),
    kind="launch",
  )
  let log = report.codex_log(session="worker")
  log.read_line(
    (
      #|{"timestamp":"2026-10-01T00:00:00Z","type":"token_usage_record","payload":{"response_id":"r","usage":{"input_tokens":2,"cached_input_tokens":1,"cache_write_input_tokens":0,"output_tokens":1}}}
    ),
  )
  let output = report.to_json(days=7L).stringify()
  assert_true(
    output.contains(
      "\"parent\":\"parent\",\"manager\":\"issue\",\"phase\":null,\"attempt\":null,\"outcome\":null",
    ),
  )
}

///|
test "overlapping assignments and repeated cost identifiers are rejected" {
  let overlapping =
    #|{"assignments":[{"source":"codex","session":"s","parent":"p","phase":"review","attempt":"1","outcome":"unknown","evidence":"x"},{"source":"codex","session":"s","turn":"t","parent":"p","phase":"review","attempt":"2","outcome":"unknown","evidence":"x"}]}
  let duplicate_cost =
    #|{"assignments":[{"source":"codex","session":"a","parent":"p","phase":"review","attempt":"1","outcome":"unknown","evidence":"x","cost":{"id":"bill","kind":"actual","currency":"USD","amount_micros":1,"evidence":"receipt"}},{"source":"codex","session":"b","parent":"p","phase":"review","attempt":"2","outcome":"unknown","evidence":"x","cost":{"id":"bill","kind":"actual","currency":"USD","amount_micros":1,"evidence":"receipt"}}]}
  for input in [overlapping, duplicate_cost] {
    let rejected = try {
      @analysis.Report::new(input, since="") |> ignore
      false
    } catch {
      _ => true
    }
    assert_true(rejected)
  }
}

///|
test "missing cost stays unknown for each assignment" {
  let report = @analysis.Report::new(
    (
      #|{"assignments":[{"source":"claude","session":"s","parent":"p","phase":"review","attempt":"1","outcome":"interrupted","evidence":"task"}]}
    ),
    since="2026-01-01T00:00:00Z",
  )
  let output = report.to_json(days=7L).stringify()
  assert_true(output.contains("\"unknown_cost_assignments\":1"))
  assert_true(output.contains("\"cost_subtotals\":[]"))
  assert_true(output.contains("\"outcome\":\"interrupted\""))
  assert_true(output.contains("\"cost\":null"))
}

///|
test "Claude and Codex response ids are independent and conflicting crew references stay unknown" {
  let report = @analysis.Report::new("{}", since="2026-01-01T00:00:00Z")
  report.read_crew(
    (
      #|{"threadId":"s","request":{"documentRefs":["one"]}}
    ),
    kind="launch",
  )
  report.read_crew(
    (
      #|{"reviewer":"s","candidate":{"documentRefs":["two"]}}
    ),
    kind="review",
  )
  let claude = report.claude_log(session="s")
  claude.read_line(
    (
      #|{"timestamp":"2026-10-01T00:00:00Z","type":"assistant","sessionId":"s","message":{"id":"r","model":"m","usage":{"input_tokens":1,"cache_creation_input_tokens":2,"cache_read_input_tokens":3,"output_tokens":4}}}
    ),
  )
  let codex = report.codex_log(session="s")
  codex.read_line(
    (
      #|{"timestamp":"2026-10-01T00:00:00Z","type":"token_usage_record","payload":{"response_id":"r","model":"m","usage":{"input_tokens":4,"cached_input_tokens":3,"cache_write_input_tokens":2,"output_tokens":4}}}
    ),
  )
  let output = report.to_json(days=7L).stringify()
  assert_true(output.contains("\"parent\":null,\"manager\":null"))
  assert_true(
    output.contains(
      "\"responses\":2,\"input\":2,\"cache_read\":6,\"cache_creation\":4,\"output\":8",
    ),
  )
}

///|
test "manual turns retain distinct crew task references" {
  let report = @analysis.Report::new(
    (
      #|{"parents":[{"manager":"a","parent":"p","evidence":"hierarchy"},{"manager":"b","parent":"p","evidence":"hierarchy"}],"assignments":[{"source":"codex","session":"a","turn":"t","parent":"p","phase":"review","attempt":"1","outcome":"success","evidence":"task"},{"source":"codex","session":"b","turn":"t","parent":"p","phase":"review","attempt":"1","outcome":"success","evidence":"task"}]}
    ),
    since="2026-01-01T00:00:00Z",
  )
  for session in ["a", "b"] {
    report.read_crew(
      "{\"threadId\":\"\{session}\",\"request\":{\"documentRefs\":[\"\{session}\"]}}",
      kind="launch",
    )
    let log = report.codex_log(session~)
    log.read_line(
      "{\"timestamp\":\"2026-10-01T00:00:00Z\",\"type\":\"token_usage_record\",\"payload\":{\"response_id\":\"\{session}\",\"turn_id\":\"t\",\"usage\":{\"input_tokens\":2,\"cached_input_tokens\":1,\"cache_write_input_tokens\":0,\"output_tokens\":1}}}",
    )
  }
  let output = report.to_json(days=7L).stringify()
  assert_true(output.contains("\"manager\":\"a\",\"phase\":\"review\""))
  assert_true(output.contains("\"manager\":\"b\",\"phase\":\"review\""))
  assert_false(output.contains("\"responses\":2"))
}

///|
test "usage records without a usable payload or usage are counted as missing" {
  let report = @analysis.Report::new("{}", since="2026-01-01T00:00:00Z")
  let log = report.codex_log(session="s")
  for
    line in [
      (
        #|{"timestamp":"2026-10-01T00:00:00Z","type":"token_usage_record","payload":null}
      ),
      (
        #|{"timestamp":"2026-10-01T00:00:00Z","type":"token_usage_record","payload":{"usage":null}}
      ),
      (
        #|{"timestamp":"2026-10-01T00:00:00Z","type":"token_usage_record","payload":{}}
      ),
      (
        #|{"timestamp":"2026-10-01T00:00:00Z","type":"event_msg","payload":{}}
      ),
    ] {
    log.read_line(line)
  }
  let output = report.to_json(days=7L).stringify()
  assert_true(output.contains("\"missing_usage_records\":3"))
}
