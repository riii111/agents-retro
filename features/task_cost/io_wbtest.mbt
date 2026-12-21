///|
async test "input costs remain separate from period-filtered usage" {
  let dir = @fs.tmpdir(prefix="task-cost")
  defer @fs.rmdir(dir, recursive=true)
  @fs.mkdir("\{dir}/sessions", recursive=true)
  @fs.write_file(
    "\{dir}/sessions/s.jsonl",
    (
      #|{"timestamp":"2026-10-01T00:00:00Z","type":"token_usage_record","payload":{"response_id":"old","usage":{"input_tokens":100,"cached_input_tokens":0,"cache_write_input_tokens":0,"output_tokens":0}}}
      #|{"timestamp":"2026-10-27T00:00:00Z","type":"token_usage_record","payload":{"response_id":"new","usage":{"input_tokens":1,"cached_input_tokens":0,"cache_write_input_tokens":0,"output_tokens":2}}}
    ),
  )
  @fs.write_file(
    "\{dir}/input.json",
    (
      #|{"assignments":[{"source":"codex","session":"s","parent":"p","phase":"implementation","attempt":"1","outcome":"unknown","evidence":"task","cost":{"id":"bill","kind":"actual","currency":"USD","amount_micros":100,"evidence":"invoice"}},{"source":"codex","session":"no-usage","parent":"p","phase":"review","attempt":"2","outcome":"unknown","evidence":"task","cost":{"id":"other","kind":"actual","currency":"USD","amount_micros":200,"evidence":"invoice"}}]}
    ),
  )
  let matches = command(dir).parse(argv=[
    "--projects",
    "\{dir}/missing",
    "--sessions",
    "\{dir}/sessions",
    "--crew",
    "\{dir}/missing",
    "--input",
    "\{dir}/input.json",
  ])
  let output = report(matches, 1_793_143_854_000L)
  assert_true(
    output.contains(
      "\"cost_scope\":\"supplied assignments, not filtered by report period\"",
    ),
  )
  assert_true(output.contains("\"amount_micros\":300"))
  assert_true(output.contains("\"responses\":1,\"input\":1"))
}
