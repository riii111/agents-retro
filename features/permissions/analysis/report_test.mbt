///|
fn read_events(
  report : @analysis.Report,
  source : String,
  since_ms~ : Int64 = 0L,
) -> Unit {
  for line in source.split("\n") {
    report.read_event(line, since_ms~)
  }
}

///|
test "complete permission report keeps causes sessions sandbox evidence and ordering" {
  let report = @analysis.Report::new(home="/home/me")

  read_events(
    report,
    (
      #|{"time":"1970-01-01T09:00:00+0900","event":"PermissionRequest","tool":"Bash","command":"git status","session":"one","cwd":"/home/me/repo"}
      #|{"time":"1970-01-01T09:00:00+0900","event":"PermissionRequest","tool":"Bash","command":"git status","session":"one","cwd":"/home/me/repo"}
      #|{"time":"1970-01-01T09:00:00+0900","event":"PermissionRequest","tool":"Bash","command":"cd /repo && git status","unsandboxed":true,"session":"two","cwd":"/home/me/repo"}
      #|{"time":"1970-01-01T00:00:00+0000","event":"PermissionRequest","tool":"Read","session":"three","cwd":"/home/meow/x"}
      #|{"time":"1970-01-01T00:00:00+0000","event":"PermissionDenied","tool":"Bash","command":"git push","reason":"blocked [external]","session":"one","cwd":"/home/me/repo"}
      #|{"time":"1970-01-01T00:00:00+0000","event":"PermissionDenied","tool":"Bash","command":"git push","reason":"blocked [external]","session":"two","cwd":"/home/me/repo"}
      #|{"time":"1970-01-01T00:00:00+0000","event":"PermissionDenied","tool":"Bash","command":"git push","reason":"Classifier unavailable","session":"one","cwd":"/home/me/repo"}
      #|{"time":"1970-01-01T00:00:00+0000","event":"PermissionDenied","tool":"Bash","command":"cargo test","reason":"Auto mode could not evaluate this action","session":"one","cwd":"/home/me/repo"}
    ),
  )

  let session = report.start_session()

  session.read_line(
    (
      #|{"type":"assistant","message":{"content":[{"type":"tool_use","id":"shared","name":"Bash","input":{"command":"cargo test"}},{"type":"tool_result","tool_use_id":"shared","content":[{"text":"open /home/me/repo/.git/config: Operation not permitted\n'/home/me/.cache/tool/a/b': Read-only file system\ndeny network-outbound example.com:443"},null]}]}}
    ),
  )

  session.read_line(
    (
      #|{"message":{"content":[{"type":"tool_use","id":"outside","name":"Bash","input":{"command":"npm install","dangerouslyDisableSandbox":true}},{"type":"tool_result","tool_use_id":"outside","content":"open /secret: Operation not permitted\ndeny network-outbound ignored.example"}]}}
    ),
  )

  report
  .start_session()
  .read_line(
    (
      #|{"message":{"content":[{"type":"tool_result","tool_use_id":"shared","content":"open /wrong: Operation not permitted"}]}}
    ),
  )

  let expected =
    #|# Sandbox report: last 7 days, 2 session records
    #|
    #|## Permission prompts by command shape
    #|    2  single command
    #|    1  compound (rerun outside the sandbox)
    #|    1  tool: Read
    #|
    #|## Permission prompts by command
    #|    3  git status  (2 sessions)
    #|    1  tool: Read  (1 sessions)
    #|
    #|## Permission prompts by working directory
    #|    3  ~/repo
    #|    1  /home/meow/x
    #|
    #|## Auto mode denials by command shape
    #|    4  single command
    #|
    #|## Auto mode denials by cause and command
    #|    2  rule: external | git push  (2 sessions)
    #|    1  classifier unavailable (not a settings issue) | git push  (1 sessions)
    #|    1  no verdict (not a settings issue) | cargo test  (1 sessions)
    #|
    #|## Auto mode denials by working directory
    #|    4  ~/repo
    #|
    #|## Auto mode denials by cause
    #|    2  rule: external
    #|    1  classifier unavailable (not a settings issue)
    #|    1  no verdict (not a settings issue)
    #|
    #|## Commands rerun outside the sandbox
    #|    1  npm install
    #|
    #|## Sandboxed commands that failed to write
    #|    1  cargo test
    #|
    #|## Paths the sandbox refused to write
    #|    1  ~/repo/.git
    #|    1  ~/.cache/tool/a
    #|
    #|## Hosts the sandbox refused
    #|    1  example.com  (1 sessions)

  assert_eq(report.format(days=7L, records=2, limit=15), expected + "\n\n")
}

