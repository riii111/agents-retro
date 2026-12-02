# messages

`messages` が会話ログから成果物と標準出力を作るまでを、匿名の小さな合成ログで確認する。
`--days` は十分に大きくして、固定した記録日時がすべて期間に入るようにする。

## 準備

```mooncram
$ export HOME="$PWD/home"
> cp -R "$TESTDIR/fixtures/messages/." .
> today=$(date +%Y-%m-%d)
> touch "out/$today-unmatched-02.tsv"
```

## 標準出力

前回の集計は、同じ日の `metrics.json` を除いて日付が最も新しいものを使う。
期間を記録していない前回の集計とは、件数を比べない。

```mooncram
$ main.exe messages --days 18000 --patterns patterns.json --out-dir out
Owner messages: 8 in 5 sessions (agent-to-agent messages excluded: 1)
  claude/main: 5
  claude/worker: 1
  codex/user: 1
  codex/worker: 1

Patterns (messages / sessions)  vs 2000-01-08: not compared (that run covered a different or unknown period)
  review: 2 / 2
  fix: 3 / 3

Unmatched by any pattern: 3

Examples: out/????-??-??-examples.tsv (glob)
Unmatched: out/????-??-??-unmatched-01.tsv (glob)
Messages (full text, line number = id): out/????-??-??-messages.tsv (glob)
```

## 成果物

同じ日の古い未一致ファイルは消え、別の日のファイルは残る。

```mooncram
$ ls out
2000-01-01-metrics.json
2000-01-01-unmatched-01.tsv
2000-01-08-metrics.json
????-??-??-examples.tsv (glob)
????-??-??-messages.tsv (glob)
????-??-??-metrics.json (glob)
????-??-??-unmatched-01.tsv (glob)
```

全文は1行に整形される。
重複した記録と、サイドチェーン・メタ情報・注入文・期間前の記録は含まれない。
複製された記録の所属セッションは読み込み順で決まるため、セッション列は除く。

```mooncram
$ cut -f1-4,6- "out/$today-messages.tsv"
1\t2026-10-20T01:00\tclaude\tmain\t/Users/me/work/app\tレビューをお願いします (escaped)
2\t2026-10-20T02:00\tclaude\tmain\t/Users/me/work/app\tfix the typed bug please second part (escaped)
3\t2026-10-20T03:00\tclaude\tmain\t/Users/me/work/app\tところで今日の天気は (escaped)
4\t2026-10-20T04:01\tcodex\tuser\t/Users/me/work/cx\treview the diff (escaped)
5\t2026-10-20T04:30\tclaude\tmain\t/Users/me/work/app\tfix: フォーク後の追記 (escaped)
6\t2026-10-20T05:00\tclaude\tworker\t/Users/me/.codex/worktrees/ab12/app\tfix: ワーカーの修正 (escaped)
7\t2026-10-20T06:00\tclaude\tmain\t/Users/me/work/app\tああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああ😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀 (escaped)
8\t2026-10-20T07:02\tcodex\tworker\t/Users/me/.codex/worktrees/cd34/cx\t調整してください (escaped)
```

例は、パターンごとに異なるセッションから最大3件を取る。

```mooncram
$ cat "out/$today-examples.tsv"
review\t1\tmain-1\tレビューをお願いします (escaped)
review\t4\t0123abcd-0123-4567-89ab-0123456789ab\treview the diff (escaped)
fix\t2\tmain-1\tfix the typed bug please second part (escaped)
fix\t5\tmain-1-fork\tfix: フォーク後の追記 (escaped)
fix\t6\twork-1\tfix: ワーカーの修正 (escaped)
```

長い発言は先頭140字と末尾60字に省略され、サロゲートペアは分割されない。

```mooncram
$ cat "out/$today-unmatched-01.tsv"
3\tところで今日の天気は (escaped)
7\tああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああ …[250字]… 😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀 (escaped)
8\t調整してください (escaped)
```

```mooncram
$ cat "out/$today-metrics.json"
{
 "since": "\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.\d{6}\+00:00", (re)
 "messages": 8,
 "sessions": 5,
 "delegated": 1,
 "by_role": {
  "claude/main": 5,
  "claude/worker": 1,
  "codex/user": 1,
  "codex/worker": 1
 },
 "unmatched": 3,
 "patterns": {
  "review": {
   "messages": 2,
   "sessions": 2
  },
  "fix": {
   "messages": 3,
   "sessions": 3
  }
 },
 "period": {
  "basis": "UTC",
  "week_start": "Monday",
  "days": 18000,
  "until": "\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d(\.\d{6})?\+00:00" (re)
 }
} (no-eol)
```

## 再実行

同じ日に再実行しても、前回の集計は変わらない。

```mooncram
$ main.exe messages --days 18000 --patterns patterns.json --out-dir out | grep ' vs '
Patterns (messages / sessions)  vs 2000-01-08: not compared (that run covered a different or unknown period)
```

## 該当なし

期間内の発言がない場合は、空の成果物を書く。

```mooncram
$ main.exe messages --days 0 --patterns patterns.json --out-dir empty
Owner messages: 0 in 0 sessions (agent-to-agent messages excluded: 0)

Patterns (messages / sessions)
  review: 0 / 0
  fix: 0 / 0

Unmatched by any pattern: 0

Examples: empty/????-??-??-examples.tsv (glob)
Messages (full text, line number = id): empty/????-??-??-messages.tsv (glob)
```

