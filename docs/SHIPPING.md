# How to ship a new net (ft3)

Only ship a net whose match said **H1 was accepted**. `ft3` did (+13.37 +/- 8.91 Elo).

Do the steps in order, in the same terminal. **If a step shows an error, stop.**
Don't make data, train or run a match at the same time.

## 1. Get ready

```bash
cd ~/Documents/repos/chess_game
NAME=ft3
git branch --show-current          # must NOT say main
ls -l ~/nnue-work/$NAME.nnue       # the file must exist
```

## 2. Copy the net

```bash
cp ~/nnue-work/$NAME.nnue nnue/default.nnue
```

## 3. Rebuild

```bash
cmake -S . -B build-release -DCMAKE_BUILD_TYPE=Release && cmake --build build-release -j
```

The net is built into the program, so this step is needed.

## 4. Update the bench signature

A new net makes the engine search differently, so this number changes.

```bash
build-release/chess --bench 6 | grep 'BENCH SIGNATURE' > tools/bench_signature.txt
cat tools/bench_signature.txt      # one line with a new number (the old one was 43016)
```

## 5. Run the tests

```bash
ctest --test-dir build-release --output-on-failure
```

It must end with `100% tests passed`. If it does not, undo and ask for help:

```bash
git restore nnue/default.nnue tools/bench_signature.txt
```

## 6. Commit the net

```bash
git add nnue/default.nnue tools/bench_signature.txt
git commit -F - <<EOF
Net: ft3, the 768-wide net fine-tuned on 2.97B positions

Fine-tuned from the previous net: 20 epochs, lr 3e-4, lambda 0.7 -> 0.3.

SPRT vs the previous net, 5+0.05, bounds 0 10: Elo 13.37 +/- 8.91,
2028 games (433 W, 355 L, 1240 D), LLR 2.97, H1 accepted.

Gates: ctest all passed. $(cat tools/bench_signature.txt)
EOF
```

## 7. Commit the log

Run this right after step 6. It writes the new commit's number into the log row.

```bash
HASH=$(git rev-parse --short HEAD)
sed -i "s/PASSED, not shipped or committed yet/KEPT, commit $HASH/" STRENGTH_LOG.md
git diff STRENGTH_LOG.md           # two new rows; the ft3 row ends with KEPT
git add STRENGTH_LOG.md
git commit -m "STRENGTH_LOG: ft3 net: +13.37 +/- 8.91 at 5+0.05 (2028 games, H1 accepted), kept"
```

## 8. Commit the match script fix

This is a separate change, so it gets its own commit.

```bash
git add tools/sprt.sh
git commit -m "sprt.sh: stop when a network file is missing"
```

## 9. Check

```bash
git log --oneline -3               # your three new commits
git status --short                 # no lines starting with M
```

Nothing is on GitHub yet. That is the next step.

## 10. Push to GitHub

Committing only saves on your computer. This puts it on GitHub's `main`.

```bash
BRANCH=$(git branch --show-current)
echo $BRANCH                       # your work branch, NOT main
git switch main && git merge --ff-only $BRANCH && git push origin main
```

If it shows an error, stop and ask for help.

You **don't** need a pull request. If GitHub suggests one, ignore it.

Check that it worked:

```bash
git status -sb | head -1           # ## main...origin/main   (no "ahead")
```

Then make a new branch for your next work, so you are not on `main`:

```bash
git switch -c next-net             # pick a name you have not used
```

## Next time (ft4 and later)

Change `NAME` in step 1, and use that net's name and match numbers in steps 6 and 7.
Add its row to `STRENGTH_LOG.md` before step 7 (the `sed` line only fits the ft3 row).
