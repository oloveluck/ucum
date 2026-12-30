# Testing ucum

| Suite | What it checks | Result |
|---|---|---|
| UCUM's functional tests (`tests/vendor/UcumFunctionalTests.xml`, from FHIR/Ucum-java) | validity (529), display names (9), conversion (30), multiplication (2), division (3); numbers compared at the suite's own significant digits | 573/573 |
| UCUM's table (`tests/table-test.rkt`) | every definition in `ucum-essence.xml` reads as a unit; every unit alone, squared, multiplied, bracketed and prefixed means what its definition says; only a unit defined by a function has no canonical form | passes |
| A built module (`tests/module-test.rkt`) | a `#lang ucum` file holds what the functions answer, loads neither parser nor table, and fails its build at the mistake | passes |
| The guide (`tests/guide-test.rkt`) | every example reads; the table of spellings is what the package suggests; the commands print what they are said to | passes |
| The manual (`tests/docs-test.rkt`) | it renders with no broken reference to its own sections or bindings | passes |

```sh
raco test .
raco ucum --tck       # the functional tests alone (floor 573)
```

When the engine was split out of `fhirpath` its four readings of a unit's text became one parser. The
two were held to each other over 210,000 texts (every code of the table under every prefix, the
suite's units, every string of up to four of 18 characters, generated expressions): CLAUDE.md,
"One reading".
