# How to train a new net (easy version)

Do the steps in order. Run every command from the chess folder:

```bash
cd ~/Documents/repos/chess_game
```

**Only run one heavy thing at a time:** making data, training, or testing.

---

## Step 1: Make more data

```bash
tools/nnue/bg.sh start 4      # start (use a bigger number if you are away from the PC)
tools/nnue/bg.sh status       # how many positions you have so far
```

It adds **new files** to `~/chess-data-bg`. Your old files stay as they are.

## Step 2: Stop making data

```bash
tools/nnue/bg.sh stop
tools/nnue/bg.sh status       # must say: 0 running
```

## Step 3: Train

Change **only the name** on the first line. Use a new one every time: `ft4`, then `ft5`, then `ft6`...
(`ft3` is already taken.)

Then paste the whole block:

```bash
NAME=ft4

cmake --build build-tools --target nnue_train -j

FILES=( ~/nnue-run-oct27/merged3.bin ~/nnue-gen/raw[1-4]/data-*.bin
        ~/nnue-screen/{A,H2,H3,H4}.bin ~/chess-data-bg/data-*.bin )
SHARDS=$(( ($(du -cbL "${FILES[@]}" | tail -1 | cut -f1) / 32 + 299999999) / 300000000 ))
echo "shards: $SHARDS"

if [ -e ~/nnue-work/$NAME.log ]; then
    echo "STOP: $NAME was used before. Pick a new NAME."
else
    OMP_NUM_THREADS=22 nohup build-tools/nnue_train train "${FILES[@]}" \
        --init nnue/default.nnue --out ~/nnue-work/$NAME.nnue \
        --epochs 20 --lr 3e-4 --lambda 0.7 --lambda-end 0.3 --shards $SHARDS \
        > ~/nnue-work/$NAME.log 2>&1 &
fi
```

The old and new data are used together. You do **not** need to merge any files.
The shard number is worked out for you (it keeps the training from running out of memory).

### Check on it

```bash
tail -f ~/nnue-work/$NAME.log      # press Ctrl+C to stop looking (training keeps going)
pgrep -a -x nnue_train             # shows something = still running
```

- The log stays **almost empty until the first epoch ends** (30 minutes or more). That is normal.
- "validation loss" **goes up**. That is normal with these settings.
- "result alone" should slowly **go down**. That is the good sign.
- It is done when the log says `wrote .../ft4.nnue`.
- It takes about 3 hours for every 1 billion positions.
- Keep the terminal tab open and don't let the PC sleep.

## Step 4: Test it

Is the new net really stronger? Only a match can tell.

```bash
NEW_OPTIONS="option.EvalFile=$HOME/nnue-work/$NAME.nnue" CONCURRENCY=20 tools/sprt.sh HEAD HEAD 5+0.05 0 10
```

(In a new terminal, type `NAME=ft4` first.)

| The match says | What it means | What to do |
|---|---|---|
| **H1 was accepted** | The new net is stronger | Go to step 5 |
| **H0 was accepted** | Not stronger | Don't use it. Write it in `STRENGTH_LOG.md` as REVERTED |

## Step 5: Use the new net (only after "H1 was accepted")

```bash
cp ~/nnue-work/$NAME.nnue nnue/default.nnue
cmake --build build-release
build-release/chess --bench 6 2>&1 | grep 'BENCH SIGNATURE' > tools/bench_signature.txt
ctest --test-dir build-release --output-on-failure      # everything must pass
```

Then save it in git (check you are **not** on `main`):

```bash
git branch --show-current
git add nnue/default.nnue tools/bench_signature.txt
git commit        # in the message, paste the match result and say the tests passed
```

Last, add a row to `STRENGTH_LOG.md` with the match numbers, in a second commit.

Now go back to step 1. The data will be made by your new, stronger net.

---

## Remember

- **Never delete old data files.** Every round uses them again.
- **Do step 5 fully (including the commit)** before the next round, or the next match compares against the old net.
- Not sure about something? Ask Claude before running it.
