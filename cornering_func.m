function [distance, radius, is_turn] = cornering_func()
    % Opens a window to manually select the file
    [file, path] = uigetfile('*.xlsx', 'Select the Radius_with_turns file');
    
    % Create the final path from your selection
    fullFilePath = fullfile(path, file);
    
    % Read the matrix
    dataMatrix = readmatrix(fullFilePath, 'Range', 'E2:G3676');
    distance = dataMatrix(:,1);
    radius = dataMatrix(:, 2); 
    is_turn = dataMatrix(:, 3);
end
