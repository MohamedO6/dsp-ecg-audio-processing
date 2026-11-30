% ECG SIGNAL DENOISING FOR TELEMEDICINE APPLICATIONS
% All generated figures are automatically saved as PNG files
% in folder: ./outputs/ecg

clear; close all; clc;
%% =========================================================================
% Auto Save Figures Folder
%% =========================================================================
projectRoot = fileparts(mfilename('fullpath'));
saveFolder = fullfile(projectRoot, 'outputs', 'ecg');
if ~exist(saveFolder, 'dir')
    mkdir(saveFolder);
end
figCounter = 1;

fprintf('=== DSP Project: ECG Denoising ===\n');

%% =========================================================================
% SECTION 1 — Load ECG Data
%% =========================================================================
fs    = 360;
seg_s = 10;
N_seg = seg_s * fs;

ECG     = struct();
records = {'100', '106'};

for r = 1:2
    rec = records{r};
    recordPath = fullfile(projectRoot, 'data', 'mit-bih', rec);
    try
        [ch1, ~] = load_mitbih(recordPath);
        ecg_raw  = double(ch1(1:N_seg)) / 200;
        fprintf('Loaded record %s\n', rec);
    catch loadError
        warning('ECG:DataFallback', '%s', loadError.message);
        fprintf('Record %s not found — using synthetic ECG\n', rec);
        ecg_raw = synthetic_ecg(fs, seg_s, (r-1)*30) / 200;
    end

    % Remove DC offset to ensure accurate power calculations
    ecg_raw = ecg_raw - mean(ecg_raw);

    ECG(r).raw  = ecg_raw(:);
    ECG(r).name = ['Record ' rec];
    ECG(r).t    = (0:N_seg-1)' / fs;
end

%% =========================================================================
% SECTION 2 — Signal Characterisation
%% =========================================================================
figure('Name','Signal Overview','NumberTitle','off','Position',[50 50 1400 700]);

for r = 1:2
    sig = ECG(r).raw;
    t   = ECG(r).t;

    subplot(2,3,(r-1)*3+1)
    plot(t, sig, 'b', 'LineWidth', 0.7); grid on
    xlabel('Time (s)'); ylabel('mV')
    title([ECG(r).name ' Raw ECG'])
    xlim([0 seg_s])

    subplot(2,3,(r-1)*3+2)
    N = length(sig);
    X = abs(fft(sig))/N;
    X = X(1:floor(N/2)+1);
    X(2:end-1) = 2*X(2:end-1);
    f_ax = (0:floor(N/2))*fs/N;

    plot(f_ax, 20*log10(X+eps), 'r', 'LineWidth', 0.8); grid on
    xlabel('Frequency (Hz)'); ylabel('dB')
    title('Magnitude Spectrum')
    xlim([0 180])
    xline(0.5,'--k','0.5 Hz')
    xline(50,'--m','50 Hz')
    xline(100,'--g','100 Hz')

    subplot(2,3,(r-1)*3+3)
    [Pxx, fw] = pwelch(sig, hann(512), 256, 512, fs);
    semilogy(fw, Pxx, 'LineWidth', 1.0); grid on
    xlabel('Frequency (Hz)'); ylabel('mV^2/Hz')
    title('Welch PSD')
    xlim([0 180])
end

sgtitle('Signal Characterisation', 'FontWeight', 'bold');

exportgraphics(gcf, fullfile(saveFolder, ...
    sprintf('%02d_Signal_Characterisation.png', figCounter)), ...
    'Resolution', 300);
figCounter = figCounter + 1;

%% =========================================================================
% SECTION 3 — Filter Design
%% =========================================================================
fprintf('\n--- Designing filters ---\n');

% Filter 1: FIR High-Pass (Hamming window, order 300)
% Chosen for linear phase — preserves P-wave morphology and PR-interval timing
b_hp = fir1(300, 0.5/(fs/2), 'high', hamming(301));
a_hp = 1;

% Filter 2: IIR Notch at 50 Hz (Q = 100 for sharper rejection)
% IIR notch is efficient — achieves deep null with only 2nd-order transfer function
[b_not, a_not] = iirnotch(50/(fs/2), (50/(fs/2))/100);

