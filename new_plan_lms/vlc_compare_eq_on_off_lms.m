%% VLC equalizer comparison: EQ ON vs EQ OFF (LMS/FFE version)
% This MATLAB simulation is aligned with the current Verilog experiment plan:
%   1) fixed SNR=2 dB, sweep several ISI strengths;
%   2) fixed ISI=64/36/12, sweep SNR=2/4/6/8 dB.
% Random hard flips/burst noise are disabled here because the LMS/FFE path is
% intended to compensate soft AWGN + ISI, matching the Verilog records.
clear; clc; close all;
rng(20260414);

%% Common parameters, aligned with Verilog testbench scale
cfg.num_frames          = 120;    % Verilog records use N_FRAMES=120
cfg.payload_bytes       = 1;      % Verilog loopback payload is 1 byte/frame
cfg.type_id             = uint8(1);
cfg.sps                 = 8;
cfg.mc_runs             = 2;
cfg.seed_base           = 20260414;
cfg.sync_tol_bits       = 2;
cfg.enable_phase_scan   = true;
cfg.scheme              = "4b6b";
cfg.eq_taps             = 3;
cfg.eq_train_info_bits  = 4096;
cfg.eq_lms_mu           = 5e-4;
cfg.eq_lms_epochs       = 1;
cfg.eq_use_fixed_taps   = true;   % use Verilog-like trained/frozen taps
cfg.eq_guard_enable     = true;
cfg.eq_guard_thr        = 0.125;  % protect raw samples far enough from 0.5

cfg.enable_awgn         = true;
cfg.enable_burst        = false;
cfg.enable_isi          = true;
cfg.burst_start_prob    = 0;
cfg.burst_len_range     = [8, 40];
cfg.burst_amp           = 0;

frm.preamble            = repmat([1 0], 1, 8);
frm.sfd                 = [1 1 0 1 0 0 1 0];

eqm(1).name = 'LMS OFF'; eqm(1).enable_eq = false;
eqm(2).name = 'LMS ON';  eqm(2).enable_eq = true;

out_dir = fileparts(mfilename('fullpath'));

%% Experiment A: fixed SNR=2 dB, sweep ISI strength
isi_cases = struct( ...
    'name', {'ISI2', 'ISI3', 'ISI4', 'ISI5'}, ...
    'a0',   {64, 64, 64, 64}, ...
    'a1',   {24, 36, 48, 56}, ...
    'a2',   {8,  12, 16, 20});

isi_rows = [];
fprintf('\n===== MATLAB Experiment A: fixed SNR=2 dB, ISI sweep =====\n');
for ii = 1:numel(isi_cases)
    c = isi_cases(ii);
    exp_cfg = cfg;
    exp_cfg.isi_h = double([c.a0, c.a1, c.a2]);
    exp_cfg.eq_fixed_taps = [1, -0.06, 0.02];
    snr_db = 2;

    [off_met, on_met] = run_on_off_point(exp_cfg, frm, eqm, snr_db, ii);
    row = make_result_row(string(c.name), snr_db, c.a0, c.a1, c.a2, off_met, on_met);
    isi_rows = [isi_rows; row]; %#ok<AGROW>

    fprintf('%s A=%d/%d/%d | ON FSR=%.3f BERe=%d ppm | OFF FSR=%.3f BERe=%d ppm\n', ...
        c.name, c.a0, c.a1, c.a2, row.LMS_ON_FSR, row.LMS_ON_BERe_ppm, row.LMS_OFF_FSR, row.LMS_OFF_BERe_ppm);
end
isi_tbl = struct2table(isi_rows);
writetable(isi_tbl, fullfile(out_dir, 'matlab_isi_sweep_results_4b6b_lms_on_off.csv'));

