///|
fn row(
  case_id : String,
  incident_id : String,
  at : String,
  status : String,
) -> String {
  let data : Json = {
    "case_id": Json(case_id),
    "incident_id": Json(incident_id),
    "at": Json(at),
    "cause": "insufficient evidence",
    "action": "repeat the check",
    "status": Json(status),
    "evidence": "run:example",
  }
  data.stringify()
}

///|
test "keeps one latest observation per incident and counts reopening" {
  let resolved_before = row("ci", "one", "1969-12-31T23:59:59Z", "resolved")
  let reopened = row("ci", "one", "1970-01-01T00:00:00Z", "unresolved")
  let resolved = row("ci", "one", "1970-01-02T00:00:00Z", "resolved")
  let other_case = row("otel", "one", "1970-01-08T00:00:00Z", "unresolved")
  let future = row("ci", "one", "1970-01-08T00:00:01Z", "unresolved")
  let outside = row("ci", "other", "1969-12-31T23:59:59Z", "unresolved")
  let input = [
    resolved, other_case, outside, resolved_before, reopened, future, reopened,
  ].join("\n")
  let report = @analysis.report(input, now_ms=604_800_000L, days=7L)
  let expected = "{\"schema_version\":1,\"period\":{\"since\":\"1970-01-01T00:00:00Z\",\"until\":\"1970-01-08T00:00:00Z\"},\"resolved\":1,\"unresolved\":1,\"reopened\":1,\"incidents\":[\{resolved},\{other_case}]}"
  assert_eq(report.stringify(), expected)
}

///|
test "rejects same-timestamp conflicts instead of guessing which state is current" {
  let resolved = row("ci", "one", "1970-01-02T00:00:00Z", "resolved")
  let conflicting = row("ci", "one", "1970-01-02T00:00:00Z", "unresolved")
  try
    @analysis.report(
      "\{resolved}\n\{conflicting}",
      now_ms=604_800_000L,
      days=7L,
    )
  catch {
    _ => ()
  } noraise {
    _ => fail("conflicting observations were accepted")
  }
}

///|
test "rejects invalid calendar dates" {
  let input = row("ci", "one", "1970-02-30T00:00:00Z", "unresolved")
  try @analysis.report(input, now_ms=604_800_000L, days=7L) catch {
    _ => ()
  } noraise {
    _ => fail("invalid calendar date was accepted")
  }
}