% Filter 3: IIR Butterworth Low-Pass, order 8 (increased for better EMG attenuation)
% Maximally flat passband preserves QRS amplitude; order 8 gives -160 dB/decade roll-off
[b_lp, a_lp] = butter(8, 100/(fs/2), 'low');

fprintf('Filter 1: FIR High-Pass (0.5 Hz) — Hamming window, order 300\n');
fprintf('Filter 2: IIR Notch (50 Hz) — Q = 100\n');
fprintf('Filter 3: IIR Butterworth Low-Pass (100 Hz) — order 8\n');

%% =========================================================================
% SECTION 4 — Filter Analysis
%% =========================================================================
filts(1).b    = b_hp;
filts(1).a    = a_hp;
filts(1).name = 'FIR High-Pass (0.5 Hz)';
filts(1).zoom = [0 5];

filts(2).b    = b_not;
filts(2).a    = a_not;
filts(2).name = 'IIR Notch (50 Hz)';
filts(2).zoom = [45 55];

filts(3).b    = b_lp;
filts(3).a    = a_lp;
filts(3).name = 'IIR Low-Pass (100 Hz)';
filts(3).zoom = [70 170];

for k = 1:3
    analyze_filter_and_save( ...
        filts(k).b, ...
        filts(k).a, ...
        filts(k).name, ...
        fs, ...
        filts(k).zoom, ...
        saveFolder, ...
        figCounter, ...
        k);
    figCounter = figCounter + 1;
end

%% =========================================================================
% SECTION 5 — Apply Filters + SNR Analysis
%% =========================================================================
fprintf('\n--- Filtering ECG records ---\n');
fprintf('\n=======================================================\n');
fprintf('              SNR ANALYSIS RESULTS\n');
fprintf('=======================================================\n');

