///|
fn value_or_null(s : String) -> Json {
  if s.is_empty() {
    Json::null()
  } else {
    Json::string(s)
  }
}

///|
fn number(n : Int64) -> Json {
  Json::number(n.to_double())
}

///|
fn add_tokens(total : Int64, value : Int64) -> Int64 raise {
  guard total <= 9_007_199_254_740_991L - value else {
    fail("token subtotal too large for exact JSON output")
  }
  total + value
}

///|
pub fn Report::to_json(self : Report, days~ : Int64) -> Json raise {
  for assignment in self.assignments {
    if assignment.source == "codex" &&
      self.owners.get(assignment.session) is Some(owners) {
      for owner in owners {
        if self.parents.get(owner) is Some(parent) &&
          parent != assignment.parent {
          fail("assignment conflicts with crew parent mapping")
        }
      }
    }
  }
  let totals : Map[Group, Total] = Map([])
  for key, row in self.responses {
    if self.conflicts.contains(key) {
      continue
    }
    let mut parent = ""
    let mut manager = ""
    let mut phase = ""
    let mut attempt = ""
    let mut outcome = ""
    let mut assigned = false
    for assignment in self.assignments {
      if assignment.source == key.0 &&
        assignment.session == row.session &&
        (assignment.turn.is_empty() || assignment.turn == row.turn) {
        parent = assignment.parent
        phase = assignment.phase
        attempt = assignment.attempt
        outcome = assignment.outcome
        assigned = true
      }
    }
    if key.0 == "codex" &&
      self.owners.get(row.session) is Some(owners) &&
      owners.length() == 1 {
      for owner in owners {
        manager = owner
        if !assigned {
          parent = self.parents.get(manager).unwrap_or("")
        }
      }
    }
    let group = { parent, manager, phase, attempt, outcome, model: row.model, }
    let total = totals.get_or_init(group, () => {
      responses: 0L,
      input: 0L,
      cache_read: 0L,
      cache_creation: 0L,
      output: 0L,
    })
    total.responses = add_tokens(total.responses, 1L)
    total.input = add_tokens(total.input, row.input)
    total.cache_read = add_tokens(total.cache_read, row.cache_read)
    total.cache_creation = add_tokens(total.cache_creation, row.cache_creation)
    total.output = add_tokens(total.output, row.output)
  }
  let groups : Array[(Group, Total)] = totals.iter().collect()
  groups.sort_by((a, b) => {
    let x = a.0
    let y = b.0
    let mut cmp = x.parent.lexical_compare(y.parent)
    if cmp == 0 {
      cmp = x.manager.lexical_compare(y.manager)
    }
    if cmp == 0 {
      cmp = x.phase.lexical_compare(y.phase)
    }
    if cmp == 0 {
      cmp = x.attempt.lexical_compare(y.attempt)
    }
    if cmp == 0 {
      cmp = x.outcome.lexical_compare(y.outcome)
    }
    if cmp == 0 {
      cmp = x.model.lexical_compare(y.model)
    }
    cmp
  })
  let costs : Array[Json] = []
  let cost_totals : Map[CostGroup, Int64] = Map([])
  let mut unknown_costs = 0
  for assignment in self.assignments {
    if assignment.cost is Null {
      unknown_costs += 1
    } else {
      guard assignment.cost is Object(cost) &&
        nonnegative(cost, "amount_micros") is Some(amount) else {
        fail("invalid cost")
      }
      let group = {
        parent: assignment.parent,
        currency: string_value(cost, "currency"),
        kind: string_value(cost, "kind"),
      }
      let previous = cost_totals.get(group).unwrap_or(0L)
      guard previous <= 9_000_000_000_000L - amount else {
        fail("cost subtotal too large")
      }
      cost_totals[group] = previous + amount
    }
    costs.push({
      "parent": Json::string(assignment.parent),
      "phase": Json::string(assignment.phase),
      "attempt": Json::string(assignment.attempt),
      "outcome": Json::string(assignment.outcome),
      "source": Json::string(assignment.source),
      "session": Json::string(assignment.session),
      "turn": value_or_null(assignment.turn),
      "cost": assignment.cost,
    })
  }
  let cost_groups : Array[(CostGroup, Int64)] = cost_totals.iter().collect()
  cost_groups.sort_by((a, b) => {
    let mut cmp = a.0.parent.lexical_compare(b.0.parent)
    if cmp == 0 {
      cmp = a.0.currency.lexical_compare(b.0.currency)
    }
    if cmp == 0 {
      cmp = a.0.kind.lexical_compare(b.0.kind)
    }
    cmp
  })
  {
    "days": number(days),
    "cost_scope": "supplied assignments, not filtered by report period",
    "cost_completeness": "unknown",
    "unknown_cost_assignments": Json(unknown_costs),
    "missing_usage_records": Json(self.missing),
    "conflicting_responses": Json(self.conflicts.length()),
    "cost_subtotals": Json::array(
      cost_groups.map(pair => {
        "parent": Json::string(pair.0.parent),
        "currency": Json::string(pair.0.currency),
        "kind": Json::string(pair.0.kind),
        "amount_micros": number(pair.1),
      }),
    ),
    "costs": Json::array(costs),
    "usage": Json::array(
      groups.map(pair => {
        let g = pair.0
        let t = pair.1
        {
          "parent": value_or_null(g.parent),
          "manager": value_or_null(g.manager),
          "phase": value_or_null(g.phase),
          "attempt": value_or_null(g.attempt),
          "outcome": value_or_null(g.outcome),
          "model": value_or_null(g.model),
          "responses": number(t.responses),
          "input": number(t.input),
          "cache_read": number(t.cache_read),
          "cache_creation": number(t.cache_creation),
          "output": number(t.output),
        }
      }),
    ),
  }
}
