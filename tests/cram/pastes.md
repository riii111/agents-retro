# Claude Code の貼り付け

履歴で確認できた貼り付け文だけを除く。本文が一致しない場合、キャッシュが欠けた場合、同じセッションで本文が重複する場合は元の発言を残す。

```mooncram
$ export HOME="$PWD/home"
> cp -R "$TESTDIR/fixtures/pastes/." .
> echo '{"paste":"反復|Cached"}' > patterns.json
> main.exe messages --days 18000 --patterns patterns.json --out-dir out | grep -e '^Owner messages:' -e '^  paste:'
Owner messages: 7 in 2 sessions (agent-to-agent messages excluded: 0)
  paste: 1 / 1
```

```mooncram
$ cut -f7 out/*-messages.tsv
前 後 文末
照合不可
再送信
再送信
欠落
曖昧
反復だけ
```
