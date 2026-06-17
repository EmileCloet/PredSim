%% Load TRC and MOT data
clear; clc;
dbstop if error

% Add path to filefolder CAREN_data and Script/Functions
data_path   = 'D:\2.0_Emile_PreProc\X.2_MovementOnset\1_Movement_Files\1_1_ACL';
Data_path   = 'D:\2.0_Emile_PreProc\X.2_MovementOnset';
result_path = 'D:\2.0_Emile_PreProc\X.2_MovementOnset\2_Results\2_1_ACL';
conditions  = {'SD_P', 'SD_P_DT'};
subject_leg = readtable(fullfile(Data_path, 'ACL_overview_injured_leg.xlsx'));
addpath('C:\Matlab_Emile\1.1_EEG_Project\1.1_Movement_Onset_Vicon');

%%Manual selection subjects
subjects = {'S042'};

% Pre-allocate results structure
results = struct();

%% --- Loop over subjects, conditions, trials ---
for i = 1:length(subjects)
    sub       = subjects{i};
    subname   = str2double(regexp(sub, '\d+', 'match'));
    subname   = ['sub-' num2str(subname)];
    sub_path  = fullfile(data_path, sub);
    sub_field = matlab.lang.makeValidName(sub);

    % Find leg info
    idx = find(strcmp(strtrim(subject_leg.Subject), strtrim(sub)));
    if isempty(idx)
        warning('No leg info found for %s — skipping', sub);
        continue
    end
    leg = subject_leg.Leg{idx};

    % Set markers and forceplate based on leg
    if strcmp(leg, 'L')
        knee_marker_IL = 'LKNElat';
        knee_marker_CL = 'RKNElat';
        heel_marker    = 'HEEL_L';
        fp             = 1;
    else
        knee_marker_IL = 'RKNElat';
        knee_marker_CL = 'LKNElat';
        heel_marker    = 'HEEL_R';
        fp             = 2;
    end

    for j = 1:length(conditions)
        cond       = conditions{j};
        cond_field = matlab.lang.makeValidName(cond);

        % Auto-detect trials
        all_mot   = dir(fullfile(sub_path, sprintf('%s_%s_*.mot', sub, cond)));
        pattern   = sprintf('^%s_%s_\\d+\\.mot$', sub, cond);
        matches   = regexp({all_mot.name}, pattern);
        mot_files = all_mot(~cellfun(@isempty, matches));

        if isempty(mot_files)
            fprintf('No files found: %s | %s — skipping\n', sub, cond);
            continue
        end

        % Pre-allocate arrays
        trial_nums      = nan(length(mot_files), 1);
        onset_frames_IL = nan(length(mot_files), 1);
        onset_frames_CL = nan(length(mot_files), 1);
        ILD_values      = nan(length(mot_files), 1);

        for k = 1:length(mot_files)
            [~, base, ~] = fileparts(mot_files(k).name);
            mot_file     = fullfile(sub_path, [base '.mot']);
            trc_file     = fullfile(sub_path, [base '.trc']);

            parts     = split(base, '_');
            trial_num = str2double(parts{end});

            fprintf('Processing: %s | %s | Trial %02d\n', sub, cond, trial_num);

            if ~isfile(trc_file)
                warning('Missing TRC for %s — skipping', base);
                continue
            end

            % --- Load & process ---
            Mot_data                = readMOT_Emile(mot_file);
            GRF_IC                  = IC_Emile(Mot_data, fp);
            [markers, ~, ~, header] = readTRC_Emile(trc_file);
            Filt_trc                = Filter_trc(markers, header);
            [Mov_ons_IL, Mov_ons_CL, ILD] = Detect_movement_onset(Filt_trc, ...
                GRF_IC, knee_marker_IL, heel_marker, sub, cond, trial_num);

            trial_nums(k)      = trial_num;
            onset_frames_IL(k) = Mov_ons_IL;
            onset_frames_CL(k) = Mov_ons_CL;
            ILD_values(k)      = ILD;

        end % trials

        results.(sub_field).(cond_field).Trials      = trial_nums;
        results.(sub_field).(cond_field).OnsetIL     = onset_frames_IL;
        results.(sub_field).(cond_field).OnsetCL     = onset_frames_CL;
        results.(sub_field).(cond_field).ILD         = ILD_values;

    end % conditions
end % subjects

%% --- Export to Excel: two files (IL and CL) ---
sub_fields = fieldnames(results);
for i = 1:length(sub_fields)
    sub_field = sub_fields{i};

    SD = results.(sub_field).SD_P;
    DT = results.(sub_field).SD_P_DT;

    max_trials = max(length(SD.Trials), length(DT.Trials));

    SD_onset_IL = [SD.OnsetIL; nan(max_trials - length(SD.OnsetIL), 1)];
    DT_onset_IL = [DT.OnsetIL; nan(max_trials - length(DT.OnsetIL), 1)];
    SD_onset_CL = [SD.OnsetCL; nan(max_trials - length(SD.OnsetCL), 1)];
    DT_onset_CL = [DT.OnsetCL; nan(max_trials - length(DT.OnsetCL), 1)];

    % Derive subname from sub_field (e.g. S042 -> sub-42)
    num_str = regexp(sub_field, '\d+', 'match', 'once');
    subname = ['sub-' num2str(str2double(num_str))];

    % --- File 1: Ipsilateral ---
    T_IL = table(SD_onset_IL, DT_onset_IL, ...
        'VariableNames', {sprintf('%s_SD_P', sub_field), sprintf('%s_DT_P', sub_field)});
    output_IL = fullfile(result_path, [subname '_Markers_IL.xlsx']);
    writetable(T_IL, output_IL, 'Sheet', sub_field);
    fprintf('Written IL file: %s\n', output_IL);

    % --- File 2: Contralateral ---
    T_CL = table(SD_onset_CL, DT_onset_CL, ...
        'VariableNames', {sprintf('%s_SD_P', sub_field), sprintf('%s_DT_P', sub_field)});
    output_CL = fullfile(result_path, [subname '_Markers_CL.xlsx']);
    writetable(T_CL, output_CL, 'Sheet', sub_field);
    fprintf('Written CL file: %s\n', output_CL);

end

fprintf('\nDone. Results saved to %s\n', result_path);