///|
test "empty permission report" {
  let expected =
    #|# Sandbox report: last 7 days, 0 session records
    #|
    #|## Permission prompts by command shape
    #|(none)
    #|
    #|## Permission prompts by command
    #|(none)
    #|
    #|## Permission prompts by working directory
    #|(none)
    #|
    #|## Auto mode denials by command shape
    #|(none)
    #|
    #|## Auto mode denials by cause and command
    #|(none)
    #|
    #|## Auto mode denials by working directory
    #|(none)
    #|
    #|## Auto mode denials by cause
    #|(none)
    #|
    #|## Commands rerun outside the sandbox
    #|(none)
    #|
    #|## Sandboxed commands that failed to write
    #|(none)
    #|
    #|## Paths the sandbox refused to write
    #|(none)
    #|
    #|## Hosts the sandbox refused
    #|(none)

  assert_eq(
    @analysis.Report::new(home="/home/me").format(days=7L, records=0, limit=15),
    expected + "\n\n",
  )
}

///|
test "permission cutoff malformed lines and limited stable ordering" {
  let report = @analysis.Report::new(home="/home/me")

  read_events(
    report,
    (
      #|{"time":"1970-01-01T08:59:59+0900","event":"PermissionRequest","tool":"Bash","command":"excluded"}
      #|not json
      #|{"time":"invalid","event":"PermissionRequest"}
      #|{"time":"1970-01-01T09:00:00+0900","event":"Other"}
      #|{"time":"1970-01-01T09:00:00+0900","event":"PermissionRequest","tool":"Bash","command":"zeta","session":"one"}
      #|{"time":"1969-12-31T19:00:01-0500","event":"PermissionRequest","tool":"Bash","command":"alpha","session":"two"}
      #|{"time":"1970-01-01T00:00:01+0000","event":"PermissionRequest","tool":"Bash","command":"zeta","session":"two"}
      #|{"time":"1970-01-01T00:00:01+0000","event":"PermissionRequest","tool":"Bash","command":"alpha","session":"two"}
    ),
  )

  let limited = report.format(days=7L, records=0, limit=1)

  assert_true(
    limited.contains(
      "## Permission prompts by command\n    2  zeta  (2 sessions)\n\n",
    ),
  )
  assert_false(limited.contains("alpha"))

  let all = report.format(days=7L, records=0, limit=15)

  assert_true(
    all.contains("    2  zeta  (2 sessions)\n    2  alpha  (1 sessions)\n"),
  )
  assert_false(all.contains("excluded"))

  let limit = 0

  assert_true(
    report
    .format(days=7L, records=0, limit~)
    .contains("## Permission prompts by command\n\n"),
  )
}

///|
test "events with missing and null tool names use unknown" {
  let report = @analysis.Report::new(home="/home/me")

  read_events(
    report,
    (
      #|{"time":"1970-01-01T00:00:00+0000","event":"PermissionRequest","session":"one"}
      #|{"time":"1970-01-01T00:00:00+0000","event":"PermissionRequest","session":"two","tool":null}
      #|{"time":"1970-01-01T00:00:00+0000","event":"PermissionRequest","session":"one","tool":"Read"}
    ),
  )

  let output = report.format(days=7L, records=0, limit=15)

  assert_true(output.contains("    2  tool: unknown  (2 sessions)\n"))
  assert_true(output.contains("    1  tool: Read  (1 sessions)\n"))
  assert_false(output.contains("tool: None"))
}

///|
fn tool_result_line(id : String, output : String) -> String {
  let call =
    #|{"message":{"content":[{"type":"tool_use","id":"ID","name":"Bash","input":{"command":"curl x"}},{"type":"tool_result","tool_use_id":"ID","content":"OUTPUT"}]}}
  call.replace_all(old="ID", new=id).replace_all(old="OUTPUT", new=output)
}

