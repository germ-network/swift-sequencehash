# Contributing

Thanks for helping. Please read these rules before opening a pull request.

- **Branches:** use neutral, descriptive branch names.
- **Formatting:** `swift format lint --strict -r -p Package.swift Sources Tests` must pass.
- **Arithmetic and unwraps:** no wrapping arithmetic (`&+`, `&-`, `&*`) and no force-unwraps in `Sources/`. Overflow and absence must trap or be handled explicitly.
- **Dependencies:** no new dependencies and no build plugins.
- **Spec citations:** a comment, test or document that claims what the spec says quotes the text at the pinned commit given in the README, and names the section it comes from.
- **AI-written code:** commits containing code written by an AI tool carry a `Co-Authored-By` trailer naming the tool or model.
- **Suspected spec, test-vector or other-implementation issues:** if you think the specification, its test vectors or another implementation is wrong, report it privately through this repository's security advisory channel (see [SECURITY.md](SECURITY.md)), not in a public issue.
