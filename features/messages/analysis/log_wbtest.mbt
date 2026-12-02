///|
test "claude_message keeps user turns only" {
  let log =
    #|{"type":"user","timestamp":"2026-10-20T01:00:00.000Z","cwd":"/w","message":{"content":"hello"}}
    #|{"type":"assistant","message":{"content":"hi"}}
    #|{"type":"user","isMeta":true,"message":{"content":"meta"}}
    #|{"type":"user","isSidechain":true,"message":{"content":"side"}}
    #|not json
    #|{"type":"user","message":{"content":[{"type":"text","text":"a"},{"type":"image"},{"type":"text","text":"b"}]}}
    #|{"type":"user","message":{"content":"   "}}

  let rows = claude_rows(log, project="-Users-me-repo", session="s1")

  assert_eq(rows.map(r => r.raw), ["hello", "a b"])
  assert_eq(rows[0].role, "main")
  assert_eq(rows[0].cwd, "/w")
  assert_eq(rows[1].ts, "")
}

///|
test "claude_message marks codex worktrees as worker" {
  let log =
    #|{"type":"user","message":{"content":"x"}}

  let rows = claude_rows(
    log,
    project="-Users-me--codex-worktrees-abc",
    session="s",
  )

  assert_eq(rows[0].role, "worker")
}

///|
test "CodexSession follows the thread source" {
  let log =
    #|{"type":"response_item","payload":{"role":"user","content":[{"text":"before meta"}]}}
    #|{"type":"session_meta","payload":{"thread_source":"agent_created_thread","cwd":"/w"}}
    #|{"type":"response_item","timestamp":"t1","payload":{"role":"user","content":[{"text":"a"},{"text":"b"}]}}
    #|{"type":"response_item","payload":{"role":"assistant","content":[{"text":"reply"}]}}
    #|{"type":"session_meta","payload":{"thread_source":"subagent"}}
    #|{"type":"response_item","payload":{"role":"user","content":[{"text":"hidden"}]}}

  let rows = codex_rows(log, session="s")

  assert_eq(rows.length(), 1)
  assert_eq(rows[0].raw, "a b")

  assert_eq(rows[0].role, "worker")
  assert_eq(rows[0].cwd, "/w")
}

///|
test "Codex keeps owner messages discussing the side conversation boundary" {
  let log =
    #|{"type":"session_meta","payload":{"thread_source":"user"}}
    #|{"type":"response_item","payload":{"role":"user","content":[{"text":"Side conversation boundary. What does this mean?"}]}}
    #|{"type":"response_item","payload":{"role":"user","content":[{"text":"Side conversation boundary. Everything before this boundary is inherited history from the parent thread. Why does this appear?"}]}}
    #|{"type":"response_item","payload":{"role":"user","content":[{"text":"Explain this: Side conversation boundary. Everything before this boundary is inherited history from the parent thread. It is reference context only. It is not your current task."}]}}

  assert_eq(codex_rows(log, session="s").length(), 3)
}

///|
fn claude_rows(
  log : String,
  project~ : String,
  session~ : String,
) -> Array[RawMessage] {
  log
  .split("\n")
  .filter_map(line => claude_message(line, project~, session~))
  .collect()
}

///|
fn codex_rows(log : String, session~ : String) -> Array[RawMessage] {
  let reader = CodexSession::new(session)
  log.split("\n").filter_map(line => reader.read_line(line)).collect()
}