%% Experiment B: fixed ISI=64/36/12, sweep SNR=2/4/6/8 dB
snr_list = [2, 4, 6, 8];
snr_rows = [];
fprintf('\n===== MATLAB Experiment B: fixed ISI=64/36/12, SNR sweep =====\n');
for ii = 1:numel(snr_list)
    snr_db = snr_list(ii);
    exp_cfg = cfg;
    exp_cfg.isi_h = [64, 36, 12];
    exp_cfg.eq_fixed_taps = [1, -0.12, 0.03];

    [off_met, on_met] = run_on_off_point(exp_cfg, frm, eqm, snr_db, 100 + ii);
    row = make_result_row("SNR" + string(snr_db), snr_db, 64, 36, 12, off_met, on_met);
    snr_rows = [snr_rows; row]; %#ok<AGROW>

    fprintf('SNR=%d dB | ON FSR=%.3f BERe=%d ppm | OFF FSR=%.3f BERe=%d ppm\n', ...
        snr_db, row.LMS_ON_FSR, row.LMS_ON_BERe_ppm, row.LMS_OFF_FSR, row.LMS_OFF_BERe_ppm);
end
snr_tbl = struct2table(snr_rows);
writetable(snr_tbl, fullfile(out_dir, 'matlab_snr_sweep_results_4b6b_lms_on_off.csv'));

%% Plots matching the two Verilog record forms
figure('Color','w');
plot(categorical(isi_tbl.CASE), isi_tbl.LMS_OFF_FSR, '-o', 'LineWidth', 1.6); hold on;
plot(categorical(isi_tbl.CASE), isi_tbl.LMS_ON_FSR, '-s', 'LineWidth', 1.6);
grid on; xlabel('ISI case'); ylabel('FSR');
title('MATLAB 4B6B LMS ON/OFF | SNR=2 dB, ISI sweep');
legend('LMS OFF', 'LMS ON', 'Location', 'southeast');

figure('Color','w');
plot(snr_tbl.SNR_DB, snr_tbl.LMS_OFF_FSR, '-o', 'LineWidth', 1.6); hold on;
plot(snr_tbl.SNR_DB, snr_tbl.LMS_ON_FSR, '-s', 'LineWidth', 1.6);
grid on; xlabel('SNR (dB)'); ylabel('FSR');
title('MATLAB 4B6B LMS ON/OFF | fixed ISI=64/36/12, SNR sweep');
legend('LMS OFF', 'LMS ON', 'Location', 'southeast');

fprintf('\nCSV written:\n  %s\n  %s\n', ...
    fullfile(out_dir, 'matlab_isi_sweep_results_4b6b_lms_on_off.csv'), ...
    fullfile(out_dir, 'matlab_snr_sweep_results_4b6b_lms_on_off.csv'));
%% ------------------------ Local functions ------------------------
function [off_met, on_met] = run_on_off_point(cfg, frm, eqm, snr_db, seed_id)
nr = cfg.mc_runs;
acc = repmat(struct('ber_conditional',0, 'ber_effective',0, 'fsr',0, 'per',0, ...
    'recovered_payload_bits',0, 'total_payload_bits',0), 1, numel(eqm));

for qq = 1:numel(eqm)
    for rr = 1:nr
        rng(cfg.seed_base + seed_id*100000 + qq*10000 + rr);
        [tx_bits, tx_db] = build_tx_stream(cfg, frm);
        [rx_bits, rx_frames, ~] = run_one_scheme(tx_bits, tx_db, cfg, frm, snr_db, cfg.scheme, eqm(qq).enable_eq);
        met = calc_metrics(tx_bits, tx_db, rx_bits, rx_frames);

        acc(qq).ber_conditional = acc(qq).ber_conditional + met.ber_conditional;
        acc(qq).ber_effective = acc(qq).ber_effective + met.ber_effective;
        acc(qq).fsr = acc(qq).fsr + met.fsr;
        acc(qq).per = acc(qq).per + met.per;
        acc(qq).recovered_payload_bits = acc(qq).recovered_payload_bits + met.recovered_payload_bits;
        acc(qq).total_payload_bits = acc(qq).total_payload_bits + met.total_payload_bits;
    end
