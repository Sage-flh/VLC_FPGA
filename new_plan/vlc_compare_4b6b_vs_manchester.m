%% VLC link simulation: 4B6B+OOK vs Manchester+OOK
% This script builds a framed bitstream, passes it through a noisy VLC-like
% channel, and compares BER/frame success for two line codes.
clear; clc; close all;
rng(20260414);

%% Parameters
cfg.num_frames          = 256;    % SEQ is 8-bit, keep unique sequence IDs
cfg.payload_bytes       = 8;      % fixed payload size per frame
cfg.type_id             = uint8(1);
cfg.sps                 = 8;      % 8x oversampling
cfg.ebn0_db_list        = 0:2:20; % Eb/N0 points for fair coding comparison
cfg.mc_runs             = 12;     % Monte-Carlo runs per Eb/N0 point
cfg.seed_base           = 20260414;
cfg.sync_tol_bits       = 2;      % allowed errors in preamble+SFD
cfg.enable_phase_scan   = true;   % scan sps phases, pick best lock

% Channel model controls
cfg.enable_awgn         = true;
cfg.enable_burst        = false;
cfg.enable_isi          = false;
cfg.burst_start_prob    = 8e-4;   % probability a burst starts at any sample
cfg.burst_len_range     = [8, 40];
cfg.burst_amp           = 1.5;    % additive burst noise amplitude
cfg.isi_h               = [1, 0.28, 0.10];
cfg.ffe_h               = [1, -0.22, 0.06]; % fixed 3-tap FFE

% Frame constants
frm.preamble            = repmat([1 0], 1, 8);      % 16-bit preamble
frm.sfd                 = [1 1 0 1 0 0 1 0];        % 8-bit SFD

%% Build TX stream (common source bits for both schemes)
% TX stream is rebuilt in each Monte-Carlo run.

%% Simulate (two scenarios, aligned with Verilog SNR sweep)
scen(1).name = 'AWGN Only';
scen(1).cfg = cfg;
scen(1).cfg.enable_burst = false;
scen(1).cfg.enable_isi = false;
scen(1).cfg.ffe_h = [1, 0, 0]; % bypass FFE when no ISI

scen(2).name = 'AWGN + Burst';
scen(2).cfg = cfg;
scen(2).cfg.enable_burst = true;
scen(2).cfg.enable_isi = false;
scen(2).cfg.ffe_h = [1, 0, 0]; % bypass FFE when no ISI

nsc = numel(scen);
npt = numel(cfg.ebn0_db_list);
nr = cfg.mc_runs;

ber_stream_4b6b_runs = zeros(nsc, npt, nr);
ber_stream_man_runs  = zeros(nsc, npt, nr);
ber_cond_4b6b_runs = zeros(nsc, npt, nr);
ber_cond_man_runs  = zeros(nsc, npt, nr);
ber_eff_4b6b_runs = zeros(nsc, npt, nr);
ber_eff_man_runs  = zeros(nsc, npt, nr);
fsr_4b6b_runs = zeros(nsc, npt, nr);
fsr_man_runs  = zeros(nsc, npt, nr);
per_4b6b_runs = zeros(nsc, npt, nr);
per_man_runs  = zeros(nsc, npt, nr);
gput_4b6b_runs = zeros(nsc, npt, nr);
gput_man_runs  = zeros(nsc, npt, nr);

