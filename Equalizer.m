% MULTI-BAND SPEECH EQUALIZER — FINAL PRODUCTION VERSION
% Full MATLAB script with automatic saving of all figures as PNG
% Saved in folder: ./outputs/equalizer

clear; close all; clc;

%% =========================================================================
% Auto Save Figures Folder
%% =========================================================================
projectRoot = fileparts(mfilename('fullpath'));
saveFolder = fullfile(projectRoot, 'outputs', 'equalizer');
if ~exist(saveFolder, 'dir')
    mkdir(saveFolder);
end

figCounter = 1;

fprintf('=== MULTI-BAND SPEECH EQUALIZER ===\n\n');

%% =========================================================================
% [1] Audio Input
%% =========================================================================
f = input('Audio file (WAV/MP3; Enter = chirp demo): ', 's');

if isempty(f)
    fs = 44100;
    t = (0:1/fs:4-1/fs)';
    % Logarithmic chirp sweep as demo signal
    x = chirp(t, 20, 4, 20000, 'logarithmic');
    fprintf('Using synthetic demo signal (Chirp Sweep, fs = %d Hz)\n', fs);
else
    if ~isfile(f)
        error('Equalizer:MissingAudio', 'Audio file not found: %s', f);
    end
    [x, fs] = audioread(f);
    if size(x,2) > 1
        x = mean(x,2); % Convert stereo to mono
    end
end

validateattributes(x, {'numeric'}, {'nonempty', 'finite', 'real'});
% Remove DC offset and normalize
x = x - mean(x);
if max(abs(x)) > 0
    x = 0.95 * x / max(abs(x));
end

%% =========================================================================
% [2] Band Configuration
%% =========================================================================
fprintf('\nBand mode: 1 = Preset (7 bands), 2 = Custom (5–10 bands)\n');
md = input('Mode [1]: ');

if isempty(md)
    md = 1;
end

validateattributes(md, {'numeric'}, {'scalar', 'integer', '>=', 1, '<=', 2});
maxFrequency = min(20000, 0.99 * fs/2);

if md == 1
    presetEdges = [0 100 300 800 2000 5000 10000 20000];
    edges = [presetEdges(presetEdges < maxFrequency), maxFrequency];
else
    nb = input('Number of bands (5–10) [5]: ');
    if isempty(nb)
        nb = 5;
    end

    validateattributes(nb, {'numeric'}, {'scalar', 'integer', '>=', 5, '<=', 10});
    edges = zeros(1, nb+1);
    edges(1) = 0;
    edges(end) = maxFrequency;

    fprintf('Enter %d internal edges in Hz:\n', nb-1);
    for k = 2:nb
        while true
            v = input(sprintf('Edge %d (> %.0f Hz): ', k-1, edges(k-1)));
            if isnumeric(v) && isscalar(v) && isreal(v) && v > edges(k-1) && isfinite(v) && v < maxFrequency
                edges(k) = v;
                break;
            else
                fprintf('Invalid edge. Try again.\n');
            end
        end
    end
end

nB = numel(edges) - 1;

%% =========================================================================
% [3] Gains
%% =========================================================================
fprintf('\nEnter gain for each band in dB (Enter = 0)\n');
g_dB = zeros(1, nB);

for k = 1:nB
    while true
        v = input(sprintf('Band %d [%.0f–%.0f Hz]: ', k, edges(k), edges(k+1)));
        if isempty(v)
            v = 0;
        end

        if isnumeric(v) && isscalar(v) && isreal(v) && isfinite(v) && abs(v) <= 20
            g_dB(k) = v;
            break;
        else
            fprintf('Gain must be a scalar within ±20 dB\n');
        end
    end
end

%% =========================================================================
% [4] Filter Type
%% =========================================================================
fprintf('\nFilter Type:\n');
fprintf('1 = FIR\n');
fprintf('2 = IIR Butterworth\n');
fprintf('3 = IIR Chebyshev Type I\n');
fprintf('4 = IIR Chebyshev Type II\n');

