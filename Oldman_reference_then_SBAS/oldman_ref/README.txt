Oldman River Dam - reference the unwrapped pairs, then SBAS (F) and terrain correction (G) again

1. Unzip this folder anywhere on the INRS PC (for example next to the old oldman_D_split folder).
2. Make sure no gpt.exe is running.
3. Double-click RUN_REF_F_G.bat.

STEP REF  (Python, a few minutes): subtracts the median of a stable, highly coherent area from each of the 285 unwrapped pairs.
          Copies go to F:\snp\referenced, checks go to F:\snp\referenced_QC. The originals in F:\snp\full are not touched.
STEP F    (SNAP, several hours): SNAPHU import + SBAS with coherence threshold 0.3 -> Stage_F\Oldman_IW2_FULL_SBAS_ref.dim
STEP G    (SNAP): terrain correction 15 m -> Stage_G\Oldman_IW2_FULL_SBAS_ref_TC.dim and .tif

Every message is saved in the logs folder. If it stops, send the logs folder.
