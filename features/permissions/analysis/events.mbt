///|
let rule : @string.Regex = regex("\\[([^\\]]+)\\]")

///|
pub fn Report::read_event(
  self : Report,
  line : StringView,
  since_ms~ : Int64,
) -> Unit {
  guard @records.parse_object(line) is Some(record) else { return }
  guard time_ms(@records.string_field(record, "time")) is Some(stamp) &&
    stamp >= since_ms else {
    return
  }

  let event = @records.string_field(record, "event")
  let counts = match event {
    "PermissionRequest" => self.prompts
    "PermissionDenied" => self.denials
    _ => return
  }

  let cwd = @records.string_field(record, "cwd")
  counts.places.add(
    replace_home(if cwd.is_empty() { "?" } else { cwd }, self.home),
  )

  // A malformed classification must never fall back to raw command or reason.
  let classification = match record.get("classification") {
    None => None
    Some(Object(fields)) => Some(fields)
    Some(_) => Some(Map([]))
  }
  let tool = @records.string_field(record, "tool")
  let (shape, head) = if tool == "Bash" {
    let (shape, head) = match classification {
      Some(fields) =>
        (
          classified_shape(@records.string_field(fields, "shape")),
          classified_head(@records.string_field(fields, "head")),
        )
      None => {
        let command = @records.string_field(record, "command")
        (command_shape(command), @shell.command_head(command))
      }
    }
    (
      if record.get("unsandboxed") is Some(True) {
        shape + " (rerun outside the sandbox)"
      } else {
        shape
      },
      head,
    )
  } else {
    let tool = if tool.is_empty() { "unknown" } else { tool }
    ("tool: \{tool}", "tool: \{tool}")
  }

  counts.shapes.add(shape)

  let head = if event == "PermissionDenied" {
    let cause = match classification {
      Some(fields) => classified_cause(@records.string_field(fields, "cause"))
      None => denial_cause(@records.string_field(record, "reason"))
    }
    self.causes.add(cause)
    "\{cause} | \{head}"
  } else {
    head
  }

  if !counts.sessions.contains(head) {
    counts.sessions[head] = Set([])
  }
  counts.sessions[head].add(@records.string_field(record, "session"))
  counts.commands.add(head)
}

///|
let basename : @string.Regex = regex("^[A-Za-z0-9._\\-]{1,32}$")

///|
let known_heads : Array[String] = [
  "git add", "git branch", "git checkout", "git commit", "git diff", "git fetch",
  "git log", "git merge", "git pull", "git push", "git rebase", "git restore", "git show",
  "git status", "git switch", "git worktree", "gh api", "gh issue", "gh pr", "gh repo",
  "gh run", "bun install", "bun run", "bun test", "npm ci", "npm install", "npm run",
  "npm test", "cargo build", "cargo check", "cargo clippy", "cargo fmt", "cargo run",
  "cargo test", "go build", "go run", "go test", "nix build", "nix develop", "nix run",
  "uv run", "uv sync",
]

///|
fn classified_head(head : String) -> String {
  if basename.execute(head) is Some(_) || known_heads.contains(head) {
    head
  } else {
    "unknown"
  }
}

///|
fn classified_shape(shape : String) -> String {
  match shape {
    "loop"
    | "command substitution"
    | "variable assignment"
    | "compound"
    | "single command" => shape
    _ => "unknown"
  }
}

///|
fn classified_cause(cause : String) -> String {
  match cause {
    "classifier unavailable" => "classifier unavailable (not a settings issue)"
    "no verdict" => "no verdict (not a settings issue)"
    "rule" | "other" => cause
    _ => "unknown"
  }
}

///|
fn denial_cause(reason : String) -> String {
  if reason.is_empty() {
    "unknown"
  } else if reason.has_prefix("Classifier unavailable") {
    "classifier unavailable (not a settings issue)"
  } else if reason.has_prefix("Auto mode could not evaluate") {
    "no verdict (not a settings issue)"
  } else if rule.execute(reason) is Some(m) && m.group(1) is Some(rule) {
    "rule: \{rule}"
  } else {
    "other"
  }
}

///|
fn replace_home(path : String, home : String) -> String {
  if path == home {
    "~"
  } else if path.strip_prefix(home + "/") is Some(rest) {
    "~/\{rest}"
  } else {
    path
  }
}
