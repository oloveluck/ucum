---
name: ucum
description: Read, check, convert and correct UCUM units of measure without an MCP server — `raco ucum` (a unit's name and canonical form, a value in another unit), `#lang ucum` modules and the Racket API. Use when writing a unit for a FHIR Quantity, FHIRPath, CQL or FSH, converting between units, or correcting one that is not UCUM.
---

# UCUM without MCP

Read [`guide.md`](../../../guide.md) first: how a unit is written, the spellings people get wrong, the
common problems. `ucum` and `raco ucum` are the same tool.

1. **Check a unit.** `raco ucum 'mg/(kg.d)'` prints its name in words and its canonical form, or the
   mistake at its character and what to write instead, exit 1. `--format json` for a program.
2. **Convert.** `raco ucum 90 mg/dL g/L` prints `0.9 g/L`. Units that measure different things
   are an error that says which, exit 1. Temperatures, pH and decibels convert (`raco ucum 37 Cel '[degF]'`).

From Racket, numbers exact throughout:
```racket
(require ucum)
(ucum-convert 4 "g" "mg")            ; 4000
(ucum-commensurable? "wk" "d")       ; #t
(ucum-valid? "mmHg")                 ; #f
(ucum-suggestion "mmHg")             ; " (mercury is written mm[Hg])"
(parse-ucum "mg/msec")               ; a Diagnostic (fhir/diagnostic): the message and its place
```

`CLAUDE.md` is the architecture; `raco test .` runs everything, `raco ucum --tck` UCUM's own tests.