```mooncram
$ ls empty
????-??-??-examples.tsv (glob)
????-??-??-messages.tsv (glob)
????-??-??-metrics.json (glob)
```

```mooncram
$ test -s "empty/$today-messages.tsv" || echo empty
empty
```

## 不正なパターン

```mooncram
$ echo '[]' > bad.json
> main.exe messages --patterns bad.json --out-dir bad-out 2>/dev/null
[1]
```

## 週別・アプリ別と候補

`--by-week` は期間と時刻の基準を表示し、UTC の月曜 00:00 で区切った週ごとにアプリ別の件数を出す。
`--candidates` の候補は正式パターンと別に数え、前回の集計に同じ候補があれば新規として扱わない。
前回の集計と期間が同じときだけ、件数を比べる。
空の週は `grep` で除く。

```mooncram
$ main.exe messages --days 18000 --by-week --patterns patterns.json --candidates candidates.json --out-dir out-period | grep -v ' 0 sessions'
Owner messages: 8 in 5 sessions (agent-to-agent messages excluded: 1)
  claude/main: 5
  claude/worker: 1
  codex/user: 1
  codex/worker: 1
Period: last 18000 days until \d{4}-\d\d-\d\dT\d\d:\d\d:\d\d(\.\d{6})?\+00:00 \(UTC; weeks start Monday 00:00\) (re)

Patterns (messages / sessions, 5 sessions in period)  vs 2000-01-15
  review: 2 / 2  (was 1 / 1)
  fix: 3 / 3

Candidates (messages / sessions; not part of the patterns)
  weather: 1 / 1  (tracked since 2000-01-01, was 0 / 0; 1 messages outside the patterns)
  typed: 1 / 1  (new; 0 messages outside the patterns)
  absent: 0 / 0  (new; 0 messages outside the patterns)

Unmatched by any pattern: 3

By app, whole period (messages / sessions per pattern)
  claude: 6 messages in 3 sessions
    review: 1 / 1
    fix: 3 / 3
  codex: 2 messages in 2 sessions
    review: 1 / 1

Weekly by app (messages / sessions per pattern)
2026-10-19 to 2026-10-25: 5 sessions
  claude: 6 messages in 3 sessions
    review: 1 / 1
    fix: 3 / 3
  codex: 2 messages in 2 sessions
    review: 1 / 1

Examples: out-period/????-??-??-examples.tsv (glob)
Unmatched: out-period/????-??-??-unmatched-01.tsv (glob)
Messages (full text, line number = id): out-period/????-??-??-messages.tsv (glob)
```

候補は正式パターンの件数と未一致の数を変えない。

```mooncram
$ grep unmatched "out-period/$today-metrics.json"
 "unmatched": 3,
```

期間と候補は `metrics.json` に残り、次回の比較に使う。

```mooncram
$ grep -A5 '"period"' "out-period/$today-metrics.json"
 "period": {
  "basis": "UTC",
  "week_start": "Monday",
  "days": 18000,
  "until": "\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d(\.\d{6})?\+00:00" (re)
 },
```

```mooncram
$ grep -A5 '"weather"' "out-period/$today-metrics.json"
  "weather": {
   "messages": 1,
   "sessions": 1,
   "outside_patterns": 1,
   "first_seen": "2000-01-01"
  },
```

期間を記録していない前回の集計とは、件数を比べない。

```mooncram
$ mkdir out-legacy && cp out/2000-01-08-metrics.json out-legacy/
> main.exe messages --days 18000 --by-week --patterns patterns.json --out-dir out-legacy | grep -e ' vs ' -e 'was '
Patterns (messages / sessions, 5 sessions in period)  vs 2000-01-08: not compared (that run covered a different or unknown period)
```

期間が違う前回の集計とも比べない。

```mooncram
$ main.exe messages --days 0 --by-week --patterns patterns.json --out-dir out-period | grep -e ' vs ' -e 'was '
Patterns (messages / sessions, 0 sessions in period)  vs 2000-01-15: not compared (that run covered a different or unknown period)
```

## 通常の実行での比較

`--by-week` がなくても、同じ日数の前回とだけ件数を比べる。

```mooncram
$ mkdir out-plain && cp out-period/2000-01-15-metrics.json out-plain/
> main.exe messages --days 18000 --patterns patterns.json --out-dir out-plain | grep -e ' vs ' -e 'was '
Patterns (messages / sessions)  vs 2000-01-15
  review: 2 / 2  (was 1 / 1)
```

```mooncram
$ rm out-plain/$today-*
> main.exe messages --days 7 --patterns patterns.json --out-dir out-plain | grep -e ' vs ' -e 'was '
Patterns (messages / sessions)  vs 2000-01-15: not compared (that run covered a different or unknown period)
```

## 常設の候補ファイル

`--out-dir` に置いた候補は毎回集計し、明示したファイルを優先する。

```mooncram
$ mkdir auto-candidates
> cp candidates.json auto-candidates/
> main.exe messages --days 18000 --patterns patterns.json --out-dir auto-candidates | grep '^  weather:'
  weather: 1 / 1  (new; 1 messages outside the patterns)
```

```mooncram
$ echo '{"replacement":"absent"}' > override.json
> main.exe messages --days 18000 --patterns patterns.json --out-dir auto-candidates --candidates override.json | grep -E '^  (replacement|weather):'
  replacement: 0 / 0  (new; 0 messages outside the patterns)
```