///|
test "hosts count violations and distinct sessions" {
  let report = @analysis.Report::new(home="/home/me")
  let deny = "deny network-outbound example.com:443"

  let first = report.start_session(id="one")
  first.read_line(tool_result_line("a", deny))
  first.read_line(tool_result_line("b", deny))
  first.read_line(tool_result_line("c", "deny network-outbound other.test:80"))

  // A subagent log of the same conversation is the same session.
  report.start_session(id="one").read_line(tool_result_line("d", deny))
  report.start_session(id="two").read_line(tool_result_line("e", deny))
  report
  .start_session()
  .read_line(tool_result_line("f", "deny network-outbound other.test:80"))

  let output = report.format(days=7L, records=4, limit=15)

  assert_true(
    output.contains(
      "## Hosts the sandbox refused\n    4  example.com  (2 sessions)\n    2  other.test  (2 sessions)\n",
    ),
  )
}

///|
test "refused paths drop the backslash of an escaped quote and keep escaped spaces" {
  let report = @analysis.Report::new(home="/home/me")
  let session = report.start_session()

  session.read_line(
    tool_result_line(
      "a", "touch: \\\\\\\"/home/me/.cache/app\\\\\\\": Operation not permitted",
    ),
  )
  session.read_line(
    tool_result_line(
      "b", "open /home/me/Library/Application\\\\ Support/app/db: Read-only file system",
    ),
  )
  session.read_line(
    tool_result_line("c", "open /var/data/x\\\\n: Operation not permitted"),
  )

  session.read_line(
    tool_result_line("d", "touch: '/var/lib/name\\\\': Operation not permitted"),
  )

  let output = report.format(days=7L, records=1, limit=15)

  assert_true(output.contains("    1  /var/lib/name\\\n"))
  assert_true(output.contains("    1  ~/.cache/app\n"))
  assert_true(output.contains("    1  ~/Library/Application Support/app\n"))
  assert_true(output.contains("    1  /var/data/x\n"))
}

///|
test "classified and legacy events share command counts and distinct sessions" {
  let report = @analysis.Report::new(home="/home/me")
  read_events(
    report,
    (
      #|{"time":"1970-01-01T00:00:00+0000","event":"PermissionRequest","tool":"Bash","session":"a","command":"git status"}
      #|{"time":"1970-01-01T00:00:00+0000","event":"PermissionRequest","tool":"Bash","session":"a","classification":{"head":"git status","shape":"single command"}}
      #|{"time":"1970-01-01T00:00:00+0000","event":"PermissionRequest","tool":"Bash","session":"b","classification":{"head":"git status","shape":"compound"},"unsandboxed":true}
      #|{"time":"1969-12-31T23:59:59+0000","event":"PermissionRequest","tool":"Bash","classification":{"head":"git status","shape":"single command"}}
      #|{"time":"1970-01-01T00:00:00+0000","event":"PermissionDenied","tool":"Bash","classification":{"head":"new_Tool-1.2","shape":"variable assignment","cause":"rule"}}
    ),
  )
  let output = report.format(days=7L, records=0, limit=15)
  assert_true(output.contains("    3  git status  (2 sessions)"))
  assert_true(
    output.contains(
      "    2  single command\n    1  compound (rerun outside the sandbox)",
    ),
  )
  assert_true(output.contains("    1  rule | new_Tool-1.2  (1 sessions)"))
}

///|
test "invalid classifications cannot expose raw commands, reasons or arbitrary labels" {
  let report = @analysis.Report::new(home="/home/me")
  read_events(
    report,
    (
      #|{"time":"1970-01-01T00:00:00+0000","event":"PermissionDenied","tool":"Bash","classification":null,"command":"git PRIVATE","reason":"blocked [PRIVATE]"}
      #|{"time":"1970-01-01T00:00:00+0000","event":"PermissionDenied","tool":"Bash","classification":{"head":"git PRIVATE","shape":"PRIVATE","cause":"rule: PRIVATE"}}
      #|{"time":"1970-01-01T00:00:00+0000","event":"PermissionDenied","tool":"Bash","classification":{"head":"PRIVATE12345678901234567890123456"}}
      #|{"time":"1970-01-01T00:00:00+0000","event":"PermissionDenied","tool":"Bash","classification":{"head":"$PRIVATE"}}
    ),
  )
  let output = report.format(days=7L, records=0, limit=15)
  assert_false(output.contains("PRIVATE"))
  assert_true(output.contains("    4  unknown | unknown  (1 sessions)"))
}