for ss = 1:nsc
    fprintf('\n===== Scenario: %s (MC=%d) =====\n', scen(ss).name, nr);
    for ii = 1:npt
        ebn0_db = cfg.ebn0_db_list(ii);
        for rr = 1:nr
            rng(cfg.seed_base + ss*100000 + ii*1000 + rr);
            [tx_bits, tx_db] = build_tx_stream(cfg, frm);

            % 4B6B path
            [rx_bits_4b6b, rx_frames_4b6b, coded_len_4b6b] = run_one_scheme(tx_bits, tx_db, scen(ss).cfg, frm, ebn0_db, "4b6b");
            met4 = calc_metrics(tx_bits, tx_db, rx_bits_4b6b, rx_frames_4b6b);
            ber_stream_4b6b_runs(ss,ii,rr) = met4.ber_stream;
            ber_cond_4b6b_runs(ss,ii,rr) = met4.ber_conditional;
            ber_eff_4b6b_runs(ss,ii,rr) = met4.ber_effective;
            fsr_4b6b_runs(ss,ii,rr) = met4.fsr;
            per_4b6b_runs(ss,ii,rr) = met4.per;
            gput_4b6b_runs(ss,ii,rr) = met4.recovered_payload_bits / coded_len_4b6b;

            % Manchester path
            [rx_bits_man, rx_frames_man, coded_len_man] = run_one_scheme(tx_bits, tx_db, scen(ss).cfg, frm, ebn0_db, "manchester");
            metm = calc_metrics(tx_bits, tx_db, rx_bits_man, rx_frames_man);
            ber_stream_man_runs(ss,ii,rr) = metm.ber_stream;
            ber_cond_man_runs(ss,ii,rr) = metm.ber_conditional;
            ber_eff_man_runs(ss,ii,rr) = metm.ber_effective;
            fsr_man_runs(ss,ii,rr) = metm.fsr;
            per_man_runs(ss,ii,rr) = metm.per;
            gput_man_runs(ss,ii,rr) = metm.recovered_payload_bits / coded_len_man;
        end

        ber_cond_4b6b_m = mean(ber_cond_4b6b_runs(ss,ii,:));
        ber_cond_man_m  = mean(ber_cond_man_runs(ss,ii,:));
        ber_eff_4b6b_m = mean(ber_eff_4b6b_runs(ss,ii,:));
        ber_eff_man_m  = mean(ber_eff_man_runs(ss,ii,:));
        fsr_4b6b_m = mean(fsr_4b6b_runs(ss,ii,:));
        fsr_man_m  = mean(fsr_man_runs(ss,ii,:));
        per_4b6b_m = mean(per_4b6b_runs(ss,ii,:));
        per_man_m  = mean(per_man_runs(ss,ii,:));
        gput_4b6b_m = mean(gput_4b6b_runs(ss,ii,:));
        gput_man_m  = mean(gput_man_runs(ss,ii,:));

        fprintf(['Eb/N0=%2d dB | 4B6B: BERc=%.3e, BERe=%.3e, FSR=%.3f, PER=%.3f, G=%.3e | ' ...
                 'MAN: BERc=%.3e, BERe=%.3e, FSR=%.3f, PER=%.3f, G=%.3e\n'], ...
            ebn0_db, ber_cond_4b6b_m, ber_eff_4b6b_m, fsr_4b6b_m, per_4b6b_m, gput_4b6b_m, ...
            ber_cond_man_m, ber_eff_man_m, fsr_man_m, per_man_m, gput_man_m);
    end
end

%% Export compact MATLAB evidence for thesis
out_dir = fullfile(fileparts(mfilename('fullpath')), 'matlab_results');
if ~exist(out_dir, 'dir')
    mkdir(out_dir);
end

scenario_col = strings(nsc * npt, 1);
ebn0_col = zeros(nsc * npt, 1);
four_fsr_col = zeros(nsc * npt, 1);
four_bere_col = zeros(nsc * npt, 1);
man_fsr_col = zeros(nsc * npt, 1);
man_bere_col = zeros(nsc * npt, 1);
row_idx = 0;
for ss = 1:nsc
    for ii = 1:npt
        row_idx = row_idx + 1;
        scenario_col(row_idx) = string(scen(ss).name);
        ebn0_col(row_idx) = cfg.ebn0_db_list(ii);
        four_fsr_col(row_idx) = mean(fsr_4b6b_runs(ss,ii,:));
        four_bere_col(row_idx) = mean(ber_eff_4b6b_runs(ss,ii,:));
        man_fsr_col(row_idx) = mean(fsr_man_runs(ss,ii,:));
        man_bere_col(row_idx) = mean(ber_eff_man_runs(ss,ii,:));
    end
