///|
priv struct Observation {
  case_id : String
  incident_id : String
  at : String
  cause : String
  action : String
  status : Status
  evidence : String
} derive(Eq, ToJson)

///|
priv enum Status {
  Resolved
  Unresolved
} derive(Eq)

///|
impl ToJson for Status with fn to_json(self) {
  Json::string(
    match self {
      Resolved => "resolved"
      Unresolved => "unresolved"
    },
  )
}

///|
priv suberror InvalidInput {
  InvalidRow(Int32, String)
  InvalidDays
}

///|
/// Reduce the explicitly supplied incident history. The owner-message metrics do not use this input.
pub fn report(input : String, now_ms~ : Int64, days~ : Int64) -> Json raise {
  guard days >= 1L && days <= 36_500L else { raise InvalidDays }
  let since = "\{@clock.utc_timestamp(now_ms - days * 86_400_000L)}Z"
  let until = "\{@clock.utc_timestamp(now_ms)}Z"
  let rows : Array[(Observation, Int32)] = []
  for i, line in input.split("\n") {
    if line.trim().length() == 0 {
      continue
    }
    let row = parse_row(line.to_owned(), i + 1)
    if row.at.lexical_compare(until) <= 0 {
      rows.push((row, i + 1))
    }
  }
  rows.sort_by((a, b) => a.0.at.lexical_compare(b.0.at))
  let latest : Map[(String, String), Observation] = Map([])
  let reopened : Map[(String, String), Bool] = Map([])
  for entry in rows {
    let (row, line) = entry
    let key = (row.case_id, row.incident_id)
    match latest.get(key) {
      Some(previous) if previous.at == row.at =>
        if previous != row {
          raise InvalidRow(
            line, "conflicting observations for the same case, incident and timestamp",
          )
        }
      Some(previous) =>
        if previous.status == Resolved &&
          row.status == Unresolved &&
          row.at.lexical_compare(since) >= 0 {
          reopened[key] = true
        }
      None => ()
    }
    latest[key] = row
  }

  let incidents : Array[Observation] = latest
    .values()
    .filter(row => row.at.lexical_compare(since) >= 0)
    .collect()
  incidents.sort_by((a, b) => {
    let case_order = a.case_id.lexical_compare(b.case_id)
    if case_order == 0 {
      a.incident_id.lexical_compare(b.incident_id)
    } else {
      case_order
    }
  })
  let resolved = incidents.iter().filter(row => row.status == Resolved).count()
  {
    "schema_version": 1,
    "period": { "since": Json(since), "until": Json(until) },
    "resolved": Json(resolved),
    "unresolved": Json(incidents.length() - resolved),
    "reopened": Json(reopened.length()),
    "incidents": Json::array(incidents.map(ToJson::to_json)),
  }
}

///|
fn parse_row(text : String, line : Int32) -> Observation raise {
  let data = @json.parse(text) catch {
    _ => raise InvalidRow(line, "expected a JSON object")
  }
  let id = field(data, line, "case_id")
  let incident = field(data, line, "incident_id")
  let at = field(data, line, "at")
  guard canonical_timestamp(at) else {
    raise InvalidRow(
      line, "at must be a UTC timestamp in YYYY-MM-DDTHH:MM:SSZ form",
    )
  }
  let status = match field(data, line, "status") {
    "resolved" => Resolved
    "unresolved" => Unresolved
    _ => raise InvalidRow(line, "status must be resolved or unresolved")
  }
  {
    case_id: id,
    incident_id: incident,
    at,
    cause: field(data, line, "cause"),
    action: field(data, line, "action"),
    status,
    evidence: field(data, line, "evidence"),
  }
}

///|
fn field(data : Json, line : Int32, name : String) -> String raise {
  guard data is Object(fields) &&
    fields.get(name) is Some(String(value)) &&
    value.trim().length() != 0 else {
    raise InvalidRow(line, "expected a non-empty string field: \{name}")
  }
  value
}

///|
fn canonical_timestamp(value : String) -> Bool {
  guard value.length() == 20 &&
    value[10] == 'T' &&
    value[13] == ':' &&
    value[16] == ':' &&
    value[19] == 'Z' else {
    return false
  }
  for i in [0, 1, 2, 3, 5, 6, 8, 9, 11, 12, 14, 15, 17, 18] {
    if value[i] < '0' || value[i] > '9' {
      return false
    }
  }
  guard @clock.days_from_date(value) is Some(day) &&
    @clock.date_from_days(day) == value[:10].to_owned() else {
    return false
  }
  value[11:13].to_owned().lexical_compare("24") < 0 &&
  value[14:16].to_owned().lexical_compare("60") < 0 &&
  value[17:19].to_owned().lexical_compare("60") < 0
}
