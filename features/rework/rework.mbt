///|
pub fn command() -> @argparse.Command {
  @argparse.Command(
    "agent-rework",
    about="Summarize agent rework incidents separately from owner messages",
    options=[
      OptionArg(
        "input",
        long="input",
        required=true,
        about="Agent incident JSONL file",
      ),
      OptionArg("days", long="days", default_values=["7"]),
    ],
  )
}

///|
pub async fn run(matches : @argparse.Matches, now_ms : Int64) -> Unit {
  let days = @string.parse_int64(matches.values["days"][0])
  let text = @utf8.decode(@fs.read_file(matches.values["input"][0]).binary())
  println(@report.report(text, now_ms~, days~).stringify())
}
