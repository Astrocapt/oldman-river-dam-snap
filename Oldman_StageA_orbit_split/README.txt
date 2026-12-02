Stage A - Apply Orbit File + TOPSAR-Split (every scene)

Stage A of this study was run in SNAP Desktop, not with gpt. StageA_Orbit_Split.xml and
RUN_StageA_Orbit_Split.bat do the same step with gpt and the same settings:
  Apply Orbit File: Sentinel Precise (Auto Download), polynomial degree 3, continue on fail = false
  TOPSAR-Split:     sub-swath IW2, polarisation VV, bursts 1 to 2
Each scene is written as <scene name>_Orb.dim in the Stage_A folder, which is the input of
Oldman_split_B1_B2/Oldman_B1_BackGeocoding_144dates.xml.