end

for qq = 1:numel(eqm)
    acc(qq).ber_conditional = acc(qq).ber_conditional / nr;
    acc(qq).ber_effective = acc(qq).ber_effective / nr;
    acc(qq).fsr = acc(qq).fsr / nr;
    acc(qq).per = acc(qq).per / nr;
    acc(qq).recovered_payload_bits = acc(qq).recovered_payload_bits / nr;
    acc(qq).total_payload_bits = acc(qq).total_payload_bits / nr;
end

off_met = acc(1);
on_met = acc(2);
end

function row = make_result_row(case_name, snr_db, a0, a1, a2, off_met, on_met)
row.CASE = case_name;
row.SNR_DB = snr_db;
row.ISI_A0 = a0;
row.ISI_A1 = a1;
row.ISI_A2 = a2;
row.LMS_ON_BERc_ppm = round(on_met.ber_conditional * 1e6);
row.LMS_ON_BERe_ppm = round(on_met.ber_effective * 1e6);
row.LMS_ON_FSR = round(on_met.fsr, 3);
row.LMS_OFF_BERc_ppm = round(off_met.ber_conditional * 1e6);
row.LMS_OFF_BERe_ppm = round(off_met.ber_effective * 1e6);
row.LMS_OFF_FSR = round(off_met.fsr, 3);
row.Delta_FSR_ON_minus_OFF = round(on_met.fsr - off_met.fsr, 3);
row.Delta_BERe_OFF_minus_ON_ppm = round((off_met.ber_effective - on_met.ber_effective) * 1e6);
end

function [tx_bits, tx_db] = build_tx_stream(cfg, frm)
if cfg.num_frames > 256
    error('cfg.num_frames must be <= 256 because SEQ field is 8-bit.');
end
tx_bits = [];
tx_db.seq = zeros(1, cfg.num_frames, 'uint8');
tx_db.payload = cell(1, cfg.num_frames);
for k = 1:cfg.num_frames
    seq = uint8(k - 1);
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

function [rx_info_bits, rx_frames, coded_len] = run_one_scheme(tx_bits, tx_db, cfg, frm, ebn0_db, scheme, enable_eq)
[coded_bits, state] = line_encode(tx_bits, scheme);
coded_len = numel(coded_bits);
tx_wave = repelem(double(coded_bits), cfg.sps);
awgn_sigma = awgn_sigma_for_ebn0(tx_wave, numel(tx_bits), ebn0_db);
rx_wave = channel_model(tx_wave, cfg, awgn_sigma);
if enable_eq
    taps = cfg.eq_taps;
    if isfield(cfg, 'eq_use_fixed_taps') && cfg.eq_use_fixed_taps
        w = cfg.eq_fixed_taps;
        if numel(w) ~= taps
            error('cfg.eq_fixed_taps length must match cfg.eq_taps.');
        end
    else
        % Train on an independent sequence to avoid using test data for fitting.
        [tx_train_wave, rx_train_wave] = build_eq_training_pair(cfg, ebn0_db, scheme);
        w = estimate_ffe_lms(rx_train_wave, tx_train_wave, taps, cfg.eq_lms_mu, cfg.eq_lms_epochs);
    end
    rx_sig = filter(w, 1, rx_wave);
    if isfield(cfg, 'eq_guard_enable') && cfg.eq_guard_enable
        raw_confident = abs(rx_wave - 0.5) >= cfg.eq_guard_thr;
        eq_cross_raw = (rx_sig >= 0.5) ~= (rx_wave >= 0.5);
        guard_mask = raw_confident & eq_cross_raw;
        rx_sig(guard_mask) = rx_wave(guard_mask);
    end
else
    rx_sig = rx_wave;
