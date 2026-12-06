# Custom sounds (not part of the repository)

These are ALPHA's own sound files. They are rips, so their origin is unverified
and they are **not cleared for publishing**. For that reason they are kept out
of the public repository: `.gitignore` ignores everything in this folder except
this README.

The game looks here first and falls back to the CC0 library sound in
`audio/sfx/` when a file is missing, so a clone of the repository still runs
with sound and a machine that has the files gets ALPHA's sound.

| file | used for | fallback |
| --- | --- | --- |
| `scream_death.mp3` | creature death scream (5.6 s, ducked, tail faded) | `audio/sfx/scream.ogg` |
| `beam.mp3` | the strong beam (the 1.5 s cut) | `audio/sfx/beam.ogg` |
| `punch_1.mp3` | first punch of the chain | `audio/sfx/hit.ogg` |
| `punch_2.mp3` | second punch of the chain | `audio/sfx/hit.ogg` |
| `punch_3.mp3` | third punch of the chain | `audio/sfx/hit.ogg` |
| `punch_4.mp3` | the finisher's hit on the spin | `audio/sfx/hit_heavy.ogg` |

Licensing note: the two files above are unverified third-party audio, not CC0.
Do not commit them, do not put them in a release, and do not publish the game
with them until their origin is cleared.
