function slopetime = generate_slopetime_array()
    %% --- 1. Load GPS Track Data ---
    disp('Step 1: Select your GPS Data (Excel/CSV with Lat, Lon, Alt)...');
    [gps_file, gps_path] = uigetfile({'*.csv';'*.xlsx'}, 'Select GPS Coordinate File');
    if isequal(gps_file, 0), error('GPS file selection canceled.'); end
    
    % Read the data. (If your file is tab-separated, MATLAB usually auto-detects it)
    gps_data = readtable(fullfile(gps_path, gps_file));
    
    % --- THE FIX: Shifted column indices to skip the 'Id' column ---
    lat = gps_data{:, 2}; % Was 1, now pulls Latitude
    lon = gps_data{:, 3}; % Was 2, now pulls Longitude
    alt = gps_data{:, 4}; % Was 3, now pulls Altitude (m)
    
    %% --- 2. Calculate Track Distance & Slope (The Physics Check) ---
    disp('Processing track topography...');
    R = 6371000; % Earth radius in meters
    lat_rad = deg2rad(lat); lon_rad = deg2rad(lon);
    dlat = diff(lat_rad); dlon = diff(lon_rad);
    
    % Haversine distance
    a = sin(dlat/2).^2 + cos(lat_rad(1:end-1)) .* cos(lat_rad(2:end)) .* sin(dlon/2).^2;
    c = 2 * atan2(sqrt(a), sqrt(1-a));
    track_distance = [0; cumsum(R * c)];
    
    % Smooth elevation and calculate track slope
    track_dist_uniform = linspace(0, max(track_distance), 2000)';
    track_elev_uniform = interp1(track_distance, alt, track_dist_uniform, 'pchip');
    
    dz = diff(track_elev_uniform);
    dx = diff(track_dist_uniform);
    dx(dx == 0) = 1e-6; % Prevent divide by zero
    
    track_slope_deg = [rad2deg(atan2(dz, dx)); 0]; % Pad end
    track_slope_deg(end) = track_slope_deg(end-1);
    
    %% --- 3. Load Velocity Data ---
    disp('Step 2: Select your velocity_time.mat file...');
    [vel_file, vel_path] = uigetfile('*.mat', 'Select velocity_time MAT file');
    if isequal(vel_file, 0), error('Velocity file selection canceled.'); end
    
    loaded_data = load(fullfile(vel_path, vel_file));
    if isfield(loaded_data, 'velocity_time')
        ts = loaded_data.velocity_time;
    else
        error('File does not contain "velocity_time" variable.');
    end
    
    time_s = ts.Time;
    vel_ms = ts.Data; % Assuming m/s
    
    %% --- 4. The Time-Mapping Magic ---
    disp('Mapping slope to driving time...');
    
    % Integrate velocity to find exactly where the car is at any given second
    driven_distance = cumtrapz(time_s, vel_ms);
    
    % If the car drives further than the GPS track, cap the distance 
    % so interp1 doesn't throw a NaN error
    driven_distance(driven_distance > max(track_dist_uniform)) = max(track_dist_uniform);
    
    % Interpolate the track slope at the exact locations the car reaches
    slope_over_time = interp1(track_dist_uniform, track_slope_deg, driven_distance, 'linear');
    
    %% --- 5. Package for Simulink ---
    slopetime = [time_s, slope_over_time];
    
    assignin('base', 'slopetime', slopetime);
    desktop_path = fullfile(getenv('USERPROFILE'), 'Desktop', 'slopetime.mat');
    save(desktop_path, 'slopetime');
    
    %% --- 6. Visualization ---
    figure('Name', 'Simulink Slope vs Time', 'Color', 'w');
    
    subplot(2,1,1);
    plot(driven_distance, slope_over_time, 'k', 'LineWidth', 1.5);
    xlabel('Distance Driven (m)'); ylabel('Slope (Degrees)');
    title('Track Slope vs. Distance'); grid on;
    
    subplot(2,1,2);
    plot(time_s, slope_over_time, 'b', 'LineWidth', 1.5);
    xlabel('Simulation Time (s)'); ylabel('Slope Angle (Degrees)');
    title('Final slopetime Array (Ready for Simulink!)'); grid on;
    
    fprintf('\nSUCCESS! "slopetime" created and saved to Desktop.\n');
end
