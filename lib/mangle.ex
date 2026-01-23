defmodule Mangle do
  @moduledoc """
  Mangle is a virtual machine to compile and run an instruction set for
  manipulating strings. For example a program to rotate all of the vowels
  in a word one place to the left.

  ```
  start:
    load w, in
    load tv, "aeiou"

  collect_vowels:
    gt c, w.li
    jmp_ok rotate_vowels

    match w, c, tv
    call_ok collect_vowel
    inc c
    jmp collect_vowels

  collect_vowel:
    load_char i5, w, c
    insert s0, s0.len, i5
    ret

  rotate_vowels:
    rotr s0

  replace_vowels:
    load c, 0
    load i0, 0 # index into vowels

  find_vowel:
    gt c, w.li
    jmp_ok done

    match w, c, tv
    call_ok replace_vowel
    inc c
    jmp find_vowel

  replace_vowel:
    load_char i5, s0, i0
    replace w, c, i5
    inc i0
    ret

  done:
    halt 0
  ```

  Would turn "education" into "odecutain"
  """
end
