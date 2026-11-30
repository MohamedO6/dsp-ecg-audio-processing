# Repository preparation changes

- Organized data, reports, and figures into separate folders.
- Made file paths relative to the scripts, and placed generated outputs in an ignored folder.
- Corrected the WFDB format-212 decoder: the second channel's low byte was added twice.
- Preserved the first-channel ECG filtering workflow and original report credits.
- Exposed the cause when loading ECG data falls back to synthetic data.
- Adapted equalizer preset edges to the input Nyquist frequency and validated menu values,
  filter order, custom edges, and gain inputs.
- Replaced the fixed recording dependency with the existing built-in chirp demo.
- Documented dataset attribution and the limitations of the band-power SNR proxy.