end
if isfield(cfg, 'enable_phase_scan') && cfg.enable_phase_scan
    best_score = -inf; best_bits = []; best_frames = [];
    for ph = 1:cfg.sps
        rx_coded_bits = oversample_majority_phase(rx_sig, cfg.sps, ph);
        cand_bits = line_decode(rx_coded_bits, scheme, state);
        cand_frames = deframe_and_check(cand_bits, frm, cfg.sync_tol_bits, tx_db);
        score = numel(cand_frames.seq) * 100 - cand_frames.sync_false;
        if score > best_score
            best_score = score; best_bits = cand_bits; best_frames = cand_frames;
        end
    end
    rx_info_bits = best_bits; rx_frames = best_frames;
else
    rx_coded_bits = oversample_majority(rx_sig, cfg.sps);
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
    n = numel(y); i = 1;
    while i <= n
        if rand < cfg.burst_start_prob
            bl = randi(cfg.burst_len_range); j = min(n, i + bl - 1);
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
if phase < 1 || phase > sps, error('phase must be in [1, sps]'); end
n_sym = floor((numel(x) - phase + 1) / sps);
if n_sym <= 0, bits = zeros(1,0); return; end
start_idx = phase + (0:n_sym-1) * sps;
idx = start_idx.' + (0:sps-1); idx = idx.';
v = x(idx(:)); xm = reshape(v, sps, n_sym);
bits = sum(xm > 0.5, 1) >= ceil(sps / 2);
bits = double(bits);
end

function [coded, st] = line_encode(info, scheme)
info = double(info(:)).';
switch lower(scheme)
    case "4b6b"
        pad = mod(4 - mod(numel(info),4), 4); if pad == 4, pad = 0; end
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
        if st.pad > 0 && numel(info) >= st.pad, info = info(1:end-st.pad); end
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
                info(k) = b;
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
min_tail = 8 + 8 + 8 + 8;
rx_frames.seq = []; rx_frames.payload = {}; rx_frames.valid = [];
rx_frames.sync_hit = 0; rx_frames.sync_false = 0;
i = 1; N = numel(bits);
while i <= N - pat_len - min_tail + 1
    w = bits(i:i+pat_len-1);
    hd = sum(abs(w - pat));
    if hd <= sync_tol
        rx_frames.sync_hit = rx_frames.sync_hit + 1;
        j = i + pat_len;
        if j + 31 > N, break; end
        len_b = bits(j:j+7); j = j + 8;
        type_b = bits(j:j+7); j = j + 8;
        seq_b = bits(j:j+7); j = j + 8;
        len_val = bits_to_uint(len_b); payload_n = len_val * 8;
        if payload_n < 0 || j + payload_n + 8 - 1 > N
            rx_frames.sync_false = rx_frames.sync_false + 1; i = i + 1; continue;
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
            rx_frames.sync_false = rx_frames.sync_false + 1; i = i + 1;
        end
    else
        i = i + 1;
    end
end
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
nfrm = numel(tx_db.seq);
payload_bits_per_frame = zeros(1, nfrm);
for i = 1:nfrm, payload_bits_per_frame(i) = numel(tx_db.payload{i}); end
total_payload_bits = sum(payload_bits_per_frame);
rx_payload_by_seq = cell(1, nfrm);
matched = false(1, nfrm);
for k = 1:numel(rx_frames.seq)
    seq = double(rx_frames.seq(k)) + 1;
    if seq >= 1 && seq <= nfrm && ~matched(seq)
        rx_payload_by_seq{seq} = rx_frames.payload{k}; matched(seq) = true;
    end
end
cond_err = 0; cond_tot = 0; eff_err = 0;
for i = 1:nfrm
    txp = tx_db.payload{i}; tx_len = numel(txp);
    if matched(i)
        rxp = rx_payload_by_seq{i}; m = min(tx_len, numel(rxp));
        cond_err = cond_err + sum(xor(txp(1:m), rxp(1:m)));
        cond_tot = cond_tot + m;
        eff_err = eff_err + sum(xor(txp(1:m), rxp(1:m))) + (tx_len - m);
    else
        eff_err = eff_err + tx_len;
    end
