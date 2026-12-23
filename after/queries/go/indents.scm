; extends

; Additions to nvim-treesitter's Go indent rules, for cases they get wrong.

; Line up the `)` of a multi-line call with the line that opened it.
(argument_list
  ")" @indent.branch)

; Indent the first line typed after `case x:`, while the case is still empty.
([
  (expression_case)
  (type_case)
  (communication_case)
  (default_case)
] @indent.begin
  (#set! indent.immediate))

; Keep the indent width inside raw strings, where it is part of the value.
(raw_string_literal) @indent.auto
