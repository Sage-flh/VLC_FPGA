%% VLC equalizer comparison: EQ ON vs EQ OFF (based on existing script)
% Keep original file unchanged. This script compares fixed 3-tap FFE on/off.
clear; clc; close all;
rng(20260414);

%% Parameters
cfg.num_frames          = 256;    % SEQ is 8-bit
cfg.payload_bytes       = 8;
cfg.type_id             = uint8(1);
cfg.sps                 = 8;
cfg.ebn0_db_list        = 0:2:20;
cfg.mc_runs             = 12;
cfg.seed_base           = 20260414;
cfg.sync_tol_bits       = 2;
cfg.enable_phase_scan   = true;
cfg.scheme              = "4b6b"; % main method; change to "manchester" if needed
cfg.eq_solver           = "mmse"; % "ls" or "mmse"
cfg.eq_taps             = 3;      % fixed 3-tap FFE
cfg.eq_mmse_lambda      = 1e-2;   % only used in mmse mode
cfg.eq_train_info_bits  = 16384;  % independent training length (info bits)

% Channel model
cfg.enable_awgn         = true;
cfg.enable_burst        = true;
cfg.enable_isi          = true;
cfg.burst_start_prob    = 2e-4;
cfg.burst_len_range     = [8, 40];
cfg.burst_amp           = 0.8;
cfg.isi_h               = [1, 0.55, 0.25];
cfg.ffe_h               = [1, -0.22, 0.06];

frm.preamble            = repmat([1 0], 1, 8);
frm.sfd                 = [1 1 0 1 0 0 1 0];

%% Scenarios
scen(1).name = 'AWGN + ISI';
scen(1).cfg = cfg; scen(1).cfg.enable_burst = false; scen(1).cfg.enable_isi = true;  scen(1).seed_id = 2;
scen(2).name = 'AWGN + ISI + Burst';
scen(2).cfg = cfg; scen(2).cfg.enable_burst = true;  scen(2).cfg.enable_isi = true;  scen(2).seed_id = 3;

eqm(1).name = 'EQ OFF'; eqm(1).enable_eq = false;
eqm(2).name = 'EQ ON';  eqm(2).enable_eq = true;

nsc = numel(scen);
neq = numel(eqm);
npt = numel(cfg.ebn0_db_list);
nr = cfg.mc_runs;

ber_cond_runs = zeros(nsc, neq, npt, nr);
ber_eff_runs  = zeros(nsc, neq, npt, nr);
fsr_runs      = zeros(nsc, neq, npt, nr);
per_runs      = zeros(nsc, neq, npt, nr);
gput_runs     = zeros(nsc, neq, npt, nr);

for ss = 1:nsc
    fprintf('\n===== Scenario: %s | Scheme=%s =====\n', scen(ss).name, cfg.scheme);
    for qq = 1:neq
        fprintf('--- %s ---\n', eqm(qq).name);
        for ii = 1:npt
            ebn0_db = cfg.ebn0_db_list(ii);
            for rr = 1:nr
                rng(cfg.seed_base + scen(ss).seed_id*100000 + qq*10000 + ii*100 + rr);
                [tx_bits, tx_db] = build_tx_stream(cfg, frm);
                [rx_bits, rx_frames, coded_len] = run_one_scheme(tx_bits, tx_db, scen(ss).cfg, frm, ebn0_db, cfg.scheme, eqm(qq).enable_eq);
                met = calc_metrics(tx_bits, tx_db, rx_bits, rx_frames);
                ber_cond_runs(ss,qq,ii,rr) = met.ber_conditional;
                ber_eff_runs(ss,qq,ii,rr)  = met.ber_effective;
                fsr_runs(ss,qq,ii,rr)      = met.fsr;
                per_runs(ss,qq,ii,rr)      = met.per;
                gput_runs(ss,qq,ii,rr)     = met.recovered_payload_bits / coded_len;
            end

            bc = mean(ber_cond_runs(ss,qq,ii,:));
            be = mean(ber_eff_runs(ss,qq,ii,:));
            fs = mean(fsr_runs(ss,qq,ii,:));
            pe = mean(per_runs(ss,qq,ii,:));
            gp = mean(gput_runs(ss,qq,ii,:));
            fprintf('Eb/N0=%2d dB | BERc=%.3e BERe=%.3e FSR=%.3f PER=%.3f G=%.3e\n', ebn0_db, bc, be, fs, pe, gp);
        end
    end
end