for r = 1:2
    sig = ECG(r).raw;
    t   = ECG(r).t;

    % --- Sequential zero-phase filtering ---
    s1 = filtfilt(b_hp,  a_hp,  sig);   % Stage 1: remove baseline wander (FIR)
    s2 = filtfilt(b_not, a_not, s1);    % Stage 2: remove 50 Hz interference
    s3 = filtfilt(b_lp,  a_lp,  s2);   % Stage 3: remove EMG noise

    ECG(r).clean = s3;

    % Discard first and last 2 seconds to avoid filter edge transients
    % (FIR order 300 => group delay = 150 samples = ~0.42 s; 2 s margin is safe)
    discard_samples = fs * 2;
    safe_zone = (discard_samples : (length(sig) - discard_samples));

    % -----------------------------------------------------------------
    % BAND-POWER SNR PROXY (no clean reference available)
    % Signal power  = integrated PSD in the clean ECG band (0.5–100 Hz)
    % Noise power   = sum of three interference band powers:
    %                 baseline wander : 0–0.5 Hz
    %                 power-line      : 49.5–50.5 Hz
    %                 EMG             : 120–150 Hz  (pure noise, no ECG content)
    % -----------------------------------------------------------------
    nfft = 1024;
    [P_raw, fw] = pwelch(sig(safe_zone), hann(nfft), nfft/2, nfft, fs);
    [P_cln, ~]  = pwelch(s3(safe_zone),  hann(nfft), nfft/2, nfft, fs);

    df = fw(2) - fw(1);   % frequency resolution (Hz/bin)

    % Numerical integration of PSD over a frequency band
    band_power = @(P, f_lo, f_hi) sum(P(fw >= f_lo & fw <= f_hi)) * df;

    % Signal band
    P_sig_raw = band_power(P_raw, 0.5,  100);
    P_sig_cln = band_power(P_cln, 0.5,  100);

    % Noise bands
    P_bw_raw  = band_power(P_raw, 0,    0.5);    % baseline wander
    P_bw_cln  = band_power(P_cln, 0,    0.5);

    P_pl_raw  = band_power(P_raw, 49.5, 50.5);   % power-line
    P_pl_cln  = band_power(P_cln, 49.5, 50.5);

    P_emg_raw = band_power(P_raw, 120,  150);    % EMG (pure noise sub-band)
    P_emg_cln = band_power(P_cln, 120,  150);

    % Total noise power
    P_noise_raw = P_bw_raw + P_pl_raw + P_emg_raw;
    P_noise_cln = P_bw_cln + P_pl_cln + P_emg_cln;

    % SNR in dB  (10*log10 because we are working with power, not amplitude)
    SNR_raw = 10 * log10(P_sig_raw / P_noise_raw);
    SNR_cln = 10 * log10(P_sig_cln / P_noise_cln);
    SNR_imp = SNR_cln - SNR_raw;

    % Per-band noise reduction
    NR_bw  = 10 * log10(P_bw_raw  / (P_bw_cln  + eps));
    NR_pl  = 10 * log10(P_pl_raw  / (P_pl_cln  + eps));
    NR_emg = 10 * log10(P_emg_raw / (P_emg_cln + eps));

    % --- Print results to terminal ---
    fprintf('\n--- %s ---\n', ECG(r).name);
    fprintf('  Signal band power (0.5–100 Hz):\n');
    fprintf('    Raw     : %.4f mV^2\n', P_sig_raw);
    fprintf('    Filtered: %.4f mV^2\n', P_sig_cln);
    fprintf('\n  Noise band powers:\n');
    fprintf('    Baseline wander  (0–0.5 Hz)   : raw = %.4e | filtered = %.4e | reduced by %.1f dB\n', ...
            P_bw_raw,  P_bw_cln,  NR_bw);
    fprintf('    Power-line       (49.5–50.5 Hz): raw = %.4e | filtered = %.4e | reduced by %.1f dB\n', ...
            P_pl_raw,  P_pl_cln,  NR_pl);
    fprintf('    EMG              (120–150 Hz)  : raw = %.4e | filtered = %.4e | reduced by %.1f dB\n', ...
            P_emg_raw, P_emg_cln, NR_emg);
    fprintf('\n  %-30s %8.2f dB\n', 'SNR (before filtering):', SNR_raw);
    fprintf('  %-30s %8.2f dB\n', 'SNR (after  filtering):', SNR_cln);
    fprintf('  %-30s %8.2f dB  <-- improvement\n', 'SNR improvement:', SNR_imp);
    fprintf('-------------------------------------------------------\n');

    %% ── Time-domain comparison ──────────────────────────────────────────
    figure('Name',[ECG(r).name ' Waveform'],'NumberTitle','off');

    subplot(2,1,1)
    plot(t, sig, 'LineWidth', 0.8); grid on
    title('Raw ECG')
    xlabel('Time (s)'); ylabel('mV')

    subplot(2,1,2)
    plot(t, s3, 'LineWidth', 0.8); grid on
    title('Filtered ECG')
    xlabel('Time (s)'); ylabel('mV')

    sgtitle([ECG(r).name ' Before vs After']);

    exportgraphics(gcf, fullfile(saveFolder, ...
        sprintf('%02d_%s_Waveform.png', figCounter, strrep(ECG(r).name,' ','_'))), ...
        'Resolution', 300);
    figCounter = figCounter + 1;

    %% ── PSD comparison ──────────────────────────────────────────────────
    figure('Name',[ECG(r).name ' PSD'],'NumberTitle','off');

    [P_raw_plot, fw_plot] = pwelch(sig, hann(512), 256, 512, fs);
    [P_cln_plot, ~]       = pwelch(s3,  hann(512), 256, 512, fs);

    subplot(1,2,1)
    semilogy(fw_plot, P_raw_plot, fw_plot, P_cln_plot, 'LineWidth', 1.1); grid on
    legend('Raw','Filtered')
    title('Welch PSD')
    xlabel('Hz')

    subplot(1,2,2)
    plot(fw_plot, 10*log10(P_raw_plot+eps), fw_plot, 10*log10(P_cln_plot+eps), 'LineWidth', 1.1); grid on
    legend('Raw','Filtered')
    title('PSD in dB')
    xlabel('Hz')

    sgtitle([ECG(r).name ' PSD Comparison']);

    exportgraphics(gcf, fullfile(saveFolder, ...
        sprintf('%02d_%s_PSD.png', figCounter, strrep(ECG(r).name,' ','_'))), ...
        'Resolution', 300);
    figCounter = figCounter + 1;

    %% ── Spectrogram ─────────────────────────────────────────────────────
    figure('Name',[ECG(r).name ' Spectrogram'],'NumberTitle','off');

    subplot(1,2,1)
    spectrogram(sig, hann(256), 200, 256, fs, 'yaxis')
    title('Raw ECG')

    subplot(1,2,2)
    spectrogram(s3, hann(256), 200, 256, fs, 'yaxis')
    title('Filtered ECG')

    sgtitle([ECG(r).name ' Spectrogram Comparison']);

    exportgraphics(gcf, fullfile(saveFolder, ...
        sprintf('%02d_%s_Spectrogram.png', figCounter, strrep(ECG(r).name,' ','_'))), ...
        'Resolution', 300);
    figCounter = figCounter + 1;
