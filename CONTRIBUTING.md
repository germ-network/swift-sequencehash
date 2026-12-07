# Contributing

Thanks for helping. Please read these rules before opening a pull request.

- **Formatting:** `swift format lint --strict -r -p Package.swift Sources Tests` must pass.
- **Arithmetic and unwraps:** no wrapping arithmetic (`&+`, `&-`, `&*`) and no force-unwraps in `Sources/`. Overflow and absence must trap or be handled explicitly.
- **Test vectors:** run `Scripts/fetch-cctv.sh .build/cctv` to include the C2SP CCTV vectors in `swift test`; without `.build/cctv` those tests skip locally. Under `CI=true` they fail instead of skipping, so every CI job that runs `swift test` runs the script first. `rm -rf .build` removes the vectors.
- **Dependencies:** no new dependencies and no build plugins.
- **Spec citations:** a comment, test or document that claims what the spec says must match the text at the pinned commit given in the README; quote it or name its section heading.
- **AI-written code:** commits containing code written by an AI tool carry a `Co-Authored-By` trailer naming the tool or model.
- **Suspected spec, test-vector or other-implementation issues:** if you think the specification, its test vectors or another implementation is wrong, report it privately through this repository's security advisory channel (see [SECURITY.md](SECURITY.md)), not in a public issue.

## Differential harness

`Scripts/` cross-checks the package against an independent from-spec Python model (`Scripts/reference-model/`) and pinned Python and Go peers (`Scripts/differential/`; requires Go 1.24.4+ for the Go peer and Swift 6.2+ for the Swift voter).

- **Model and harness checks:** fetch the pinned spec and CCTV vectors into temporary directories with `Scripts/fetch-pinned.sh spec <spec-dir>` and `Scripts/fetch-cctv.sh <cctv-dir>`, then run `python3 -I -B Scripts/reference-model/test_model.py --spec <spec-dir>/sequencehash.md --cctv <cctv-dir> -v` and `python3 -I -B Scripts/differential/test_harness.py -v`.
- **Boundary fixture:** `Tests/SequenceHashingTests/Fixtures/boundary-kats.json` holds known answers at length boundaries, each agreed by the model and both peers. `python3 -I -B Scripts/differential/boundary_kats.py check <fixture>` re-votes and `write <fixture>` regenerates it (both need network and Go 1.24.4+). A disagreement is reported privately, and `--detail` output is not pasted in public.
- **Differential run:** `Scripts/differential/run.sh --seed 1 --count 2000 --voters model,py,go,swift --detail` fetches the pinned peers into a temporary directory, runs every requested voter, and compares their outputs. Omit `--detail` for summary-only output; `--detail` output about a peer is reported privately, not pasted in public.
