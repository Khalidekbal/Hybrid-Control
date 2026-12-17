% 1. Extract raw time and data as column vectors
t_raw = double(ThetaA0dotHW.Time(:));
w_raw = double(ThetaA0dotHW.Data(:));

% 2. Remove any duplicate timestamps (required by Parameter Estimator)
[t_exp, unique_idx] = unique(t_raw, 'stable');
w_exp = w_raw(unique_idx);

% 3. Zero-phase 3 Hz Butterworth filter to remove encoder sawtooth ripple
Ts = mean(diff(t_exp));
fs = 1 / Ts;
[b, a] = butter(2, 3 / (fs / 2));
w_exp_clean = filtfilt(b, a, w_exp);

% 4. Verify vectors are ready
fprintf('Extracted %d samples (0 to %.2f s). Select t_exp and w_exp_clean in Parameter Estimator.\n', ...
    length(t_exp), t_exp(end));