end

fprintf('\n=======================================================\n');
fprintf('All figures saved in: %s\n', saveFolder);
fprintf('Done.\n');

%% =========================================================================
% HELPER FUNCTIONS
%% =========================================================================

function analyze_filter_and_save(b, a, name, fs, zoom_range, saveFolder, figCounter, idx)
    [H, w] = freqz(b, a, 4096, fs);
    Hdb = 20*log10(abs(H)+eps);
    Hph = unwrap(angle(H))*180/pi;
    h_imp = impz(b, a, 300);
    h_stp = cumsum(h_imp);

    figure('Name', name, 'NumberTitle', 'off', 'Position', [60 60 1200 750]);

    subplot(2,3,1)
    plot(w, Hdb, 'LineWidth', 1.2); grid on
    title('Magnitude Response')
    xlabel('Hz')

    subplot(2,3,2)
    plot(w, Hph, 'LineWidth', 1.2); grid on
    title('Phase Response')
    xlabel('Hz')

    subplot(2,3,3)
    stem(h_imp, 'filled'); grid on
    title('Impulse Response')

    subplot(2,3,4)
    plot(h_stp, 'LineWidth', 1.2); grid on
    title('Step Response')

    subplot(2,3,5)
    zplane(b,a)
    title('Pole-Zero Plot')

    subplot(2,3,6)
    plot(w, Hdb, 'LineWidth', 1.2); grid on
    xlim(zoom_range)
    title('Zoomed Compliance')

    sgtitle(name, 'FontWeight', 'bold');

    exportgraphics(gcf, fullfile(saveFolder, ...
        sprintf('%02d_Filter_%d_Analysis.png', figCounter, idx)), ...
        'Resolution', 300);
end

function [ecg1, ecg2] = load_mitbih(rec)
    fid = fopen([rec '.dat'], 'rb');
    if fid == -1
        error('Cannot open file');
    end
    raw = fread(fid, Inf, 'uint8=>uint8');
    fclose(fid);

    nt  = floor(length(raw) / 3);
    raw = reshape(raw(1:nt*3), 3, nt);

    % MIT-BIH Format 212 decoding
    sA = double(raw(1,:)) + double(bitand(raw(2,:), uint8(15))) * 256;
    sB = double(raw(3,:)) + double(bitand(bitshift(raw(2,:), -4), uint8(15))) * 256;

    % Two's complement correction (12-bit signed)
    sA(sA >= 2048) = sA(sA >= 2048) - 4096;
    sB(sB >= 2048) = sB(sB >= 2048) - 4096;

    ecg1 = sA(:);
    ecg2 = sB(:);
end

function ecg = synthetic_ecg(fs, dur, extra_noise)
    if nargin < 3
        extra_noise = 0;
    end

    t  = (0:1/fs:dur-1/fs)';
    N  = length(t);
    bp = round(fs * 60 / 75);
    tp = (0:bp-1)' / fs;

    G    = @(t0,a,s) a * exp(-((tp-t0).^2)/(2*s^2));
    tmpl = G(-.08,.25,.025) + G(0,-.10,.020) + G(.02,1.6,.010) + ...
           G(.04,-.20,.015) + G(.10,.35,.030);

    ecg_c = zeros(N,1);
    for k = 0:floor(N/bp)-1
        idx = k*bp + (1:bp);
        idx = idx(idx <= N);
        ecg_c(idx) = ecg_c(idx) + tmpl(1:length(idx));
    end

    rng(42)
    ecg = ecg_c*200 + 80*sin(2*pi*0.25*t) + 50*sin(2*pi*50*t) + ...
          15*randn(N,1) + extra_noise*sin(2*pi*2.3*t);
end