%% Plot (EQ OFF vs ON)
for ss = 1:nsc
    ber_cond_off = squeeze(mean(ber_cond_runs(ss,1,:,:), 4)).';
    ber_cond_on  = squeeze(mean(ber_cond_runs(ss,2,:,:), 4)).';
    ber_eff_off  = squeeze(mean(ber_eff_runs(ss,1,:,:), 4)).';
    ber_eff_on   = squeeze(mean(ber_eff_runs(ss,2,:,:), 4)).';
    per_off      = squeeze(mean(per_runs(ss,1,:,:), 4)).';
    per_on       = squeeze(mean(per_runs(ss,2,:,:), 4)).';
    fsr_off      = squeeze(mean(fsr_runs(ss,1,:,:), 4)).';
    fsr_on       = squeeze(mean(fsr_runs(ss,2,:,:), 4)).';
    gp_off       = squeeze(mean(gput_runs(ss,1,:,:), 4)).';
    gp_on        = squeeze(mean(gput_runs(ss,2,:,:), 4)).';

    figure('Color','w');
    semilogy(cfg.ebn0_db_list, ber_cond_off, '-o', 'LineWidth', 1.6); hold on;
    semilogy(cfg.ebn0_db_list, ber_cond_on,  '-s', 'LineWidth', 1.6);
    grid on; xlabel('Eb/N0 (dB)'); ylabel('Conditional BER');
    title(['EQ OFF vs ON | ', scen(ss).name, ' | ', char(cfg.scheme)]);
    legend('EQ OFF', 'EQ ON', 'Location', 'southwest');

    figure('Color','w');
    semilogy(cfg.ebn0_db_list, ber_eff_off, '-o', 'LineWidth', 1.6); hold on;
    semilogy(cfg.ebn0_db_list, ber_eff_on,  '-s', 'LineWidth', 1.6);
    grid on; xlabel('Eb/N0 (dB)'); ylabel('Effective BER');
    title(['Effective BER | ', scen(ss).name, ' | ', char(cfg.scheme)]);
    legend('EQ OFF', 'EQ ON', 'Location', 'southwest');

    figure('Color','w');
    plot(cfg.ebn0_db_list, fsr_off, '-o', 'LineWidth', 1.6); hold on;
    plot(cfg.ebn0_db_list, fsr_on,  '-s', 'LineWidth', 1.6);
    grid on; xlabel('Eb/N0 (dB)'); ylabel('FSR');
    title(['FSR | ', scen(ss).name, ' | ', char(cfg.scheme)]);
    legend('EQ OFF', 'EQ ON', 'Location', 'southeast');

    figure('Color','w');
    plot(cfg.ebn0_db_list, per_off, '-o', 'LineWidth', 1.6); hold on;
    plot(cfg.ebn0_db_list, per_on,  '-s', 'LineWidth', 1.6);
    grid on; xlabel('Eb/N0 (dB)'); ylabel('PER');
    title(['PER | ', scen(ss).name, ' | ', char(cfg.scheme)]);
    legend('EQ OFF', 'EQ ON', 'Location', 'northeast');

    figure('Color','w');
    plot(cfg.ebn0_db_list, gp_off, '-o', 'LineWidth', 1.6); hold on;
    plot(cfg.ebn0_db_list, gp_on,  '-s', 'LineWidth', 1.6);
    grid on; xlabel('Eb/N0 (dB)'); ylabel('Normalized Goodput');
    title(['Goodput | ', scen(ss).name, ' | ', char(cfg.scheme)]);
    legend('EQ OFF', 'EQ ON', 'Location', 'southeast');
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
    % Train on an independent sequence to avoid using test data for fitting.
    [tx_train_wave, rx_train_wave] = build_eq_training_pair(cfg, ebn0_db, scheme);
    if isfield(cfg, 'eq_solver') && strcmpi(string(cfg.eq_solver), "mmse")
        w = estimate_ffe(rx_train_wave, tx_train_wave, taps, "mmse", cfg.eq_mmse_lambda);
    else
        w = estimate_ffe(rx_train_wave, tx_train_wave, taps, "ls", 0);
    end
    rx_sig = filter(w, 1, rx_wave);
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

function sigma = awgn_sigma_for_ebn0(tx_wave, n_info_bits, ebn0_db)
samples_per_info_bit = numel(tx_wave) / n_info_bits;
avg_sample_power = mean(tx_wave.^2);
eb = avg_sample_power * samples_per_info_bit;
ebn0_lin = 10^(ebn0_db / 10);
n0 = eb / ebn0_lin;
sigma2 = n0 / 2;
sigma = sqrt(max(sigma2, 0));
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

function w = estimate_ffe(rx, desired, taps, mode, lambda)
% Offline coefficient estimation for fixed-tap FFE.
if nargin < 5, lambda = 0; end
rx = double(rx(:));
desired = double(desired(:));
n = numel(rx);
if numel(desired) ~= n || n <= taps
    w = [1, zeros(1, max(taps-1,0))];
    return;
end

rows = n - taps + 1;
X = zeros(rows, taps);
for k = 1:taps
    X(:,k) = rx(taps-k+1:n-k+1);
end
d = desired(taps:end);

if strcmpi(mode, "mmse")
    R = X.' * X + lambda * eye(taps);
    p = X.' * d;
    wcol = R \ p;
else
    wcol = X \ d;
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
