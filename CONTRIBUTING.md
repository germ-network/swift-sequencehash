# Contributing

Thanks for helping. Please read these rules before opening a pull request.

- **Formatting:** `swift format lint --strict -r -p Package.swift Sources Tests` must pass.
- **Source rules:** run `Scripts/source-rules.sh`. It enforces the byte-comparison, wrapping-arithmetic, unsafe-API and manifest rules (no new dependencies, no build plugins); the header of the script states what it scans and what it accepts. A byte comparison that is not the constant-time `==` on a digest needs a reviewed entry in the script's allow-list. swift-format rejects force unwraps and `try!`; the library builds with strict memory safety, so every unsafe use carries an `unsafe` marker. Overflow and absence must trap or be handled explicitly.
- **Test vectors:** run `Scripts/fetch-cctv.sh .build/cctv` to include the C2SP CCTV vectors in `swift test`; without `.build/cctv` those tests skip locally. Under `CI=true` they fail instead of skipping, so every CI job that runs `swift test` runs the script first. `rm -rf .build` removes the vectors.
- **Spec citations:** a comment, test or document that claims what the spec says must match the text at the pinned commit given in the README; quote it or name its section heading.
- **Documentation:** must build without DocC warnings: `xcodebuild docbuild -scheme swift-sequencehash -destination "generic/platform=macOS" OTHER_DOCC_FLAGS=--warnings-as-errors` (macOS only). A DocC warning fails CI.
- **AI-written code:** commits containing code written by an AI tool carry a `Co-Authored-By` trailer naming the tool or model.
- **Suspected spec, test-vector or other-implementation issues:** if you think the specification, its test vectors or another implementation is wrong, report it privately through this repository's security advisory channel (see [SECURITY.md](SECURITY.md)), not in a public issue.

## Differential harness

`Scripts/` cross-checks the package against a Python model written from the spec in this repository (`Scripts/reference-model/`) and pinned Python and Go peers (`Scripts/differential/`; requires Go 1.24.4+ for the Go peer and Swift 6.2+ for the Swift voter).

- **Model and harness checks:** fetch the pinned spec and CCTV vectors into temporary directories with `Scripts/fetch-pinned.sh spec <spec-dir>` and `Scripts/fetch-cctv.sh <cctv-dir>`, then run `python3 -I -B Scripts/reference-model/test_model.py --spec <spec-dir>/sequencehash.md --cctv <cctv-dir> -v` and `python3 -I -B Scripts/differential/test_harness.py -v`.
- **Boundary fixture:** `Tests/SequenceHashingTests/Fixtures/boundary-kats.json` holds known answers at length boundaries, each agreed by the model and both peers. `python3 -I -B Scripts/differential/boundary_kats.py check <fixture>` re-votes and `write <fixture>` regenerates it (both need network and Go 1.24.4+). A disagreement is reported privately, and `--detail` output is not pasted in public.
- **Differential run:** `Scripts/differential/run.sh --seed 1 --count 2000 --voters model,py,go,swift --detail` fetches the pinned peers into a temporary directory, runs every requested voter, and compares their outputs. Omit `--detail` for summary-only output; `--detail` output about a peer is reported privately, not pasted in public.

## Fuzzing and 32-bit builds

- **Fuzz harness:** `Tests/Fuzz` is a libFuzzer harness over the hash and MAC invariants. CI runs it on changes to `Sources/`, `Package.swift` or the harness and prints the seed and the toolchain and swift-crypto versions; the job status is the result, and the fuzzer's own output stays private. A seed reproduces a failure only with the same toolchain, swift-crypto version and architecture: use the image tag matching the printed toolchain, and run `docker run --rm --platform linux/amd64 -v "$PWD":/pkg -w /pkg/Tests/Fuzz swift:6.4-noble sh -c 'swift package resolve && swift package resolve swift-crypto --version <printed swift-crypto version> && swift build -c release --sanitize=fuzzer --sanitize=address && .build/release/SequenceHashFuzz -runs=250000 -seed=<seed> -max_len=256 -artifact_prefix=/pkg/Tests/Fuzz/; s=$?; rm -rf .build; exit $s'`.
- **wasm32:** CI runs the full suite, CCTV vectors included, on wasm32 (a 4-byte `Int`) in the `wasm32` job. To run it locally, use a swift.org toolchain (Xcode's cannot use the wasm SDK), install the wasm SDK of exactly the same version with `swift sdk install <url> --checksum <checksum>`, fetch the vectors with `Scripts/fetch-cctv.sh .build/cctv`, then `swift build --build-tests --swift-sdk <sdk-id>` and `wasmkit run --env CI=true --dir "$PWD" "$(swift build --show-bin-path --swift-sdk <sdk-id>)/SequenceHashingTests-test-runner.wasm" --testing-library swift-testing`.
