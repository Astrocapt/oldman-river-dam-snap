Oldman River Dam - S48 run (48 dates, phase linking active)

1. Close SNAP. Make sure no gpt.exe is running.
2. Double-click RUN_S48_FULL.bat. Expected total time: roughly 8-10 hours (unwrapping and SBAS are the long steps).
3. If it stops, send the logs folder. To resume, set START at the top of the .bat to the failed step.

S48_dates.txt  the 48 dates (every 3rd of the 144, including the reference 21May2017)
S48_pairs.txt  the 93 interferometric pairs (each date with the next two)

Results (new folders, nothing from the 144-date run is overwritten):
  Stage_C48  phase-linked stack (+ tempCoh band from phase linking)
  Stage_D48  interferograms, filtered interferograms
  Stage_F48  SBAS result
  Stage_G48  masked velocity, 5 m, UTM 12N and WGS84, whole area and dam box (_DAM)
  ArcGIS bands: 1 velocity_masked 2 velocity 3 velocity_uncertainty 4 temporal_coherence 5 frac_pairs_used 6 mean_coherence