ft = input('Type [1]: ');
if isempty(ft)
    ft = 1;
end

validateattributes(ft, {'numeric'}, {'scalar', 'integer', '>=', 1, '<=', 4});

if ft == 1
    fprintf('\nWindow Type:\n');
    fprintf('1 = Hamming\n');
    fprintf('2 = Hanning\n');
    fprintf('3 = Blackman\n');

    ws = input('Window [3]: ');
    if isempty(ws)
        ws = 3;
    end

    wnames = {'hamming','hann','blackman'};
    validateattributes(ws, {'numeric'}, {'scalar', 'integer', '>=', 1, '<=', 3});
    wn = wnames{ws};
    def_ord = 512;
else
    fprintf('\nRecommended IIR order: 3 to 6 (max 8)\n');
    def_ord = 4;
end

ord = input(sprintf('Filter order [%d]: ', def_ord));
if isempty(ord)
    ord = def_ord;
end

validateattributes(ord, {'numeric'}, {'scalar', 'finite', 'real', '>=', 1});
ord = round(ord);

% Force even order for FIR to prevent high-pass design issues
if ft == 1 && mod(ord, 2) ~= 0
    ord = ord + 1;
end

if ft > 1 && ord > 8
    fprintf('IIR order capped to 8 for stability\n');
    ord = 8;
end

%% =========================================================================
% [5] Output Sample Rate
%% =========================================================================
fprintf('\nOutput sample rate:\n');
fprintf('1 = Original (%d Hz)\n', fs);
fprintf('2 = x4 (%d Hz)\n', fs*4);
fprintf('3 = /2 (%d Hz)\n', round(fs/2));

sr = input('Rate [1]: ');
if isempty(sr)
    sr = 1;
end

fs_options = [fs, fs*4, round(fs/2)];
validateattributes(sr, {'numeric'}, {'scalar', 'integer', '>=', 1, '<=', 3});
fs_out = fs_options(sr);

fprintf('\nSummary: %d bands | type %d | order %d | fs_out = %d Hz\n\n', ...
    nB, ft, ord, fs_out);

%% =========================================================================
% [6] Design + Apply Filters
%% =========================================================================
out = zeros(size(x));
Nyq = fs/2;

