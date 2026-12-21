# Afterglow

Afterglow is a native macOS music display and live desktop wallpaper for Spotify and Apple Music. It turns the song currently playing into a synchronized lyric graph with album-colored light and flowing waves during instrumental passages.

## Playback requirements

- **Match the recording.** Lyrics must belong to the track the listener is actually hearing. Check the title, artist, version, and duration together. Prioritize the exact recording, especially when studio, live, acoustic, clean, remix, and remastered versions differ. Verify asynchronous lyric results still belong to the current track before displaying them. Keep any compatible fallback visibly identified and withhold synchronized lyrics when the match is uncertain.
- **Highlight each word in song order.** Use the player’s playback clock and the source’s word timestamps whenever available. For “I say so,” keep the line’s graph on screen and move the highlight from “I” to “say” to “so” as the line plays. If the source provides only line timestamps, estimate the word progression within that line by default. Preserve supplied word timings and represent estimated timing accurately. Pause, resume, seek, and track changes must resolve to the correct line and word without carrying over a stale highlight.
- **Keep the waves between lyrics.** Use the shared instrumental wave renderer during instrumental gaps, return to lyrics at the next vocal timestamp, and preserve Beat Sync when enabled. Preserve the brief-breath behavior so tiny gaps do not flash a waveform. A lyric timing change must preserve these transitions.
- **Layout changes geometry only.** Classic, Random, and Constellation share the same lyric matching, playback clock, word highlighting, and instrumental wave behavior. The layout controls where words sit and how the graph connects them. Appearance changes must preserve the playback sequence and the timing of every highlight and wave.

## Verification

For changes that affect playback, lyrics, or graph layouts, run `swift run CoreChecks` and check the native Mac app. Verify a known recording with word timestamps, a line-timed recording that exercises the fallback, and an instrumental gap. At the same playback positions, all three layouts should highlight the same word and switch to and from the waves together. Include a seek and a track change. For changes to Beat Sync, verify audio-reactive waves with a connected player.
