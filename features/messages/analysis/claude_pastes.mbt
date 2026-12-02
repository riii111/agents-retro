///|
priv enum ClaudeTurnId {
  ByUuid(String, String)
  BySessionTime(String, String)
} derive(Eq, Hash)

///|
fn claude_turn_id(row : RawMessage) -> ClaudeTurnId {
  if row.claude_uuid.is_empty() {
    BySessionTime(row.session, row.ts)
  } else {
    ByUuid(row.claude_uuid, row.ts)
  }
}

///|
/// Identify a turn by its exact session and prompt. A repeated prompt in a
/// session may have been pasted once and typed another time.
pub struct ClaudePasteIndex {
  priv prompts : Map[(String, String), ClaudeTurnId?]
  priv confirmed : Map[(ClaudeTurnId, String), String?]
}

///|
pub fn ClaudePasteIndex::new(rows : Array[RawMessage]) -> ClaudePasteIndex {
  let prompts = Map([])
  for row in rows {
    let key = (row.session, row.raw)
    let turn = claude_turn_id(row)
    match prompts.get(key) {
      None => prompts[key] = Some(turn)
      Some(Some(other)) if other != turn => prompts[key] = None
      _ => ()
    }
  }
  { prompts, confirmed: {}, }
}

///|
pub fn ClaudePasteIndex::record(
  self : ClaudePasteIndex,
  session : String,
  expanded : String,
  typed : String,
) -> Unit {
  guard self.prompts.get((session, expanded)) is Some(Some(id)) else { return }
  let turn = (id, expanded)
  match self.confirmed.get(turn) {
    None => self.confirmed[turn] = Some(typed)
    Some(Some(other)) if other != typed => self.confirmed[turn] = None
    _ => ()
  }
}

///|
/// Share a match with a fork only when it has the same message UUID.
pub fn ClaudePasteIndex::apply_to(
  self : ClaudePasteIndex,
  rows : Array[RawMessage],
) -> Unit {
  for i, row in rows {
    if self.confirmed.get((claude_turn_id(row), row.raw)) is Some(Some(raw)) {
      rows[i] = { ..row, raw, }
    }
  }
}
