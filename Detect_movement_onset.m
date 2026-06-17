function [Mov_ons_IL, Mov_ons_CL, ILD] = Detect_movement_onset(Filt_trc, GRF_IC, knee_marker_IL, heel_marker, sub, cond, trial_num)
%% Return movement onset
% Function to detect movement onset for both ipsilateral and contralateral legs.
% Onset requires velocity to exceed threshold in BOTH Y (AP) and Z (vertical)
% axes within 5 frames of each other, confirmed by heel and contra-knee motion.

% Inputs:
    % Filt_trc      - filtered marker struct
    % GRF_IC        - initial contact frame (100 Hz)
    % knee_marker_IL - name of ipsilateral lateral knee marker
    % heel_marker   - name of ipsilateral heel marker
    % sub, cond, trial_num - identifiers for plotting/debugging

%% 1. Define search window
window_start     = GRF_IC - 150;
window_end       = GRF_IC;
safe_window_start = max(window_start, 1);

%% 2. Extract marker data (Y = AP axis col 2, Z = vertical axis col 3)
if strcmp(knee_marker_IL, 'LKNElat')
    knee_IL_y = Filt_trc.LKNElat(safe_window_start:window_end, 2);
    knee_IL_z = Filt_trc.LKNElat(safe_window_start:window_end, 3);
    knee_CL_y = Filt_trc.RKNElat(safe_window_start:window_end, 2);
    knee_CL_z = Filt_trc.RKNElat(safe_window_start:window_end, 3);
else
    knee_IL_y = Filt_trc.RKNElat(safe_window_start:window_end, 2);
    knee_IL_z = Filt_trc.RKNElat(safe_window_start:window_end, 3);
    knee_CL_y = Filt_trc.LKNElat(safe_window_start:window_end, 2);
    knee_CL_z = Filt_trc.LKNElat(safe_window_start:window_end, 3);
end

if strcmp(heel_marker, 'HEEL_L')
    heel = Filt_trc.HEEL_L(safe_window_start:window_end, 3);
else
    heel = Filt_trc.HEEL_R(safe_window_start:window_end, 3);
end

%% 3. Compute velocities (first difference)
knee_vel_IL_y = abs(diff(knee_IL_y));
knee_vel_IL_z = abs(diff(knee_IL_z));
knee_vel_CL_y = abs(diff(knee_CL_y));
knee_vel_CL_z = abs(diff(knee_CL_z));
heel_vel      = abs(diff(heel));

%% 4. Thresholds
knee_thresh = 0.15;
heel_thresh = 0.15;

% figure
% plot(knee_vel_IL_y, 'b'); hold on
% plot(knee_vel_IL_z, 'c');
% plot(knee_vel_CL_y, 'g');
% plot(knee_vel_CL_z, 'm');
% plot(heel_vel, 'r');
% title(sprintf('%s | %s | Trial %02d', sub, cond, trial_num))
% legend('IL Y','IL Z','CL Y','CL Z','Heel')

%% 5. Find onset candidates (based on Y-axis crossing)
knee_crossings_IL = find(knee_vel_IL_y > knee_thresh);
knee_crossings_CL = find(knee_vel_CL_y > knee_thresh);

n = length(knee_vel_IL_y); % window length (after diff)

%% 6. Check IL knee onset
Mov_ons_IL = NaN;
for i = 1:length(knee_crossings_IL)
    kf = knee_crossings_IL(i);

    % Z-axis must also exceed threshold within ±5 frames
    z_win  = knee_vel_IL_z(max(1, kf-5) : min(n, kf+5));
    if ~any(z_win > knee_thresh)
        continue
    end

    % Heel must move within 40 frames
    heel_win  = heel_vel(kf : min(kf+40, n));
    % Contralateral knee must move within 25 frames
    contra_win = knee_vel_CL_y(kf : min(kf+25, n));

    if any(heel_win > heel_thresh) && any(contra_win > knee_thresh)
        Mov_ons_IL = safe_window_start + kf;
        break
    end
end

%% 7. Check CL knee onset
Mov_ons_CL = NaN;
for i = 1:length(knee_crossings_CL)
    kf = knee_crossings_CL(i);

    z_win  = knee_vel_CL_z(max(1, kf-5) : min(n, kf+5));
    if ~any(z_win > knee_thresh)
        continue
    end

    heel_win   = heel_vel(kf : min(kf+40, n));
    contra_win = knee_vel_IL_y(kf : min(kf+25, n));

    if any(heel_win > heel_thresh) && any(contra_win > knee_thresh)
        Mov_ons_CL = safe_window_start + kf;
        break
    end
end

%% 8. Inter-limb difference and scale to EEG sampling frequency (×10)
ILD = abs(Mov_ons_CL - Mov_ons_IL);

Mov_ons_IL = Mov_ons_IL * 10;
Mov_ons_CL = Mov_ons_CL * 10;
