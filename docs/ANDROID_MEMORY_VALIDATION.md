# Android RAM and Swap Regression Gate

This gate is a targeted CI regression check for the earlier Android emulator failure in
which lmkd killed `org.gtaghibli.game` after swap free space fell to 336 kB, below
Android's recorded 189,928 kB threshold, while the device reported thrashing.

## What CI now exercises

- The x86_64 QA export alone carries the `qa_terrain_memory` feature and spawns the
  player in Harbor City. The ARM64/device export retains the normal Willow Village spawn.
- The real runtime terrain streamer must attach at least one regional OBJ terrain tile.
- CI samples guest `/proc/meminfo` and per-process `dumpsys meminfo` at startup,
  readiness, terrain streaming, and throughout a 120-second stable gameplay observation.
- CI retains CSV samples, raw meminfo/dumpsys snapshots, app logcat, and the full
  Android logcat for audit.

## Explicit pass thresholds

| Metric | Gate |
|---|---:|
| Guest swap free | At least 189,928 kB in every sample |
| Guest MemAvailable | At least 196,608 kB (192 MiB) in every sample |
| Game process TOTAL PSS | No more than 750,000 kB |
| Game process TOTAL SWAP (from Android dumpsys) | No more than 500,000 kB |
| Gameplay observation | 120 seconds |
| Streamed terrain | At least one tile; never more than the runtime limit of 6 |
| Android low-memory kill | No kill of `org.gtaghibli.game` |

A test environment that begins below the swap/RAM baseline fails the measurement gate;
it is not treated as proof of a game regression or as a pass. Missing guest RAM/Swap or process PSS/Swap readings
also fail closed instead of producing a false green result.

Android process Swap is read from the per-process `TOTAL SWAP (KB)` value emitted by
`dumpsys meminfo <pid>`; it is not labelled as Swap PSS because that field is not
present in the emulator's output.

## Scope

A pass proves the measured x86_64 Android emulator run satisfied these thresholds.
It does not replace a separate test on a physical ARM64 Android phone, nor does it
prove long-session memory behavior beyond the recorded observation window.