for k = 1:nB
    fl = edges(k);
    fh = edges(k+1);

    %% Filter Design
    if ft == 1
        % FIR Design
        if fl == 0
            b = fir1(ord, fh/Nyq, 'low', feval(wn, ord+1));
        elseif fh >= fs/2 - 1
            b = fir1(ord, fl/Nyq, 'high', feval(wn, ord+1));
        else
            b = fir1(ord, [fl fh]/Nyq, 'bandpass', feval(wn, ord+1));
        end
        a = 1;

        y = filtfilt(b, 1, x);
    else
        % IIR Design using Zeros, Poles, Gain — then convert to SOS
        Wlo = max(fl/Nyq, 0.0001);
        Whi = min(fh/Nyq, 0.9999);

        if fl <= 0
            switch ft
                case 2
                    [z,p,k_gain] = butter(ord, Whi, 'low');
                case 3
                    [z,p,k_gain] = cheby1(ord, 1, Whi, 'low');
                case 4
                    [z,p,k_gain] = cheby2(ord, 40, Whi, 'low');
            end
        elseif fh >= fs/2 - 1
            switch ft
                case 2
                    [z,p,k_gain] = butter(ord, Wlo, 'high');
                case 3
                    [z,p,k_gain] = cheby1(ord, 1, Wlo, 'high');
                case 4
                    [z,p,k_gain] = cheby2(ord, 40, Wlo, 'high');
            end
        else
            switch ft
                case 2
                    [z,p,k_gain] = butter(ord, [Wlo Whi], 'bandpass');
                case 3
                    [z,p,k_gain] = cheby1(ord, 1, [Wlo Whi], 'bandpass');
                case 4
                    [z,p,k_gain] = cheby2(ord, 40, [Wlo Whi], 'bandpass');
            end
        end

        % SOS for numerically stable filtering
        [sos, g] = zp2sos(z, p, k_gain);
        y = filtfilt(sos, g, x);

        % Convert to TF only for plotting
        [b, a] = zp2tf(z, p, k_gain);
    end

    %% Apply Gain
    out = out + 10^(g_dB(k)/20) * y;

    %% Per-Band Figure
    fh_band = figure('Name', sprintf('Band %d', k), 'NumberTitle', 'off');

    % Compute frequency response BEFORE plotting
    [H, w_plot] = freqz(b, a, 2048, fs);
    mag_plot = 20*log10(abs(H) + eps);
    phase_plot = unwrap(angle(H)) * 180/pi;

    subplot(2,3,1)
    plot(w_plot, mag_plot, 'LineWidth', 1.2);
    grid on
    title('Magnitude Response')
    xlabel('Frequency (Hz)')
    ylabel('Magnitude (dB)')

    subplot(2,3,2)
    plot(w_plot, phase_plot, 'LineWidth', 1.2);
    grid on
    title('Phase Response')
    xlabel('Frequency (Hz)')
    ylabel('Phase (deg)')

    subplot(2,3,3)
    imp = [1; zeros(255,1)];
    hi = filter(b, a, imp);
    stem(0:length(hi)-1, hi, 'filled');
    grid on
    title('Impulse Response')
    xlabel('Samples')
    ylabel('Amplitude')

    subplot(2,3,4)
    stp = ones(256,1);
    hs = filter(b, a, stp);
    plot(0:length(hs)-1, hs, 'LineWidth', 1.2);
    grid on
    title('Step Response')
    xlabel('Samples')
    ylabel('Amplitude')

    subplot(2,3,5)
    zplane(b, a)
    title('Pole-Zero Plot')

    subplot(2,3,6)
    plot(w_plot, mag_plot, 'LineWidth', 1.2);
    grid on
    xlim([max(0, fl-500), min(Nyq, fh+500)])
    title('Zoomed Response')
    xlabel('Frequency (Hz)')
    ylabel('Magnitude (dB)')

    sgtitle(sprintf('Band %d: %.0f – %.0f Hz', k, fl, fh));

    exportgraphics(fh_band, fullfile(saveFolder, ...
        sprintf('%02d_Band_%d_Filter_Analysis.png', figCounter, k)), ...
        'Resolution', 300);

    figCounter = figCounter + 1;
end

%% =========================================================================
% Final Comparison Figure
%% =========================================================================
% Remove DC offset and normalize output
out = out - mean(out);
if max(abs(out)) > 0
    out = out * (0.95 / max(abs(out)));
end

fh_final = figure('Name', 'Before vs After', 'NumberTitle', 'off');

subplot(2,2,1)
plot(x, 'LineWidth', 1);
grid on
title('Original Signal')
xlabel('Samples')
ylabel('Amplitude')

subplot(2,2,2)
plot(out, 'LineWidth', 1);
grid on
title('Equalized Signal')
xlabel('Samples')
ylabel('Amplitude')

subplot(2,2,3)
pwelch(x, [], [], [], fs)
title('Original PSD')

subplot(2,2,4)
pwelch(out, [], [], [], fs)
title('Equalized PSD')

sgtitle('Before vs After Comparison');

exportgraphics(fh_final, fullfile(saveFolder, ...
    sprintf('%02d_Before_After_Comparison.png', figCounter)), ...
    'Resolution', 300);

%% =========================================================================
% Output Audio
%% =========================================================================
switch sr
    case 2
        x_out = resample(out, 4, 1);
    case 3
        x_out = resample(out, 1, 2);
    otherwise
        x_out = out;
end

fname = fullfile(saveFolder, sprintf('equalised_%dHz.wav', fs_out));
audiowrite(fname, x_out, fs_out);

fprintf('\nSaved audio file: %s\n', fname);
fprintf('Saved figures folder: %s\n', saveFolder);

soundsc(x_out, fs_out);
fprintf('\nDone.\n');