# oldman-river-dam-snap
Oldman River Dam (Alberta): ESA SNAP gpt graphs and batch files for Sentinel-1 phase linking and SBAS

**Author:** Abayomi Glory Kehinde (INRS, 2026)

Sentinel-1 IW SLC, descending relative orbit 71, sub-swath IW2, VV, bursts 1–2, 144 dates from 2017-02-26 to
2021-12-14, reference date 2017-05-21. Processed with ESA SNAP 14.0.2: every step after Stage A was run with gpt
(SNAP's Graph Processing Tool) from a graph file (`.xml`) started by a Windows batch file (`.bat`).

## Run order

| Order | Folder | Steps |
|---|---|---|
| 1 | `Oldman_StageA_orbit_split` | Stage A: Apply Orbit File + TOPSAR-Split (IW2, VV, bursts 1–2) for each scene. Stage A was run in SNAP Desktop; these two files do the same step with gpt and the same settings. |
| 2 | `Oldman_split_B1_B2` | B1: Back-Geocoding of the 144 dates to the 21 May 2017 reference |
| 3 | `Oldman_restart_from_D` | G1–G3: Enhanced Spectral Diversity, Deburst and Subset, run in three groups of 48 secondary dates (each with the reference); STACK: Band Merge into one 144-date stack; C: Phase Linking; D1: interferograms (285 pairs); D2: Goldstein filtering; E1/E2: SNAPHU export and unwrapping; F/G: SBAS and terrain correction |
| 4 | `Oldman_reference_then_SBAS` | REF: Python reference-area correction of the unwrapped pairs; F: SNAPHU import and SBAS (coherence threshold 0.3); G: terrain correction |
| 5 | `Oldman_masked_velocity_5m` | Quality mask (fraction of pairs used, temporal coherence) and terrain correction at 5 m, UTM 12N and WGS84, whole area and dam box |
| 6 | `Oldman_TC_5m_3bands_DAM_v2` | Terrain correction at 5 m of velocity, velocity uncertainty and temporal coherence, whole area and dam box |
| 7 | `Oldman_S48_phase_linking_run` | Rerun with 48 dates (every third date, 93 pairs) and phase linking, through SBAS and the masked 5 m velocity |

The `logs` folders hold the gpt messages of the runs. Paths in the files are those of the processing computer;
edit them before running. The Windows user name in the gpt path was replaced with a placeholder.
