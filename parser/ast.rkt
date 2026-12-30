#lang racket/base

;;; parser/ast.rkt — what a UCUM expression is, once read.
;;;
;;; Data definition
;;;   A Unit is one of:
;;;     - (unit-one)                 the empty expression: unity
;;;     - (unit-factor n)            a whole number: the 4 of `4.s`
;;;     - (unit-atom prefix code)    a unit of UCUM's table, with a prefix of the table or #f
;;;     - (unit-power unit n)        an atom and its exponent: `s-2`
;;;     - (unit-annotated unit text) a unit and a note in braces that means nothing: `mL{total}`;
;;;                                  over (unit-one) for a note alone, `{beats}`
;;;     - (unit-group unit)          an expression in round brackets
;;;     - (unit-product a b)         `a.b`
;;;     - (unit-quotient a b)        `a/b`
;;;     - (unit-per unit)            a leading slash: `/min`
;;;   `.` and `/` have one precedence and group to the left: `a/b.c` is (a/b).c.

(provide (struct-out unit-one) (struct-out unit-factor) (struct-out unit-atom) (struct-out unit-power)
         (struct-out unit-annotated) (struct-out unit-group) (struct-out unit-product)
         (struct-out unit-quotient) (struct-out unit-per)
         unit-expression?)

(struct unit-one () #:prefab)
(struct unit-factor (n) #:prefab)
(struct unit-atom (prefix code) #:prefab)
(struct unit-power (unit n) #:prefab)
(struct unit-annotated (unit text) #:prefab)
(struct unit-group (unit) #:prefab)
(struct unit-product (a b) #:prefab)
(struct unit-quotient (a b) #:prefab)
(struct unit-per (unit) #:prefab)

(define (unit-expression? v)
  (or (unit-one? v) (unit-factor? v) (unit-atom? v) (unit-power? v) (unit-annotated? v)
      (unit-group? v) (unit-product? v) (unit-quotient? v) (unit-per? v)))
