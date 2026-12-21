///|
pub fn Report::new(input : String, since~ : String) -> Report raise {
  guard @json.parse(input) is Object(root) else {
    fail("input must be a JSON object")
  }
  let parents : Map[String, String] = Map([])
  match root.get("parents") {
    None => ()
    Some(Array(items)) =>
      for item in items {
        guard item is Object(row) else {
          fail("parent mapping must be an object")
        }
        let manager = required_string(row, "manager")
        let parent = required_string(row, "parent")
        ignore(required_string(row, "evidence"))
        guard !parents.contains(manager) else {
          fail("duplicate manager mapping")
        }
        parents[manager] = parent
      }
    _ => fail("parents must be an array")
  }
  let assignments : Array[Assignment] = []
  match root.get("assignments") {
    None => ()
    Some(Array(items)) =>
      for item in items {
        guard item is Object(row) else { fail("assignment must be an object") }
        let source = required_string(row, "source")
        guard source == "claude" || source == "codex" else {
          fail("invalid source")
        }
        let session = required_string(row, "session")
        let turn = optional_string(row, "turn")
        ignore(required_string(row, "evidence"))
        if source == "claude" && !turn.is_empty() {
          fail("Claude turns are not supported")
        }
        let cost = match row.get("cost") {
          None | Some(Null) => Json::null()
          Some(Object(cost)) => {
            let kind = required_string(cost, "kind")
            guard kind == "actual" || kind == "estimate" else {
              fail("invalid cost kind")
            }
            let cost_id = required_string(cost, "id")
            for old in assignments {
              if old.cost is Object(existing) &&
                string_value(existing, "id") == cost_id {
                fail("duplicate cost id")
              }
            }
            ignore(required_string(cost, "currency"))
            ignore(required_string(cost, "evidence"))
            guard cost.get("amount_micros") is Some(Number(n, ..)) &&
              n >= 0.0 &&
              n <= 9_000_000_000_000.0 &&
              n == n.round() else {
              fail("amount_micros must be a non-negative integer")
            }
            Json::object(cost)
          }
          _ => fail("cost must be an object or null")
        }
        let assignment = {
          source,
          session,
          turn,
          parent: required_string(row, "parent"),
          phase: required_string(row, "phase"),
          attempt: required_string(row, "attempt"),
          outcome: required_string(row, "outcome"),
          cost,
        }
        guard ["implementation", "ci_fix", "verification", "review", "unknown"].contains(
          assignment.phase,
        ) else {
          fail("invalid phase")
        }
        guard ["success", "failure", "interrupted", "unknown"].contains(
          assignment.outcome,
        ) else {
          fail("invalid outcome")
        }
        for old in assignments {
          if old.source == source &&
            old.session == session &&
            (old.turn.is_empty() || turn.is_empty() || old.turn == turn) {
            fail("overlapping assignments")
          }
        }
        assignments.push(assignment)
      }
    _ => fail("assignments must be an array")
  }
  {
    since,
    assignments,
    parents,
    owners: Map([]),
    responses: Map([]),
    conflicts: Set([]),
    missing: 0,
  }
}

///|
pub fn Report::read_crew(self : Report, input : String, kind~ : String) -> Unit {
  guard @records.parse_object(input) is Some(root) else { return }
  let (session, detail, phase) = if kind == "launch" {
    (string_value(root, "threadId"), root.get("request"), "")
  } else {
    (string_value(root, "reviewer"), root.get("candidate"), "")
  }
  guard !session.is_empty() &&
    detail is Some(Object(detail)) &&
    detail.get("documentRefs") is Some(Array(refs)) &&
    refs.get(0) is Some(String(manager)) &&
    !manager.is_empty() else {
    return
  }
  self.owners.get_or_init(session, () => Set([])).add({ manager, phase, })
}
