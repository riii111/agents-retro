///|
/// Identify a turn by its exact session and prompt. A repeated prompt in a
/// session may have been pasted once and typed another time.
pub struct ClaudePasteIndex {
  priv prompts : Map[(String, String), String?]
  priv confirmed : Map[(String, String), String?]
}

///|
pub fn ClaudePasteIndex::new(rows : Array[RawMessage]) -> ClaudePasteIndex {
  let prompts = Map([])
  for row in rows {
    let key = (row.session, row.raw)
    match prompts.get(key) {
      None => prompts[key] = Some(row.ts)
      Some(Some(ts)) if ts != row.ts => prompts[key] = None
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
  guard self.prompts.get((session, expanded)) is Some(Some(ts)) else { return }
  let turn = (ts, expanded)
  match self.confirmed.get(turn) {
    None => self.confirmed[turn] = Some(typed)
    Some(Some(other)) if other != typed => self.confirmed[turn] = None
    _ => ()
  }
}

///|
/// A fork may contain an exact copy of the same timestamped turn.
pub fn ClaudePasteIndex::apply_to(
  self : ClaudePasteIndex,
  rows : Array[RawMessage],
) -> Unit {
  for i, row in rows {
    if self.confirmed.get((row.ts, row.raw)) is Some(Some(raw)) {
      rows[i] = { ..row, raw, }
    }
  }
}
