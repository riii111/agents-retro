///|
pub fn command(home : String) -> @argparse.Command {
  @argparse.Command(
    "task-cost",
    about="Summarize recorded usage and attributed costs by task",
    options=[
      @options.days(),
      @options.projects(home),
      @options.sessions(home),
      @argparse.OptionArg("input", long="input", default_values=[""]),
      @argparse.OptionArg("crew", long="crew", default_values=[
        "\{home}/.local/state/harnexus-crew",
      ]),
    ],
  )
}

///|
pub async fn run(matches : @argparse.Matches, now_ms : Int64) -> Unit {
  println(report(matches, now_ms))
}

///|
async fn report(matches : @argparse.Matches, now_ms : Int64) -> String {
  let days = @string.parse_int64(matches.values["days"][0])
  guard days >= 0L && days <= 36500L else { fail("invalid --days") }
  let since_ms = now_ms - days * 86_400_000L
  let since = @clock.utc_millis_timestamp(since_ms)
  let input = matches.values["input"][0]
  let manifest = if input.is_empty() {
    "{}"
  } else {
    @utf8.decode(@fs.read_file(input).binary())
  }
  let report = @analysis.Report::new(manifest, since~)
  let crew = matches.values["crew"][0]
  for kind in ["launch", "review"] {
    let root = "\{crew}/\{kind}"
    if @fs.exists(root) && @fs.kind(root, follow_symlink=true) is Directory {
      for entry in @fs.readdir(root, include_hidden=true) {
        let path = "\{root}/\{entry}/state.json"
        if @fs.exists(path) && @fs.kind(path, follow_symlink=true) is Regular {
          report.read_crew(@utf8.decode(@fs.read_file(path).binary()), kind~)
        }
      }
    }
  }
  let claude = @logfiles.jsonl_files(matches.values["projects"][0], since_ms)
  let codex = @logfiles.jsonl_files(matches.values["sessions"][0], since_ms)
  for path in claude {
    let log = report.claude_log(session=@logfiles.stem(path))
    @logfiles.each_candidate(path, @analysis.claude_candidate, line => {
      log.read_line(line)
    })
  }
  for path in codex {
    let log = report.codex_log(session=@logfiles.stem(path))
    @logfiles.each_candidate(path, @analysis.codex_candidate, line => {
      log.read_line(line)
    })
  }
  report.to_json(days~).stringify()
}