end
summary_tbl = table(scenario_col, ebn0_col, four_fsr_col, four_bere_col, man_fsr_col, man_bere_col, ...
    'VariableNames', {'Scenario','EbN0_dB','FourB6B_FSR','FourB6B_BERe','Manchester_FSR','Manchester_BERe'});
writetable(summary_tbl, fullfile(out_dir, 'matlab_4b6b_vs_manchester_summary.csv'));

figure('Color', 'w', 'Position', [100 100 980 420]);
for ss = 1:nsc
    subplot(1, nsc, ss);
    fsr_4b6b = squeeze(mean(fsr_4b6b_runs(ss,:,:), 3)).';
    fsr_man  = squeeze(mean(fsr_man_runs(ss,:,:), 3)).';
    plot(cfg.ebn0_db_list, fsr_4b6b, '-o', 'LineWidth', 1.6); hold on;
    plot(cfg.ebn0_db_list, fsr_man,  '-s', 'LineWidth', 1.6);
    grid on; ylim([0 1.05]);
    xlabel('Eb/N0 (dB)'); ylabel('FSR');
    title(scen(ss).name);
    legend('4B6B + OOK', 'Manchester + OOK', 'Location', 'southeast');
end
saveas(gcf, fullfile(out_dir, 'matlab_fsr_awgn_and_burst.png'));

figure('Color', 'w', 'Position', [100 100 980 420]);
for ss = 1:nsc
    subplot(1, nsc, ss);
    ber_eff_4b6b = squeeze(mean(ber_eff_4b6b_runs(ss,:,:), 3)).';
    ber_eff_man  = squeeze(mean(ber_eff_man_runs(ss,:,:), 3)).';
    semilogy(cfg.ebn0_db_list, max(ber_eff_4b6b, 1e-6), '-o', 'LineWidth', 1.6); hold on;
    semilogy(cfg.ebn0_db_list, max(ber_eff_man, 1e-6),  '-s', 'LineWidth', 1.6);
    grid on; xlabel('Eb/N0 (dB)'); ylabel('Effective BER');
    title(scen(ss).name);
    legend('4B6B + OOK', 'Manchester + OOK', 'Location', 'southwest');
end
saveas(gcf, fullfile(out_dir, 'matlab_bere_awgn_and_burst.png'));

