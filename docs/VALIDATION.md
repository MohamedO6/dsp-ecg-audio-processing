# Validation

Environment: Windows, MATLAB R2025b, Signal Processing Toolbox. Checked on 2026-11-30.

## ECG

- Executed the complete `ECGProject.m` against both bundled records.
- Confirmed both records loaded and filtered samples were finite.
- Generated all ten ECG figures and inspected a waveform comparison.
- The band-power SNR proxy increased by 8.72 dB for record 100 and 8.89 dB for
  record 106. These are the script's spectral proxies, not clean-reference SNR.

## Equalizer

The smoke tests use a test-only prompt driver outside this repository and suppress
speaker playback. The production script remains interactive.

- FIR, Blackman window, order 32, built-in four-second 44.1 kHz chirp, seven preset
  bands, zero-dB gains, and unchanged output rate.
- Butterworth IIR, order 4, two-second 16 kHz stereo tone input, six automatically
  adapted preset bands, mono conversion, and 8 kHz output.
- Assertions check finite audio, output duration, output sample rate, and band
  edges below Nyquist. The default order 512 and every custom configuration are
  not exhaustively tested.

## Format-212 reader

The decoded first sample of each channel of record 100 is checked against its
header: 995 and 1011 ADC units. This covers the second-channel byte-decoding fix.
