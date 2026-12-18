# chess_game

A chess engine and an SDL2 game around it, written in C++17: mailbox 8x8 board with bitboards, negamax/PVS
with quiescence search, a lock-free shared transposition table, Lazy SMP threads, an NNUE evaluation (with the hand-tuned one as a
fallback), a small opening book, a UCI mode and a mouse-driven GUI (human vs computer, bot vs bot).

Strength is measured, not claimed: every kept change has an SPRT row in [STRENGTH_LOG.md](STRENGTH_LOG.md),
and the last absolute estimate against Stockfish `UCI_Elo` is in the same file: about 3166 on the CCRL 40/4 scale
(2026-11-05, one thread, 60+0.6, +/- about 25, so the GUI and multi-thread UCI play are stronger still). Nets since then
were measured only by self-play SPRT and a handicap anchor (`tools/anchor_handicap.sh`, full-strength Stockfish on a fraction of
the clock), so that figure predates them.

## Build

```sh
cmake -S . -B build-release -DCMAKE_BUILD_TYPE=Release
cmake --build build-release -j
build-release/chess            # the GUI (needs SDL2 development files: libsdl2-dev / SDL2-devel)
```

| Option | Default | |
|---|---|---|
| `CHESS_NATIVE_ARCH` | ON | `-march=native`: fastest on this machine, may crash with SIGILL on another CPU |
| `CHESS_AVX512` | ON | with `CHESS_NATIVE_ARCH`, use AVX-512 where the CPU has it (the network's evaluation kernel and the compiler's vectorised loops); OFF gives an AVX2-only build for A/B speed tests. `chess --version` shows the kernel in use |
| `CHESS_WERROR` | ON | warnings are errors (`-Wall -Wextra`) |
| `CHESS_LTO` | ON | link-time optimisation in Release builds |
| `CHESS_GUI` | ON | OFF builds a UCI/command-line engine that needs no SDL2 |
| `CHESS_PORTABLE` | OFF | self-contained executable: no `-march=native` (uses `CHESS_PORTABLE_ARCH`, default `x86-64-v2`; `x86-64-v3` is about 24% faster on CPUs from 2013 on (v2 has no BMI2, so every sliding-piece lookup is a software loop, and no AVX2; the release workflow builds both), `x86-64-v4` needs AVX-512), static C++ runtime, SDL2 built in |
| `CHESS_BUNDLE_SDL2` | OFF | download SDL2 and link it statically (needs network at configure time) |
| `CHESS_BUILD_TESTS` | ON | register the correctness gates with CTest |

The release build needs GCC or Clang. MSVC is not supported (the code uses GCC/Clang builtins).

```sh
# A portable Linux binary, no SDL2 needed on the target machine:
cmake -S . -B build-portable -DCHESS_PORTABLE=ON && cmake --build build-portable -j

# A Windows .exe cross-compiled from Linux (GCC MinGW-w64 or the self-contained llvm-mingw):
cmake -S . -B build-windows -DCHESS_PORTABLE=ON -DCMAKE_TOOLCHAIN_FILE=cmake/llvm-mingw.cmake
cmake --build build-windows -j

# Only the engine, for a server or CI:
cmake -S . -B build-uci -DCHESS_GUI=OFF && cmake --build build-uci -j
```

Extra targets that are not built by default: `chess_spsa` (search constants exposed as UCI options, for
`tools/spsa.py`) and `chess_tune` (the Texel evaluation tuner, needs OpenMP).

## Run

| Command | |
|---|---|
| `chess` | the GUI |
| `chess --uci` | UCI engine on stdin/stdout |
| `chess --bench [depth]` (default 6), `--perft [depth]`, `--perft-suite [depth]`, `--verify-eval [depth]`, `--verify-book` | benchmark and correctness checks |
| `chess --replay <pgn> [white\|black\|both]` | re-search the positions of a game |
| `chess --selfplay <games> [levelA] [levelB]` | bot matches (`easy`, `medium`, `hard`, `expert`) |
| `chess --datagen --out <file> [--games N] [--nodes N] [--seed N] [--net <file>]` | self-play training data for the NNUE trainer ([tools/nnue](tools/nnue/README.md)) |
| `chess --build-book <lines> <out> [min]` | build the generated opening book (`tools/book/extract_lines.py` makes the input) |
| `chess --version`, `chess --help` | |

UCI options: `Hash` (MB, 1-4096, default 224), `Threads`, `OwnBook` (off by default), `Move Overhead`, `Ponder`, `MultiPV`,
`UCI_LimitStrength` with `UCI_Elo` (1500-3100: one thread and a node cap per rating, measured against
Stockfish's own `UCI_Elo` levels), `SyzygyPath` and `SyzygyProbeDepth` (3-5 piece tables and up, through Fathom;
`-DCHESS_SYZYGY=OFF` leaves it out), `EvalFile` (a `.nnue` file, `none` for the hand-tuned evaluation,
`<default>` for the built-in network). Supported `go` parameters: `depth`, `nodes`, `movetime`,
`wtime`/`btime`/`winc`/`binc`/`movestogo`, `infinite`, `ponder` (with `ponderhit`), `searchmoves`.
Not supported: `mate`.

## Layout

| | |
|---|---|
| `src/ai.cpp` | evaluation and search (`evaluate`, `negamax`, `quiescence`, `findBestMove`) |
| `src/board.cpp`, `src/bitboard.cpp` | board, move generation, incremental evaluation and hashing |
| `src/transposition_table.cpp` | the lock-free hash table |
| `src/opening_book.cpp`, `book/default.book` | hand-written lines plus a book of 22,000 positions built from three months of Lichess elite games (`tools/book/`, public Lichess data, CC0); `-DCHESS_BOOK=OFF` leaves the generated part out |
| `src/nnue.cpp`, `nnue/default.nnue` | the network evaluation and the net compiled into the executable (`-DCHESS_NNUE=OFF` leaves it out) |
| `src/uci.cpp`, `src/gui.cpp`, `src/match.cpp` | UCI driver, SDL2 GUI, bot matches |
| `src/datagen.cpp`, `src/pgn.cpp`, `src/syzygy.cpp` | NNUE training-data generator, PGN reading and writing, Syzygy glue |
| `include/tune.hpp`, `include/search_params.hpp` | tunable evaluation weights and search constants |
| `third_party/fathom/` | Fathom (MIT), the Syzygy tablebase probing code, behind `src/syzygy.cpp` |
| `tools/anchor.sh`, `tools/anchor_handicap.sh`, `tools/calibrate_elo.sh` | rating against Stockfish's `UCI_Elo` levels, or against full-strength Stockfish on a shorter clock; the node caps behind `UCI_Elo` |
| `tools/book/`, `tools/syzygy_check.py`, `tools/gui_test/`, `tools/package.sh` | book building, tablebase cross-check against python-chess, the headless GUI driver, release archives |
| `tools/nnue/` | network trainer, self-play data generator and `auto.sh`, the unattended retraining loop ([README](tools/nnue/README.md)) |
| `tools/analysis/` | Python scripts that judge engine decisions with Stockfish ([README](tools/analysis/README.md)) |
| `tools/` | SPRT and SPSA drivers (`sprt.sh`, `spsa.py`), `smoke_test.sh`, `uci_conformance.py` (also a CTest), the Texel tuner (`tune.cpp`) |

Historical node-count and correctness log: [docs/benchmark_baseline.md](docs/benchmark_baseline.md). CI and release builds: `.github/workflows/`.

## License

GPL-3.0, see [LICENSE](LICENSE). `third_party/fathom` is MIT (its own LICENSE).
