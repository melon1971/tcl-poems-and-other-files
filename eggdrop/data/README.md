# Data folder for the Eggdrop scripts

Settings, help files and the word list that some scripts read from the `data` folder of the bot. Copy the `data` folder into the bot's own folder, next to `scripts`.

| File | Used by | What to do |
|---|---|---|
| `data/dalnet/dalnet_help.db` | `dalnet.tcl` | Nothing. These are the help texts. |
| `data/duckhunt/Duck_Hunt.cfg` | `Duck_Hunt.tcl` | Optional: change the game settings. |
| `data/mafia/Mafia.cfg` | `mafia.tcl` | Put your channel in the line `variable chan`. |
| `data/scrabble/Scrabble.db` | `BlackScrabble.tcl` | Nothing. This is the word list. |
| `data/uno/uno.cfg` | `uno.tcl` | Put your channel in the line `Channel=`. |

Use `.rehash` on the bot after a change.

## Files the bot makes by itself

The other scripts make their own folder here when they need it: players, scores, seen lists, ban lists, the memory of `talkbot`. They hold nicks, hosts and channel names. **Do not publish them.**

## Key for linkcheck

`linkcheck.tcl` works without a key, but then uses only one of its three lists. A key is free at <https://auth.abuse.ch>. Put it alone in `data/linkcheck/linkcheck.key`, make the file private with `chmod 600`, and never publish it.

## Licences

The Duck Hunt files are licensed under [CC BY-NC-SA 3.0](https://creativecommons.org/licenses/by-nc-sa/3.0/). The word list comes from SCOWL by Kevin Atkinson and others. Keep `data/scrabble/WORDLIST-LICENCE.txt` beside it.
