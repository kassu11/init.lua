;; extends

; Match the css parser: plain values in declarations (`position: fixed`,
; `var(--foo)`) are not strings. Only numbers keep their color.
(declaration
  (plain_value) @variable
  (#set! priority 101))

(declaration
  (_
    (arguments
      (plain_value) @variable
      (#set! priority 101))))