%% Plot
for ss = 1:nsc
    ber_cond_4b6b = squeeze(mean(ber_cond_4b6b_runs(ss,:,:), 3)).';
    ber_cond_man  = squeeze(mean(ber_cond_man_runs(ss,:,:), 3)).';
    ber_eff_4b6b = squeeze(mean(ber_eff_4b6b_runs(ss,:,:), 3)).';
    ber_eff_man  = squeeze(mean(ber_eff_man_runs(ss,:,:), 3)).';
    per_4b6b = squeeze(mean(per_4b6b_runs(ss,:,:), 3)).';
    per_man  = squeeze(mean(per_man_runs(ss,:,:), 3)).';
    fsr_4b6b = squeeze(mean(fsr_4b6b_runs(ss,:,:), 3)).';
    fsr_man  = squeeze(mean(fsr_man_runs(ss,:,:), 3)).';
    ber_stream_4b6b = squeeze(mean(ber_stream_4b6b_runs(ss,:,:), 3)).';
    ber_stream_man  = squeeze(mean(ber_stream_man_runs(ss,:,:), 3)).';
    gput_4b6b = squeeze(mean(gput_4b6b_runs(ss,:,:), 3)).';
    gput_man  = squeeze(mean(gput_man_runs(ss,:,:), 3)).';

    figure('Color', 'w');
    semilogy(cfg.ebn0_db_list, ber_cond_4b6b, '-o', 'LineWidth', 1.6); hold on;
    semilogy(cfg.ebn0_db_list, ber_cond_man,  '-s', 'LineWidth', 1.6);
    grid on; xlabel('Eb/N0 (dB)'); ylabel('Conditional Payload BER');
    title(['Conditional BER: ', scen(ss).name]);
    legend('4B6B + OOK', 'Manchester + OOK', 'Location', 'southwest');

    figure('Color', 'w');
    semilogy(cfg.ebn0_db_list, ber_eff_4b6b, '-o', 'LineWidth', 1.6); hold on;
    semilogy(cfg.ebn0_db_list, ber_eff_man,  '-s', 'LineWidth', 1.6);
    grid on; xlabel('Eb/N0 (dB)'); ylabel('Effective Payload BER');
    title(['Effective BER (lost frames counted as errors): ', scen(ss).name]);
    legend('4B6B + OOK', 'Manchester + OOK', 'Location', 'southwest');

    figure('Color', 'w');
    plot(cfg.ebn0_db_list, per_4b6b, '-o', 'LineWidth', 1.6); hold on;
    plot(cfg.ebn0_db_list, per_man,  '-s', 'LineWidth', 1.6);
    grid on; xlabel('Eb/N0 (dB)'); ylabel('PER');
    title(['Packet Error Rate (PER): ', scen(ss).name]);
    legend('4B6B + OOK', 'Manchester + OOK', 'Location', 'southeast');

    figure('Color', 'w');
    plot(cfg.ebn0_db_list, fsr_4b6b, '-o', 'LineWidth', 1.6); hold on;
    plot(cfg.ebn0_db_list, fsr_man,  '-s', 'LineWidth', 1.6);
    grid on; xlabel('Eb/N0 (dB)'); ylabel('Frame Success Rate');
    title(['Frame Success Rate: ', scen(ss).name]);
    legend('4B6B + OOK', 'Manchester + OOK', 'Location', 'southeast');

    figure('Color', 'w');
    semilogy(cfg.ebn0_db_list, ber_stream_4b6b, '-o', 'LineWidth', 1.6); hold on;
    semilogy(cfg.ebn0_db_list, ber_stream_man,  '-s', 'LineWidth', 1.6);
    grid on; xlabel('Eb/N0 (dB)'); ylabel('Raw Stream BER');
    title(['Raw Stream BER: ', scen(ss).name]);
    legend('4B6B + OOK', 'Manchester + OOK', 'Location', 'southwest');

    figure('Color', 'w');
    plot(cfg.ebn0_db_list, gput_4b6b, '-o', 'LineWidth', 1.6); hold on;
    plot(cfg.ebn0_db_list, gput_man,  '-s', 'LineWidth', 1.6);
    grid on; xlabel('Eb/N0 (dB)'); ylabel('Normalized Goodput (payload bits / channel bit)');
    title(['Goodput: ', scen(ss).name]);
    legend('4B6B + OOK', 'Manchester + OOK', 'Location', 'southeast');
end

%% ------------------------ Local functions ------------------------
function [tx_bits, tx_db] = build_tx_stream(cfg, frm)
if cfg.num_frames > 256
    error('cfg.num_frames must be <= 256 because SEQ field is 8-bit.');
end
tx_bits = [];
tx_db.seq = zeros(1, cfg.num_frames, 'uint8');
tx_db.payload = cell(1, cfg.num_frames);

for k = 1:cfg.num_frames
    seq = uint8(k - 1); % unique for up to 256 frames
    payload = randi([0,1], 1, cfg.payload_bytes * 8);
    len_b = uint8_to_bits(uint8(cfg.payload_bytes));
    type_b = uint8_to_bits(cfg.type_id);
    seq_b = uint8_to_bits(seq);
    crc_b = crc8_bits([len_b, type_b, seq_b, payload]);
    frame_bits = [frm.preamble, frm.sfd, len_b, type_b, seq_b, payload, crc_b];

    tx_bits = [tx_bits, frame_bits]; %#ok<AGROW>
    tx_db.seq(k) = seq;
    tx_db.payload{k} = payload;
end
end

function [rx_info_bits, rx_frames, coded_len] = run_one_scheme(tx_bits, tx_db, cfg, frm, ebn0_db, scheme)
[coded_bits, state] = line_encode(tx_bits, scheme);
coded_len = numel(coded_bits);
tx_wave = repelem(double(coded_bits), cfg.sps);
awgn_sigma = awgn_sigma_for_ebn0(tx_wave, numel(tx_bits), ebn0_db);
rx_wave = channel_model(tx_wave, cfg, awgn_sigma);

