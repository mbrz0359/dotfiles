; extends

; IntelliJ colors YAML scalars by style: plain values as text, quoted ones as
; strings, block ones (| and >) cyan. The base query captures all of them as
; @string: these captures come later and win. Plain keys stay @property.
(block_mapping_pair
  value: (flow_node
    (plain_scalar
      (string_scalar) @string.plain)))

(flow_pair
  value: (flow_node
    (plain_scalar
      (string_scalar) @string.plain)))

(block_sequence_item
  (flow_node
    (plain_scalar
      (string_scalar) @string.plain)))

(flow_sequence
  (flow_node
    (plain_scalar
      (string_scalar) @string.plain)))

((block_scalar) @string.block
  (#set! priority 99))
