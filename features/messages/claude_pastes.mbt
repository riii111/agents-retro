///|
let paste_marker : @string.Regex = re"\[Pasted text #([0-9]+)(?: \+[0-9]+ lines?)?\]"

///|
let cache_hash : @string.Regex = re"^[0-9a-f]{16}$"

///|
/// Claude history can retain the paste placeholders that the transcript expanded.
/// Read one history entry at a time, resolving cache files only for active sessions.
async fn strip_claude_pastes(
  root : String,
  sessions : Set[String],
  rows : Array[@analysis.RawMessage],
  since_ms : Int64,
) -> Unit {
  let history = @fs.open("\{root}/history.jsonl", mode=ReadOnly)
  defer history.close()
  let mut index : @analysis.ClaudePasteIndex? = None
  while (history.read_until("\n") catch { _ => None }) is Some(line) {
    guard line.contains("[Pasted text #") || line.contains("\\u") else {
      continue
    }
    guard @records.parse_object(line) is Some(entry) &&
      @records.int_field(entry, "timestamp") >= since_ms else {
      continue
    }
    let session = @records.string_field(entry, "sessionId")
    guard sessions.contains(session) &&
      entry.get("pastedContents") is Some(Object(pastes)) else {
      continue
    }
    let display = @records.string_field(entry, "display")
    if resolve_pastes(root, display, pastes) is Some((expanded, typed)) {
      let turns = match index {
        Some(turns) => turns
        None => {
          let turns = @analysis.ClaudePasteIndex::new(rows)
          index = Some(turns)
          turns
        }
      }
      turns.record(session, expanded, typed)
    }
  }
  if index is Some(turns) {
    turns.apply_to(rows)
  }
}

///|
async fn resolve_pastes(
  root : String,
  display : String,
  pastes : Map[String, Json],
) -> (String, String)? {
  let expanded = StringBuilder()
  let typed = StringBuilder()
  let mut end = 0
  for m in paste_marker.find(display) {
    guard m.group(1) is Some(id) &&
      pastes.get(id.to_owned()) is Some(Object(paste)) &&
      paste.get("type") is Some(String("text")) else {
      return None
    }
    let content = match paste.get("content") {
      Some(String(text)) => text
      _ => {
        let hash = @records.string_field(paste, "contentHash")
        guard hash.length() == 16 && cache_hash.execute(hash) is Some(_) else {
          return None
        }
        let path = "\{root}/paste-cache/\{hash}.txt"
        guard (@fs.kind(path, follow_symlink=false) catch { _ => return None })
          is Regular else {
          return None
        }
        @utf8.decode(@fs.read_file(path).binary()) catch {
          _ => return None
        }
      }
    }
    let before = display[end:m.before().length()]
    expanded.write_stringview(before)
    expanded.write_string(content)
    typed.write_stringview(before)
    typed.write_char(' ')
    end = m.before().length() + m.content().length()
  }
  guard end > 0 else { return None }
  expanded.write_stringview(display[end:])
  typed.write_stringview(display[end:])
  Some((expanded.to_string(), typed.to_string()))
}
