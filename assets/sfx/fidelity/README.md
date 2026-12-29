# The Unanswered: original fidelity sound effects

30 one-shot original sound effects and three optional environmental texture loops and one quiet ritual bed (no music, recordings, melodies, third-party samples or downloaded material). Procedurally crafted from deterministic filtered noise, granular transients, and short inharmonic chirped resonances. CC0-1.0 original assets.

The common sound palette is intimate stone, brass, parchment, crystal and atmospheric occult force: short soft impact/cast accents, distinctive magical material textures, restrained gain floor, and longer dramatic but non-melodic guardian/ritual events. All are mono PCM16 at 22,050 Hz. All one-shots start/end at zero and peak below 0.40FS; quieter ambience is optional, 12 seconds (ritual bed 4.5 seconds) of circular-filtered periodically modulated environmental noise, suitable for looping with no hard splice. Individual sound levels are intentionally below full scale to leave headroom for mixing. Rate-limit repeated impact/pickup events and limit simultaneous voices in the engine.

Reproduce from repository root with Python 3 and NumPy (generated with 2.3.5):

```sh
python tools/audio/generate_fidelity_sfx.py --output-dir /tmp/unanswered-sfx --ambience
```

The output path is deliberately explicit. Compare generated WAVs to tracked assets; manifest lists exact PCM metadata, peaks, RMS and SHA-256. Audition reel is optionally generated using `--audition /tmp/unanswered-sfx-audition.wav`, one-shots in recipe order separated by silence, not a musical track. No game state or simulation RNG is accessed.
