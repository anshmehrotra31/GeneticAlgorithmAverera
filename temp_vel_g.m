[file, path] = uigetfile({'.csv';'.xlsx'}, 'Select Simulation_Data_Every_Meter.csv');
if isequal(file, 0)
disp('File selection canceled.');
return;
end

filename = fullfile(path, file);
data = readtable(filename);

disp('Columns in the file are:')
disp(data.Properties.VariableNames);

% UPDATE THESE TWO VALUES BEFORE RUNNING
GR = 12;

R_wheel = 0.28;

time = data{:, 2};
rpm = data{:, 4};

velocity = (rpm / GR) * (2 * pi / 60) * R_wheel;

velocity = velocity(:);
time = time(:);

velocity_time = timeseries(velocity, time);

desktopPath = fullfile(getenv('USERPROFILE'), 'Desktop');
save(fullfile(desktopPath, 'velocity_time.mat'), 'velocity_time');

fprintf('\nSUCCESS! velocity_time.mat created from RPM and saved to Desktop.\n');
