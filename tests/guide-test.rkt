#lang racket/base

;;; guide-test.rkt — guide.md and the README say what is so: each example is a unit, the table of
;;; spellings is what the package suggests, and each command shown prints what is shown.

(require rackunit racket/file racket/string racket/list racket/port racket/runtime-path racket/system ucum)

(define-runtime-path guide-file "../guide.md")
(define-runtime-path readme-file "../README.md")
(define guide (file->string guide-file))

(define blocks (regexp-match* #px"```ucum\n(.*?)\n```" guide #:match-select cadr))
(check-true (>= (length blocks) 9))
(for ([b (in-list blocks)]) (check-true (ucum-valid? b) b))

(define rows
  (append* (for/list ([l (in-list (string-split guide "\n"))] #:when (regexp-match? #rx"^[|] `" l))
             (regexp-match* #px"`([^`]+)` \\| `([^`]+)`" l #:match-select cdr))))
(check-equal? (length rows) 10)
(for ([r (in-list rows)])
  (check-equal? (ucum-suggestion (first r)) (format " (did you mean `~a`?)" (second r))))

;; what the common problems say
(check-true (and (ucum-valid? "mg/dl") (ucum-valid? "mg/dL")))
(check-false (ucum-valid? "g/12h"))
(check-true (ucum-valid? "g/(12.h)"))
(check-false (ucum-commensurable? "mg/dL" "mmol/L"))
(check-equal? (ucum-convert 37 "Cel" "[degF]") 493/5)
(check-equal? (map ucum-valid? '("mCel" "dB[mV]" "J/Cel" "k[in_i]" "mmin")) '(#t #t #t #f #f))
(check-false (ucum-convert 1 "J/Cel" "J/K"))
(check-equal? (ucum-convert 5 "m[IU]/mL" "[IU]/L") 5)
(for ([other '("mol" "1" "[CFU]")]) (check-false (ucum-commensurable? "[IU]" other)))
(check-equal? (ucum-convert 90 "mg/dL" "g/L") 9/10)

;; the README's session, run as written: each `$ ucum …` and the lines after it
(define session (cadr (regexp-match #px"```\n([$] ucum .*?)```" (file->string readme-file))))
(define racket (find-executable-path (find-system-path 'exec-file)))
(for ([turn (in-list (cdr (regexp-split #rx"(?m:^[$] ucum )" session)))])
  (define lines (regexp-split #rx"\n" turn))
  (define words (for/list ([w (in-list (string-split (car lines)))]) (string-trim w "'")))
  (define said
    (let ([o (open-output-string)])
      (parameterize ([current-output-port o] [current-error-port o])
        (apply system* racket "-l" "raco" "ucum" words))
      (get-output-string o)))
  (check-equal? said (string-join (cdr lines) "\n")))
