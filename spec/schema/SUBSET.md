# Supported JSON Schema subset

The schema is written in JSON Schema draft 2020-12, restricted to the keywords
below. Two validators implement this subset and must agree on the conformance
corpus (`spec/tests/`):

- the GDScript interpreter in the addon (`addons/sparkwright/compiler/schema_validator.gd`),
  used by the import plugin, the editor and the render service;
- Ajv (draft 2020-12, strict mode) in the TypeScript CLI.

A schema change that needs any other keyword must first extend both validators
and this list (ADR 0005).

## Keywords

| Group | Keywords |
|---|---|
| References | `$ref` (local `#/$defs/...` only), `$defs` |
| Type | `type` (`object`, `array`, `string`, `number`, `integer`, `boolean`, `null`; a single type, not a list), `const`, `enum` |
| Combinators | `anyOf`, `oneOf` |
| Numbers | `minimum`, `maximum`, `exclusiveMinimum`, `exclusiveMaximum` |
| Strings | `minLength`, `maxLength`, `pattern` (ECMA-262 subset that RegEx in Godot and JavaScript read the same: no lookbehind, no named groups, no flags) |
| Arrays | `items`, `prefixItems`, `minItems`, `maxItems` |
| Objects | `properties`, `patternProperties`, `additionalProperties` (boolean or schema), `required`, `maxProperties` |

## Annotations (ignored by validation)

`$schema`, `$id`, `title`, `description`, `default`, `examples`, and the vendor
keyword `x-stability` (`"stable"` or `"experimental"`). Ajv is configured to
accept `x-stability`; the GDScript validator ignores unknown annotation keywords
that start with `x-`.

## Error reporting

Both validators report errors as `{pointer, keyword, message}` where `pointer` is a
JSON Pointer (RFC 6901) to the offending value. For `additionalProperties` the
pointer names the unknown property itself (`/layers/0/colour`), not the object
that contains it; the CLI maps Ajv's `instancePath` + `params.additionalProperty`
to this form. When every branch of an `anyOf` fails at the same pointer on
`type`, `pattern`, `const` or `enum`, the error is reported once with keyword
`anyOf`. For `anyOf`/`oneOf` failures they
report the errors of the most specific branch: the branch whose `type`/`const`
discriminators matched and that got deepest before failing. The conformance corpus
checks `pointer` and `keyword`, never the message text.

## Not supported

`allOf`, `not`, `if`/`then`/`else`, `dependentRequired`, `dependentSchemas`,
`unevaluatedProperties`, `unevaluatedItems`, `contains`, `uniqueItems`,
`propertyNames`, `format`, `multipleOf`, remote `$ref`, `$anchor`,
`$dynamicRef`, and `type` arrays.