% Fixed 3-tap FFE
rx_eq = filter(cfg.ffe_h, 1, rx_wave);

if isfield(cfg, 'enable_phase_scan') && cfg.enable_phase_scan
    best_score = -inf;
    best_bits = [];
    best_frames = [];
    for ph = 1:cfg.sps
        rx_coded_bits = oversample_majority_phase(rx_eq, cfg.sps, ph);
        cand_bits = line_decode(rx_coded_bits, scheme, state);
        cand_frames = deframe_and_check(cand_bits, frm, cfg.sync_tol_bits, tx_db);
        score = numel(cand_frames.seq) * 100 - cand_frames.sync_false;
        if score > best_score
            best_score = score;
            best_bits = cand_bits;
            best_frames = cand_frames;
        end
    end
    rx_info_bits = best_bits;
    rx_frames = best_frames;
else
    rx_coded_bits = oversample_majority(rx_eq, cfg.sps);
    rx_info_bits = line_decode(rx_coded_bits, scheme, state);
    rx_frames = deframe_and_check(rx_info_bits, frm, cfg.sync_tol_bits, tx_db);
end
end

function y = channel_model(x, cfg, awgn_sigma)
y = x;
if cfg.enable_isi
    h = cfg.isi_h / sum(cfg.isi_h);
    y = conv(y, h, 'same');
end

if cfg.enable_burst
    n = numel(y);
    i = 1;
    while i <= n
        if rand < cfg.burst_start_prob
            bl = randi(cfg.burst_len_range);
            j = min(n, i + bl - 1);
            y(i:j) = y(i:j) + cfg.burst_amp * randn(1, j - i + 1);
            i = j + 1;
        else
            i = i + 1;
        end
    end
end

if cfg.enable_awgn
    y = y + awgn_sigma * randn(size(y));
end
end

function bits = oversample_majority(x, sps)
n_sym = floor(numel(x) / sps);
x = x(1:n_sym * sps);
xm = reshape(x, sps, n_sym);
bits = sum(xm > 0.5, 1) >= ceil(sps / 2);
bits = double(bits);
end

function bits = oversample_majority_phase(x, sps, phase)
% Majority decision with phase offset: start each symbol window at "phase".
if phase < 1 || phase > sps
    error('phase must be in [1, sps]');
end
n_sym = floor((numel(x) - phase + 1) / sps);
if n_sym <= 0
    bits = zeros(1,0);
    return;
end
start_idx = phase + (0:n_sym-1) * sps;
idx = start_idx.' + (0:sps-1);
idx = idx.';
v = x(idx(:));
xm = reshape(v, sps, n_sym);
bits = sum(xm > 0.5, 1) >= ceil(sps / 2);
bits = double(bits);
end

