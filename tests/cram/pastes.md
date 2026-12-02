# Claude Code の貼り付け

履歴で確認できた貼り付け文だけを除く。本文が一致しない場合、キャッシュが欠けた場合、同じセッションで本文が重複する場合は元の発言を残す。

```mooncram
$ export HOME="$PWD/home"
> cp -R "$TESTDIR/fixtures/pastes/." .
> mv "$HOME/.claude/history.jsonl" valid-history
> printf '[Pasted text #1]\377\n' > "$HOME/.claude/history.jsonl"
> cat valid-history >> "$HOME/.claude/history.jsonl"
> echo '{"paste":"反復|Cached"}' > patterns.json
> main.exe messages --days 18000 --patterns patterns.json --out-dir out | grep -e '^Owner messages:' -e '^  paste:'
Owner messages: 8 in 2 sessions (agent-to-agent messages excluded: 0)
  paste: 2 / 1
```

```mooncram
$ cut -f7 out/*-messages.tsv | LC_ALL=C sort
再送信
再送信
前 反復 後 Cached 文末
前 後 文末
反復だけ
曖昧
欠落
照合不可
```
