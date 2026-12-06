# Owner conversation review: input boundary

This is a synthetic, private exercise. The CLI supplies owner rows, **not**
role assignments, causes or judgements. It must preserve both voluntary and
necessary messages. The skill's behavioral test uses these same outputs:
[case evidence and evaluation](../skills/owner-conversations.md).

```mooncram
$ export HOME="$PWD/home"
> p="$HOME/.claude/projects"
> mkdir -p "$p/-demo-codex-worktrees-x" "$p/-demo"
> cp "$TESTDIR/fixtures/owner-conversations/worker.jsonl" "$p/-demo-codex-worktrees-x/"
> cp "$TESTDIR/fixtures/owner-conversations/primary.jsonl" "$TESTDIR/fixtures/owner-conversations/other.jsonl" "$p/-demo/"
> printf '{}\n' > patterns.json
> main.exe messages --days 18000 --patterns patterns.json --out-dir out > result.txt
> head -n 1 result.txt
Owner messages: 6 in 3 sessions (agent-to-agent messages excluded: 0)
```

```mooncram
$ cut -f1,4,5,7 out/*-messages.tsv
1\tworker\tworker\tI had to relay your blocked result to the parent myself. (escaped)
2\tworker\tworker\tPurely out of curiosity: how does the cache work? (escaped)
3\tmain\tprimary\tEither index is fine. You already own the choice; please benchmark them. (escaped)
4\tmain\tprimary\tPrioritize privacy over spend; that trade-off is mine. (escaped)
5\tmain\tprimary\tThe skew finding changed which dataset I approved for the trial. (escaped)
6\tmain\tother\tCould you try again? (escaped)
```
