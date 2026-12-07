# Contributing

Thanks for helping. Please read these rules before opening a pull request.

- **Formatting:** `swift format lint --strict -r -p Package.swift Sources Tests` must pass.
- **Arithmetic and unwraps:** no wrapping arithmetic (`&+`, `&-`, `&*`) and no force-unwraps in `Sources/`. Overflow and absence must trap or be handled explicitly.
- **Test vectors:** run `Scripts/fetch-cctv.sh .build/cctv` to include the C2SP CCTV vectors in `swift test`; without `.build/cctv` those tests skip locally. Under `CI=true` they fail instead of skipping, so every CI job that runs `swift test` runs the script first. `rm -rf .build` removes the vectors.
- **Dependencies:** no new dependencies and no build plugins.
- **Spec citations:** a comment, test or document that claims what the spec says must match the text at the pinned commit given in the README; quote it or name its section heading.
- **AI-written code:** commits containing code written by an AI tool carry a `Co-Authored-By` trailer naming the tool or model.
- **Suspected spec, test-vector or other-implementation issues:** if you think the specification, its test vectors or another implementation is wrong, report it privately through this repository's security advisory channel (see [SECURITY.md](SECURITY.md)), not in a public issue.