end
if cond_tot == 0, met.ber_conditional = 1; else, met.ber_conditional = cond_err / cond_tot; end
met.ber_effective = eff_err / total_payload_bits;
met.fsr = sum(matched) / nfrm;
met.per = 1 - met.fsr;
met.recovered_payload_bits = cond_tot;
met.total_payload_bits = total_payload_bits;
end

function sigma = awgn_sigma_for_ebn0(tx_wave, ~, ebn0_db)
% Verilog records use SNR_DB as a sample-domain stress knob rather than a
% strict information-bit Eb/N0.  Use OOK amplitude span to keep MATLAB and
% Verilog pressure levels comparable.
amp = max(tx_wave) - min(tx_wave);
if amp <= 0, amp = 1; end
snr_lin = 10^(ebn0_db / 10);
sigma = (amp / 2) / sqrt(snr_lin);
end

function [tx_train_wave, rx_train_wave] = build_eq_training_pair(cfg, ebn0_db, scheme)
% Independent train sequence for EQ coefficient estimation.
nb = max(cfg.eq_train_info_bits, 64);
train_info = randi([0,1], 1, nb);
[train_coded, ~] = line_encode(train_info, scheme);
tx_train_wave = repelem(double(train_coded), cfg.sps);
awgn_sigma = awgn_sigma_for_ebn0(tx_train_wave, numel(train_info), ebn0_db);
rx_train_wave = channel_model(tx_train_wave, cfg, awgn_sigma);
end

function w = estimate_ffe_lms(rx, desired, taps, mu, epochs)
% LMS-based coefficient estimation for fixed-tap FFE.
rx = double(rx(:));
desired = double(desired(:));
n = numel(rx);
if numel(desired) ~= n || n <= taps
    w = [1, zeros(1, max(taps-1,0))];
    return;
end
if nargin < 4 || isempty(mu), mu = 5e-4; end
if nargin < 5 || isempty(epochs), epochs = 1; end

wcol = zeros(taps,1);
wcol(1) = 1;

for ep = 1:epochs
    for idx = taps:n
        xvec = rx(idx:-1:idx-taps+1);
        yhat = wcol.' * xvec;
        e = desired(idx) - yhat;
        wcol = wcol + mu * e * xvec;
    end
end
w = wcol(:).';
end

function b = uint8_to_bits(x)
b = uint_to_bits_n(double(x), 8);
end

function crc_bits = crc8_bits(data_bits)
poly = uint8(hex2dec('07')); crc = uint8(0);
for k = 1:numel(data_bits)
    inb = uint8(data_bits(k) ~= 0);
    msb = bitget(crc, 8);
    crc = bitshift(bitand(crc, uint8(127)), 1);
    if xor(msb, inb), crc = bitxor(crc, poly); end
end
crc_bits = uint_to_bits_n(double(crc), 8);
end

function table = map_4b6b_table()
table = [
    0 0 0 1 1 1;
    0 0 1 0 1 1;
    0 0 1 1 0 1;
    0 0 1 1 1 0;
    0 1 0 0 1 1;
    0 1 0 1 0 1;
    0 1 0 1 1 0;
    0 1 1 0 0 1;
    0 1 1 0 1 0;
    0 1 1 1 0 0;
    1 0 0 0 1 1;
    1 0 0 1 0 1;
    1 0 0 1 1 0;
    1 0 1 0 0 1;
    1 0 1 0 1 0;
    1 0 1 1 0 0
];
end

function u = bits_to_uint(b)
b = double(b(:)).'; n = numel(b); w = 2.^(n-1:-1:0); u = sum(b .* w);
end

function u = bits_matrix_to_uint(B)
B = double(B); n = size(B,2); w = 2.^(n-1:-1:0); u = B * w.';
end

function b = uint_to_bits_n(u, n)
u = double(u); b = zeros(1,n);
for k = 1:n
    shift = n - k;
    b(k) = bitand(floor(u / 2^shift), 1);
end
end

