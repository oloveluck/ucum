#lang info

(define collection "ucum")
(define version "0.1")
(define pkg-desc "UCUM, the Unified Code for Units of Measure: a parser, exact conversion and display names for unit expressions; the ucum command-line tool and #lang ucum")
(define pkg-authors '(oloveluck))
(define license 'MIT)
(define deps '("base" "fhir"))
(define build-deps '("rackunit-lib" "scribble-lib" "racket-doc"))
(define scribblings '(("scribblings/ucum.scrbl" ())))
(define raco-commands '(("ucum" (submod ucum/cli main) "read a UCUM unit, convert between units; run UCUM's functional tests" #f)))
(define test-omit-paths '("tests/vendor" "scribblings"))
