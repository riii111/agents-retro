///|
pub struct Log {
  priv report : Report
  priv source : String
  priv mut session : String
}

///|
pub fn claude_candidate(line : BytesView) -> Bool {
  line.find(b"\"usage\"") is Some(_)
}

///|
pub fn codex_candidate(line : BytesView) -> Bool {
  line.find(b"\"token_usage_record\"") is Some(_) ||
  line.find(b"\"session_meta\"") is Some(_)
}

///|
pub fn Report::claude_log(self : Report, session~ : String) -> Log {
  { report: self, source: "claude", session, }
}

///|
pub fn Report::codex_log(self : Report, session~ : String) -> Log {
  { report: self, source: "codex", session, }
}

///|
fn nonnegative(obj : Map[String, Json], field : String) -> Int64? {
  match obj.get(field) {
    Some(Number(n, ..)) if n >= 0.0 &&
      n <= 9_000_000_000_000.0 &&
      n == n.round() => Some(n.to_int64())
    _ => None
  }
}

///|
pub fn Log::read_line(self : Log, line : StringView) -> Unit {
  guard @records.parse_object(line) is Some(record) else { return }
  let kind = string_value(record, "type")
  if self.source == "codex" && kind == "session_meta" {
    if record.get("payload") is Some(Object(meta)) {
      let id = string_value(meta, "id")
      if !id.is_empty() {
        self.session = id
      }
    }
    return
  }
  guard @clock.in_period(
    string_value(record, "timestamp"),
    since=self.report.since,
  ) else {
    return
  }
  let (data, session) = if self.source == "codex" &&
    kind == "token_usage_record" {
    (record.get("payload"), self.session)
  } else if self.source == "claude" && kind == "assistant" {
    let id = string_value(record, "sessionId")
    (record.get("message"), if id.is_empty() { self.session } else { id })
  } else {
    return
  }
  guard data is Some(Object(data)) && data.get("usage") is Some(Object(usage)) else {
    self.report.missing += 1
    return
  }
  let id = if self.source == "codex" {
    string_value(data, "response_id")
  } else {
    string_value(data, "id")
  }
  let turn = if self.source == "codex" {
    string_value(data, "turn_id")
  } else {
    ""
  }
  let model = string_value(data, "model")
  let input = nonnegative(usage, "input_tokens")
  let output = nonnegative(usage, "output_tokens")
  let cache_read = nonnegative(
    usage,
    if self.source == "codex" {
      "cached_input_tokens"
    } else {
      "cache_read_input_tokens"
    },
  )
  let cache_creation = nonnegative(
    usage,
    if self.source == "codex" {
      "cache_write_input_tokens"
    } else {
      "cache_creation_input_tokens"
    },
  )
  guard !id.is_empty() &&
    !session.is_empty() &&
    input is Some(input) &&
    output is Some(output) &&
    cache_read is Some(cache_read) &&
    cache_creation is Some(cache_creation) &&
    (self.source != "codex" || input >= cache_read) else {
    self.report.missing += 1
    return
  }
  let row = {
    session,
    turn,
    model,
    input: if self.source == "codex" {
      input - cache_read
    } else {
      input
    },
    cache_read,
    cache_creation,
    output,
  }
  let key = (self.source, id)
  match self.report.responses.get(key) {
    None => self.report.responses[key] = row
    Some(old) => if old != row { self.report.conflicts.add(key) }
  }
}
