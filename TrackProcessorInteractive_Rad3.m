function [elevation_fun, dist , slope_angle_smooth] = TrackProcessorInteractive_Rad3()
% TrackProcessorInteractive_Rad2
% Returns elevation_fun(distance) [radians] and dist (meters along track).
% Prompts user for a CSV with lat, lon, elevation columns, and produces a smooth graph.
% OPTIMIZED: Uses griddedInterpolant for fast simulation lookups.

    clc;
    disp('Select the track coordinate file (latitude, longitude, elevation)...');
    [file, path] = uigetfile('*.csv','Select track_coordinates.csv');
    if isequal(file,0), error('No file selected.'); end
    
    data = readtable(fullfile(path,file));
    
    % --- 1. Robust Column Detection ---
    vars = lower(data.Properties.VariableNames);
    idx_lat = find(contains(vars,'lat'),1);
    idx_lon = find(contains(vars,'lon'),1);
    idx_ele = find(contains(vars,{'ele','alt','elev','elevation'}),1);
    
    if isempty(idx_lat) || isempty(idx_lon) || isempty(idx_ele)
        error('Unable to find latitude/longitude/elevation columns in the file.');
    end
    
    % Extract data
    lat = data.(data.Properties.VariableNames{idx_lat});
    lon = data.(data.Properties.VariableNames{idx_lon});
    elev = data.(data.Properties.VariableNames{idx_ele});
    
    % --- 2. Convert & Calculate Distances ---
    lat = deg2rad(lat);
    lon = deg2rad(lon);
    
    % Haversine Formula for accurate earth distances
    R_earth = 6371000; % meters
    dlat = diff(lat);
    dlon = diff(lon);
    a = sin(dlat/2).^2 + cos(lat(1:end-1)) .* cos(lat(2:end)) .* sin(dlon/2).^2;
    c = 2 * atan2(sqrt(a), sqrt(1 - a));
    segment_dist = R_earth * c;            
    dist = [0; cumsum(segment_dist)];      % Cumulative distance vector
    
    % --- 3. Compute Slope (Rise/Run) ---
    rise = diff(elev);
    run  = segment_dist;
    
    % Filter out zero-length segments to avoid NaN/Inf
    tol = 1e-6;
    valid_idx = run > tol;
    
    if all(~valid_idx)
        error('All track segments have near-zero length. Check input coordinates.');
    end
    
    % Raw slope calculation (noisy!)
    slope_angle_rad = atan(rise ./ run);   
    dist_segments = dist(2:end);           
    
    clean_dist_final = dist_segments(valid_idx);
    slope_angle_final = slope_angle_rad(valid_idx);
    
    % --- 4. DATA SMOOTHING (The "Blue Graph") ---
    % Critical for correct physics simulation
    windowSize = 15; 
    slope_angle_smooth = movmean(slope_angle_final, windowSize);
    
    % Ensure monotonic increasing distance for interpolation
    [clean_dist_final, ia] = unique(clean_dist_final,'stable');
    slope_angle_final = slope_angle_final(ia);
    slope_angle_smooth = slope_angle_smooth(ia);
    
    % --- 5. OPTIMIZED INTERPOLATION (The Speed Fix) ---
    % 'griddedInterpolant' is ~50x faster than 'interp1' inside loops
    F_slope = griddedInterpolant(clean_dist_final, slope_angle_smooth, 'spline', 'nearest');
    
    % Return a handle that calls the optimized object
    elevation_fun = @(d) F_slope(d);
    
    % --- 6. Visualization ---
    figure('Name', 'Track Elevation Analysis', 'NumberTitle', 'off');
    plot(clean_dist_final, rad2deg(slope_angle_final), 'r', 'LineWidth', 0.5, 'DisplayName', 'Raw (Noisy)');
    hold on;
    plot(clean_dist_final, rad2deg(slope_angle_smooth), 'b', 'LineWidth', 2.0, 'DisplayName', 'Smoothed (Physical)');
    
    xlabel('Distance along track (m)');
    ylabel('Elevation angle (deg)');
    title('Track Elevation Profile: Raw vs Optimized');
    legend('Location','best');
    grid on;
    
    fprintf('Processed %d track points.\n', length(clean_dist_final));
    fprintf('Optimized elevation function ready.\n');
    % --- 7. Save to Desktop ---
    % Determine desktop path based on OS
    if ispc
        desktopPath = fullfile(getenv('USERPROFILE'), 'Desktop');
    else
        desktopPath = fullfile(getenv('HOME'), 'Desktop');
    end

    % Create a table with the final distance and smoothed slope (in radians)
    % You can also add rad2deg(slope_angle_smooth) if you prefer degrees
    export_data = table(clean_dist_final, slope_angle_smooth, ...
        'VariableNames', {'Distance_m', 'Slope_Angle_rad'});

    % Define filename and save
    save_path = fullfile(desktopPath, 'Track_Slope_Data.csv');
    writetable(export_data, save_path);

    fprintf('Saved slope vs distance CSV to: %s\n', save_path);
end
