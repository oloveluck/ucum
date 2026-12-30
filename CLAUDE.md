# CLAUDE.md — ucum

Conventions, HTDP design style and the family's map live in the main `fhir` repo's CLAUDE.md; this file
holds only the notes for this package. This repo root IS the `ucum` collection. It depends on `fhir`
alone (diagnostics, suggestions, the editor contract) and `fhirpath` builds on it; it must never
require `fhirpath` or anything above it.

## The parts
- `ucum-essence.xml` is UCUM's published table, vendored. `essence.rkt` reads it and `tables.rkt` keeps
  the result as a literal WHEN IT IS COMPILED (`register-external-file`: an edit recompiles it), so no
  process loads the XML library. No unit, prefix or factor is typed in code.
- `parser/` is the language: `ast.rkt` states what a Unit is, `parse.rkt` reads one by recursive descent
  over the characters. No tokenizer: what makes an atom depends on its surroundings (`10*3`, `[in_i]2`).
  A mistake is a Diagnostic at its character: phase `parse` for syntax, `compile` for a unit the table
  lacks. `parse-ucum/no-why` is the same reading for callers that only want to know.
- `engine.rkt` is what a Unit means, each a `match` over the data definition: the canonical form (an
  exact magnitude and seven exponents), the name in words. `text-canonical` keeps the last 512 answers:
  quantities are compared in the same few units again and again (4.6 -> 0.05 µs a question).
- `suggestion.rkt` is the one hand-written table: common clinical spellings and what each means. The
  validator, FSH, CQL and the command line all say it from here.
- `main.rkt` is the interface (`(submod ucum unchecked)` for the family's engines). `cli.rkt` is
  `raco ucum`, `lang/reader.rkt` + `base.rkt` are `#lang ucum` (fhir/lang/kept's rule), `support.rkt` is
  the editor's.

## One reading (2026-12-30: split out of fhirpath)
The engine was `fhirpath/ucum.rkt` (its history came along). It read a unit's text four times, each its
own way: for validity, for the canonical form, for the display name, and a term at a time. Two of them
did not agree with the first. Now there is one parser and everything reads its tree. Old and new were
asked the same 210,000 texts; no text changed validity, and every difference is one of:
- **A unit in round brackets has a canonical form and a name** (`mg/(kg.d)`, 43 of the functional
  tests' own units). It was valid and had neither, so `5 'mg/(kg.d)' = 5 'mg/kg/d'` compared to nothing.
- **A text that is no unit has neither.** `g/12h` was not valid, yet read as g·h/12 and converted, wrongly.
- `m/0` has no canonical form (it raised); a name leaves out an annotation's operator (`{a}.m` was
  ` * (meter)`) and a factor's leading zeros.

## Not done, named
- Units defined by a function (`Cel`, `[degF]`, `[pH]`, decibels) are valid and not converted.
- `isMetric` is not held: `k[in_i]`, a prefix on a unit UCUM calls not metric, is taken as valid.
- `isArbitrary` is not held: `[IU]` is the number 1, so it is commensurable with `mol`, which UCUM says
  arbitrary units are not. Both would change verdicts of the validator and of CQL; they were so before.
- No workspace support (`ucum/workspace`): a unit defines no resource.
