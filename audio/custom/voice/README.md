# Voice lines (not part of the repository)

ALPHA's own voice clips, cut from a video he sent. Their origin is unverified and
they are **not cleared for publishing**, so they are kept out of the public
repository (`.gitignore` ignores this folder apart from this README).

Drop files here named anything ending in `.mp3`, `.ogg` or `.wav`. The game reads
the folder at start, so a file added later needs a restart. With no files here
the character simply says nothing: no error, no missing-file warning.

How the lines play:
- one line at a random interval of 25 to 45 seconds, never the same one twice in
  a row, never one on top of another, and nothing on the title screen or after
  game over;
- a turn is skipped if a wave has just started or a death scream is sounding,
  and a skipped turn comes back in 2 to 4 seconds;
- a dense wave keeps a death scream sounding almost without a gap, so if the
  character has been held back for 60 seconds the next turn goes ahead and the
  scream is ducked 8 dB under the line instead of the line being lost;
- lines play 10 dB under the effects and follow the same sound key (0 mutes,
  - and = change the volume).
