#lang racket/base

;;; guide.rkt: the language guide (guide.md) as a value, for what serves guides: `fhir guide ucum`,
;;; an agent's `learn://ucum`. A unit defines no resource, so UCUM has no `<id>/workspace`, which is
;;; where the other languages of the family provide theirs.

(require racket/runtime-path
         (only-in racket/file file->string))
(provide guide)

(define-runtime-path guide-file "guide.md")
(define guide (file->string guide-file))

(module+ test
  (require rackunit)
  (check-regexp-match #rx"^# .*UCUM" guide))
