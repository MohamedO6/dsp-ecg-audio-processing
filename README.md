# ECG Denoising & Multi-Band Audio Equalizer

Two MATLAB signal-processing projects developed for **CIE247 - Digital Signal
Processing**, Zewail City of Science and Technology, Spring 2026.

| ECG denoising | Audio equalization |
| --- | --- |
| ![Raw and filtered ECG](docs/figures/05_Record_100_Waveform.png) | ![Audio before and after equalization](docs/figures/08_Before_After_Comparison.png) |

## What it does

- **ECG:** reads MIT-BIH records 100 and 106, then applies a 0.5 Hz FIR high-pass,
  50 Hz notch, and 100 Hz Butterworth low-pass filter with zero-phase filtering.
  Exports time-domain comparisons, Welch PSDs, spectrograms, and filter responses.
- **Equalizer:** configurable preset or 5-10 custom bands, gains from -20 to +20 dB,
  FIR windows or Butterworth/Chebyshev IIR filters, and original, 4x, or half-rate
  output audio. Preset band edges adapt to the input sample rate.

## Requirements

- MATLAB with **Signal Processing Toolbox**.
- MATLAB R2025b is the validation environment; `exportgraphics` requires R2020a+.
- No WFDB add-on is needed for the included format-212 ECG records.

## Run

Clone this repository, open its folder in MATLAB, and run:

```matlab
ECGProject
```

For the interactive equalizer:

```matlab
Equalizer
```

Press Enter at each prompt for a four-second synthetic chirp demo with default
FIR settings and zero-dB gains. To process your own audio, enter a WAV/MP3 path
at the first prompt. The script plays and saves the processed audio.

Outputs are written to `outputs/ecg/` and `outputs/equalizer/`, beside the scripts,
regardless of the current working folder. A missing or unreadable ECG record
produces a warning and uses a synthetic example.

## Repository guide

| Path | Contents |
| --- | --- |
| `ECGProject.m` | ECG loading, filtering, analysis, and figure export |
| `Equalizer.m` | Interactive multi-band audio processing |
| `data/mit-bih/` | Two sample records, headers, annotations, and attribution |
| `docs/dsp-report.pdf` | Original course report |
| `docs/figures/` | Selected recorded results and filter analyses |
| `docs/VALIDATION.md` | Checks performed for this repository |

## Interpreting the results

The ECG console's SNR values are **band-power proxies**, calculated without a clean
reference signal. The signal and interference bands overlap around 50 Hz, so these
numbers should not be interpreted as reference-based reconstruction SNR.
The equalizer normalizes output peaks, so gain changes are relative across bands.
`filtfilt` processes offline and squares the single-pass magnitude response shown
in the filter-design plots. It is not a real-time implementation.

The archived audio recording and generated WAV from the original ZIP are omitted;
the built-in chirp makes the equalizer runnable without a separate audio download.

## Reproducibility

Generated files go under `outputs/` and are ignored by Git. Run complete scripts
so their project paths are initialized. Original course reports are preserved;
they describe the submitted version and may differ from the corrected code.

## Credits

Original project contributors: **Mazen Adel, Mohamed Tamer, Ahmed Akef**.

The included ECG data originate from the MIT-BIH Arrhythmia Database. See
[data attribution and license](data/mit-bih/README.md). No new software license
has been assigned to the project source or original report.