function [coded, st] = line_encode(info, scheme)
info = double(info(:)).';
switch lower(scheme)
    case "4b6b"
        pad = mod(4 - mod(numel(info),4), 4);
        if pad == 4, pad = 0; end
        info_p = [info, zeros(1, pad)];
        nib = reshape(info_p, 4, []).';
        table = map_4b6b_table();
        idx = bits_matrix_to_uint(nib) + 1;
        coded_m = table(idx, :);
        coded = reshape(coded_m.', 1, []);
        st.pad = pad;
    case "manchester"
        coded = zeros(1, 2 * numel(info));
        coded(1:2:end) = info == 0;
        coded(2:2:end) = info == 1;
        st.pad = 0;
    otherwise
        error('Unknown scheme');
end
end

function info = line_decode(coded, scheme, st)
coded = double(coded(:)).';
switch lower(scheme)
    case "4b6b"
        n = floor(numel(coded) / 6);
        m6 = reshape(coded(1:n*6), 6, []).';
        table = map_4b6b_table();
        out4 = zeros(n, 4);
        for k = 1:n
            d = sum(abs(table - m6(k,:)), 2);
            [~, id] = min(d);
            out4(k,:) = uint_to_bits_n(id - 1, 4);
        end
        info = reshape(out4.', 1, []);
        if st.pad > 0 && numel(info) >= st.pad
            info = info(1:end-st.pad);
        end
    case "manchester"
        n = floor(numel(coded) / 2);
        p = reshape(coded(1:n*2), 2, []).';
        info = zeros(1, n);
        for k = 1:n
            a = p(k,1); b = p(k,2);
            if a == 1 && b == 0
                info(k) = 0;
            elseif a == 0 && b == 1
                info(k) = 1;
            else
                info(k) = b; % invalid pair fallback
            end
        end
    otherwise
        error('Unknown scheme');
end
info = double(info);
end

function rx_frames = deframe_and_check(bits, frm, sync_tol, tx_db)
bits = double(bits(:)).';
pat = [frm.preamble, frm.sfd];
pat_len = numel(pat);
min_tail = 8 + 8 + 8 + 8; % LEN + TYPE + SEQ + CRC

rx_frames.seq = [];
rx_frames.payload = {};
rx_frames.valid = [];
rx_frames.sync_hit = 0;
rx_frames.sync_false = 0;

i = 1;
N = numel(bits);
while i <= N - pat_len - min_tail + 1
    w = bits(i:i+pat_len-1);
    hd = sum(abs(w - pat));
    if hd <= sync_tol
        rx_frames.sync_hit = rx_frames.sync_hit + 1;
        j = i + pat_len;
        if j + 31 > N
            break;
        end
        len_b = bits(j:j+7);     j = j + 8;
        type_b = bits(j:j+7);    j = j + 8; %#ok<NASGU>
        seq_b = bits(j:j+7);     j = j + 8;
        len_val = bits_to_uint(len_b);
        payload_n = len_val * 8;
        if payload_n < 0 || j + payload_n + 8 - 1 > N
            rx_frames.sync_false = rx_frames.sync_false + 1;
            i = i + 1;
            continue;
        end
        payload = bits(j:j+payload_n-1); j = j + payload_n;
        crc_rx = bits(j:j+7);
        crc_cal = crc8_bits([len_b, type_b, seq_b, payload]);
        ok = all(crc_rx == crc_cal);

        if ok
            rx_frames.seq(end+1) = uint8(bits_to_uint(seq_b)); %#ok<AGROW>
            rx_frames.payload{end+1} = payload; %#ok<AGROW>
            rx_frames.valid(end+1) = 1; %#ok<AGROW>
            i = j + 8;
        else
            rx_frames.sync_false = rx_frames.sync_false + 1;
            i = i + 1;
        end
    else
        i = i + 1;
    end
end

% Keep only frames that map to a transmitted sequence index
keep = false(1, numel(rx_frames.seq));
for k = 1:numel(rx_frames.seq)
    keep(k) = double(rx_frames.seq(k)) + 1 <= numel(tx_db.seq);
end
rx_frames.seq = rx_frames.seq(keep);
rx_frames.payload = rx_frames.payload(keep);
rx_frames.valid = rx_frames.valid(keep);
end

function met = calc_metrics(tx_bits, tx_db, rx_bits, rx_frames)
L = min(numel(tx_bits), numel(rx_bits));
met.ber_stream = sum(xor(tx_bits(1:L), rx_bits(1:L))) / L;

% Payload BER: conditional on matched frames, and effective BER including drops.
nfrm = numel(tx_db.seq);
payload_bits_per_frame = zeros(1, nfrm);
for i = 1:nfrm
    payload_bits_per_frame(i) = numel(tx_db.payload{i});
end
total_payload_bits = sum(payload_bits_per_frame);

rx_payload_by_seq = cell(1, nfrm);
matched = false(1, nfrm);
for k = 1:numel(rx_frames.seq)
    seq = double(rx_frames.seq(k)) + 1;
    if seq >= 1 && seq <= nfrm && ~matched(seq)
        rx_payload_by_seq{seq} = rx_frames.payload{k};
        matched(seq) = true;
    end
end

cond_err = 0;
cond_tot = 0;
eff_err = 0;
for i = 1:nfrm
    txp = tx_db.payload{i};
    tx_len = numel(txp);
    if matched(i)
        rxp = rx_payload_by_seq{i};
        m = min(tx_len, numel(rxp));
        cond_err = cond_err + sum(xor(txp(1:m), rxp(1:m)));
        cond_tot = cond_tot + m;
        eff_err = eff_err + sum(xor(txp(1:m), rxp(1:m))) + (tx_len - m);
    else
        eff_err = eff_err + tx_len; % dropped frame -> all payload bits considered lost
    end
end

if cond_tot == 0
    met.ber_conditional = 1;
else
    met.ber_conditional = cond_err / cond_tot;
end

met.ber_effective = eff_err / total_payload_bits;
met.fsr = sum(matched) / nfrm;
met.per = 1 - met.fsr;
met.recovered_payload_bits = cond_tot;
met.total_payload_bits = total_payload_bits;
end

function sigma = awgn_sigma_for_ebn0(tx_wave, n_info_bits, ebn0_db)
% Set AWGN level using Eb/N0 where Eb is per information bit.
samples_per_info_bit = numel(tx_wave) / n_info_bits;
avg_sample_power = mean(tx_wave.^2);
eb = avg_sample_power * samples_per_info_bit;
ebn0_lin = 10^(ebn0_db / 10);
n0 = eb / ebn0_lin;
sigma2 = n0 / 2; % real-valued AWGN
sigma = sqrt(max(sigma2, 0));
end

function b = uint8_to_bits(x)
b = uint_to_bits_n(double(x), 8);
end

function crc_bits = crc8_bits(data_bits)
% CRC-8, polynomial 0x07, init 0x00, no xorout.
poly = uint8(hex2dec('07'));
crc = uint8(0);
for k = 1:numel(data_bits)
    inb = uint8(data_bits(k) ~= 0);
    msb = bitget(crc, 8);
    crc = bitshift(bitand(crc, uint8(127)), 1);
    if xor(msb, inb)
        crc = bitxor(crc, poly);
    end
end
crc_bits = uint_to_bits_n(double(crc), 8);
end

function table = map_4b6b_table()
% Balanced 4B6B table (chosen from 6b codewords with good spacing).
table = [
    0 0 0 1 1 1; % 0
    0 0 1 0 1 1; % 1
    0 0 1 1 0 1; % 2
    0 0 1 1 1 0; % 3
    0 1 0 0 1 1; % 4
    0 1 0 1 0 1; % 5
    0 1 0 1 1 0; % 6
    0 1 1 0 0 1; % 7
    0 1 1 0 1 0; % 8
    0 1 1 1 0 0; % 9
    1 0 0 0 1 1; % A
    1 0 0 1 0 1; % B
    1 0 0 1 1 0; % C
    1 0 1 0 0 1; % D
    1 0 1 0 1 0; % E
    1 0 1 1 0 0  % F
];
% Ensure at least distance-2 code separation (base MATLAB only).
n = size(table, 1);
min_d = inf;
for i = 1:n
    for j = i+1:n
        dij = sum(abs(table(i,:) - table(j,:)));
        if dij < min_d
            min_d = dij;
        end
    end
end
if min_d < 2
    error('4B6B table minimum distance is < 2, please update table.');
end
end

function u = bits_to_uint(b)
b = double(b(:)).';
n = numel(b);
w = 2.^(n-1:-1:0);
u = sum(b .* w);
end

function u = bits_matrix_to_uint(B)
% Each row is an MSB-first binary word.
B = double(B);
n = size(B,2);
w = 2.^(n-1:-1:0);
u = B * w.';
end

function b = uint_to_bits_n(u, n)
u = double(u);
b = zeros(1,n);
for k = 1:n
    shift = n - k;
    b(k) = bitand(floor(u / 2^shift), 1);
end
end
