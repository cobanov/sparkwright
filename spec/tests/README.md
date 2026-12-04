# Conformance corpus

Every validator and compiler of the format must pass these cases.

- `valid/*.vfx` must validate with no errors and no lint errors, and compile.
- `invalid/<name>.vfx` must be rejected. `invalid/<name>.expect.json` lists errors
  that must be reported: `{"errors": [{"pointer": "/layers/0", "keyword": "required"}]}`.
  `pointer` is a JSON Pointer to the offending value. `keyword` is the JSON Schema
  keyword that failed, `format` for an unreadable `format` field, or `lint` for a
  semantic error the schema cannot express. Messages are not compared. A validator
  may report additional errors.
- `versions/format-<N>.vfx` is one file per past format version; it must still load
  (be migrated to the current version and compile) forever.

Runners: `tests/unit/test_conformance.gd` (GDScript, in the addon's test suite) and
`tools/cli/test/conformance.test.mjs` (Ajv, schema-level cases only: `lint` and
`format` cases need the compiler).
