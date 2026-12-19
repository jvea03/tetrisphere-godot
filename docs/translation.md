# Spanish and French

The code is English. `lang/*.txt` hold each text in Spanish (Latin America, *tú*)
and French (Canada and France, *tu*), one a line:

    English | Español | Français

`scripts/meta/lang.gd` (TSLang) swaps them in as labels are drawn. Its comment
explains the slots (`%d`, `%s`, `{1}`, `%r` for a player's own name).

- **Correcting a translation:** edit the line and save. Nothing else. Keep the
  same number of slots. `tests/lang_test.tscn` checks every line.
- **New text in the game:** add a line for it. Run any scene or tool with
  `-- --lang=es` (or `fr`) and the text with no translation is listed on exit.
- **Does it fit?** `tests/lang_width_test.tscn` opens each menu screen at phone
  width in both languages. Pop-ups and levels need a look:
  `tools/store_shot.tscn` and `tools/tutorial_shots.tscn` take `--lang=` too.

**Players choose it** in Settings > Language; the game starts in English. Set
`tetrisphere/follow_phone_language` to `true` in project.godot to start in the
phone's own language, once a native speaker has read the lists and it has been
tried on a phone (the Android and iPhone letters differ from the PC's: check é, ñ, ¡, ¿ and œ).

Still to do: the remote inbox messages (`store/inbox.json`), club chat lines
(clubs are closed), the store listings and screenshots, reminders on a phone.
