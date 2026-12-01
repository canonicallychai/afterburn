Place sound effect files here. Sound effect playback should use the SFX audio bus.

parry test.mp3: original upload, preserved unchanged.
parry_success.wav: cleaned 0.9-second mono PCM copy at 44.1 kHz.
Cleanup: DC removal, 80 Hz high-pass, gentle 3.4 kHz cut, 11 kHz low-pass,
0.7 ms attack fade, 90 ms tail fade, peak normalized to -3 dBFS.
Successful local-player parries play the WAV as a flat HUD sound through SFX at -10 dB.
Opponent parries do not play this HUD feedback.
