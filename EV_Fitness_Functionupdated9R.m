function E_penalized = EV_Fitness_Functionupdated9R(X, elevation_fun, params, dist_data, rad_data, turn_status,slope_angle_smooth)
    % --- 1. Parameter Setup ---
    % Ensure V_max is at least slightly positive to prevent immediate coasting
    V_max = max((X(1) / 3.6) - 1e-5, 0.1); 
    V_min = (X(2) / 3.6) + 1e-5;
    M_start = X(3);
    M_min = X(4);
    GR = X(5);
    M_max_motor = X(6); 
    
    if ~isfield(params,'T_max'), params.T_max = 540; end                              
    T_sim_max_abs = params.T_max + 0; 
    
    M_vehicle = params.m;
    R_wheel = params.r;
    V_brake_threshold = 10/3.6;
    brake_decel = 1.0; 
    wait_time = 10; 
    d_brake = (V_brake_threshold^2) / (2 * brake_decel);
    % Define Motor Data
    raw_rpm = [4510.82 3922.08 3333.33 2744.59 2155.5834 1567.1];
    raw_Tmax = [0.4 1.2 2 2.8 3.6 4.4]; 
    
    [params.motor_rpm, sortIdx] = sort(raw_rpm);
    params.motor_Tmax = raw_Tmax(sortIdx);
    % --- 2. State Initialization ---
    V_hist = 0;
    S_hist = 0;
    T_hist = 0;
    Ftrac_hist = 0;
    P_elec_hist = 0; 
    wait_counter = 0;
    stop_completed = 0;
    stop_completed2 = 0;
    % [NEW] Initialize histories for CSV export
    RPM_hist = 0;    % Motor RPM
    Eff_hist = 0;    % Efficiency (0-1)
    Torque_hist = 0; % [ADDED] Motor Torque History
    coast_begin = inf;
    temp = 0; % 0: Accel, 1: Coast, 2: Re-accel; 3: Mandatory Stop 
    % Coasting, 4: Mandatory Braking, 5: Stopped
    
    % --- 3. Simulation Loop ---
    while S_hist(end) < params.S_total && T_hist(end) < T_sim_max_abs
        dt = 0.1;
        v_k = V_hist(end);
        s_k = S_hist(end);
        v_avg_coast = (v_k + V_brake_threshold) / 2;
        F_aero_avg = 0.5 * params.rho * params.Cd * params.A * (v_avg_coast + params.vair)^2;
        F_rr_avg = params.urr * M_vehicle * params.g;
        stop1 = 800;  %change only stop1 and stop2 for stopping distance
        stop2 = 2600;
        target_dist_1 = max(s_k, stop1); 
        target_dist_2 = max(s_k, min(stop2, params.S_total));
        theta_avg = calculate_avg_slope(s_k, target_dist_1, elevation_fun);
        theta_avg2 = calculate_avg_slope(s_k, target_dist_2, elevation_fun);
        F_grade_avg = M_vehicle * params.g * sin(theta_avg);
        F_grade_avg2 = M_vehicle * params.g * sin(theta_avg2);
        a_coast = (F_aero_avg + F_rr_avg + F_grade_avg) / M_vehicle;
        a_coast2 = (F_aero_avg + F_rr_avg + F_grade_avg2) / M_vehicle;
        d_coast = (v_k^2 - V_brake_threshold^2) / (2 * a_coast);
        d_coast2 = (v_k^2 - V_brake_threshold^2) / (2 * a_coast2);
        d_coast = max(0, d_coast);
        d_coast2 = max(0, d_coast2);
        total_stopping_dist = d_brake + d_coast;
        total_stopping_dist2 = d_brake + d_coast2;
    %Calculating Next Turn Distance
   
    flag = 0;
    next_turn_dist = inf;
    i_curr = 0;
     while(flag == 0)
            i = floor(s_k)+1;
            while(true)
                if int32(s_k)>int32(dist_data(i)*1000)
                    i = i+1;
                elseif int32(s_k)<int32(dist_data(i)*1000)
                    i = i-1;
                elseif int32(s_k)==int32(dist_data(i)*1000)
                    i_curr = i;
                    break;
                end

            end
            if turn_status(i)==1
                break;
            end
            i = i+1;
            while(true)
                if i>3675
                    next_turn_dist = inf;
                    flag=1;
                    break;
                end
                if(turn_status(i)==0)
                    i=i+1;
                else
                    next_turn_dist = (dist_data(i)*1000)-s_k;
                    flag=1;
                    break;
                end

            end
        end
        
        % State Machine
        if temp<3
            if temp==0 && v_k >= V_max  
                temp = 1;
            elseif temp==1 && v_k <= V_min 
                temp = 2;
            elseif temp==2 && v_k >= V_max 
                temp = 1;
            end
        
            if next_turn_dist<=100 && v_k>8.89
                temp = 1;
            end
        end
      
        theta_rad = elevation_fun(s_k);
       
        if ((s_k + total_stopping_dist)>=(stop1-50) && (s_k+total_stopping_dist)<=(stop1+50) && total_stopping_dist<=300 && temp<3 && s_k>=(stop1-50) && stop_completed==0)
            temp=3;
            coast_begin = s_k;
        end
        if ((s_k + total_stopping_dist2)>=(stop2-400) && (s_k+total_stopping_dist2)<=(stop2+100) && total_stopping_dist2<=400 && temp<3 && s_k>=(stop2-50) && stop_completed2==0)
            temp=3;
            coast_begin = s_k;
        end
       if temp == 3
           if (s_k < (stop1+300) && s_k >= coast_begin + d_coast)
               temp = 4;
           elseif (s_k >= (stop1+300) && s_k >= coast_begin + d_coast2)
               temp = 4;
       end
       end
        if (temp == 3 && v_k <= 0.1)
            temp = 5; 
        end
        if temp == 4 && v_k <= 0.1
            temp=5;
        end

        
        % Motor Speed
        rpm_m = GR * ((v_k / R_wheel) * 60) / (2 * pi);
       
        
        % Force Calculations
        F_roll = params.urr * M_vehicle * params.g * cos(theta_rad);
        F_grade = M_vehicle * params.g * sin(theta_rad);
        F_aero = 0.5 * params.rho * params.Cd * params.A * (v_k + params.vair)^2;
        F_res = F_roll + F_grade + F_aero;
        
        M_req_wheel = F_res * R_wheel;
        M_req_motor = M_req_wheel / (GR * 0.85); 
       
        
 % Driving Strategy
        M_motor = 0; 
        if temp == 2
             if v_k <= V_min
                 M_motor = M_max_motor;
             elseif v_k >= V_max
                 M_motor = 0;
             else
                 if M_req_motor<=0
                     M_motor=0;
                 elseif M_req_motor <= M_min
                    M_motor = M_min;
                 elseif M_req_motor >= M_start
                    M_motor = M_max_motor;  
                 else
                    M_motor = M_max_motor * (M_req_motor - M_min) / (M_start - M_min); 
                 end
             end
        elseif temp == 1
             M_motor = 0;
        elseif temp == 0   
             M_motor = M_max_motor;
             if M_req_motor > M_start
                 M_motor = M_max_motor;
             end
        elseif temp == 3
            M_motor = 0;
        end

        
        % Apply Constraints
        M_motor = min(M_motor, M_max_motor);
        M_motor = max(0, M_motor);
        
        % Torque Limit from Map
        T_lim = motor_limit_from_map(rpm_m, params);
        M_motor = min(M_motor, T_lim);

     % ---------------------------------------------------------
    % --- NEW CONSTRAINTS: MAX POWER (840W) & MAX RPM (4800) ---
    % ---------------------------------------------------------
    omega_rad_sec = rpm_m * (2 * pi / 60);
    if omega_rad_sec > 0.1 % Prevent division by zero when starting
        T_power_lim = 840 / omega_rad_sec; % P = T * w  =>  T = P / w
        M_motor = min(M_motor, T_power_lim);
    end
    
    if rpm_m > 4800
        M_motor = 0; % Hard cutoff above 4800 RPM
    end



    % ---------------------------------------------------------
         % Efficiency Lookup
        

            if temp ~= 1
                Drivetrain_Efficiency = MOTOREFFICIENCYDATA(rpm_m)*0.85; 
            else
                Drivetrain_Efficiency = 1;
            end


            if Drivetrain_Efficiency<0.2
                Drivetrain_Efficiency=0.2;
            end

      
        
        % Traction Force
        F_trac = (M_motor * GR * 0.85) / R_wheel;
        if temp == 4
            F_trac = -200;
        end
        % Dynamics
        F_net = F_trac - F_res;
        dv_dt = F_net / M_vehicle;
        
       % Adjust dt for precise stop/limit
        if (v_k + dv_dt * dt >= V_max && temp ~= 1 && dv_dt > 0)
             dt = (V_max + 1e-5 - v_k) / dv_dt;
             dt = max(dt, 1e-4);
        end
        
        v_new = max(0, v_k + dv_dt * dt);
        s_new = s_k + v_k * dt + 0.5 * dv_dt * dt^2;
        
        % FAILSAFE: Prevent backward distance drift if the car stalls on a hill
        if v_new == 0 && dv_dt < 0
            s_new = s_k; 
        end
        
        % --- State 5: Controlled 10-Second Wait Timer ---
        if temp == 5 && s_k<(stop1+300)
            v_new = 0;
            s_new = s_k; % Freeze position
            wait_counter = wait_counter + dt; % Increment counter by actual time step
            
            if wait_counter >= wait_time % Once 10 seconds have elapsed...
                temp = 0; % Resume acceleration
                M_motor = M_max_motor;
                coast_begin = inf;
                wait_counter = 0; % Reset counter for next time
                stop_completed = 1;
            end
        end
        
       if temp == 5 && s_k >= (stop1+300)
            v_new = 0;
            s_new = s_k; 
            wait_counter = wait_counter + dt; 
            
            if wait_counter >= wait_time 
                temp = 0; 
                M_motor = M_max_motor;
                coast_begin = inf;
                wait_counter = 0; 
                stop_completed2 = 1; 
            end
        end

        t_new = T_hist(end) + dt;
       
        % if(s_new>=2050 && s_new<=2300)
          %  fprintf('the velocity is %f and torque is %f\n',v_new,M_motor);
        %  end
        
        % Instant Power
        if Drivetrain_Efficiency > 0.01
            P_inst = F_trac * ((v_k+v_new)/2) / Drivetrain_Efficiency;
        else
            P_inst = 0;
        end
        
        % --- Update Histories ---
        V_hist(end+1) = v_new;
        S_hist(end+1) = s_new;
        T_hist(end+1) = t_new;
        Ftrac_hist(end+1) = F_trac;
        P_elec_hist(end+1) = P_inst;
        
        % [NEW] Store RPM and Efficiency corresponding to this step
        RPM_hist(end+1) = rpm_m;
        Eff_hist(end+1) = Drivetrain_Efficiency;
        Torque_hist(end+1) = M_motor; % [ADDED] Store Torque
    end
    
    % --- 4. Penalties & Output ---
    E_total = trapz(T_hist, P_elec_hist);
    
    T_final = T_hist(end);
    V_final_kmh = V_hist(end) * 3.6; 
    S_final = S_hist(end);
    
    Penalty = 0;
    if S_final < (params.S_total - 2)  
        Penalty = Penalty + 1e15; 
    end
    if T_final > params.T_max
        Penalty = Penalty + 1e12 * (T_final - params.T_max); 
    end
    % --- NEW: Optimizer Cheat-Code Prevention ---
    % Calculate the RPM required to actually reach V_max
    V_max_rpm_check = GR * ((V_max / R_wheel) * 60) / (2 * pi);
    
    % If V_max requires more than 4800 RPM, it's an invalid pulse-and-glide.
    % We will apply a massive penalty so the optimizer rejects this solution.

    Cheat_Penalty = 0;
    if V_max_rpm_check > 4800
        Cheat_Penalty = 1e12; 
    end

    E_penalized = E_total + Penalty + Cheat_Penalty;
    % --- [NEW] CSV EXPORT LOGIC WITH DESKTOP DETECTION ---
    % Create a query vector at every 1 meter from 0 to Total Distance
    query_dist = 0:1:floor(S_final);
    
    % Remove duplicate S_hist points to ensure interpolation works
    [S_unique, idx_unique] = unique(S_hist);
    T_unique = T_hist(idx_unique);
    RPM_unique = RPM_hist(idx_unique);
    Eff_unique = Eff_hist(idx_unique);
    Torque_unique = Torque_hist(idx_unique); % [ADDED] Unique Torque
    
    % Interpolate Data
    T_at_meter = interp1(S_unique, T_unique, query_dist, 'linear', 'extrap');
    RPM_at_meter = interp1(S_unique, RPM_unique, query_dist, 'linear', 'extrap');
    Eff_at_meter = interp1(S_unique, Eff_unique, query_dist, 'previous', 'extrap'); 
    Torque_at_meter = interp1(S_unique, Torque_unique, query_dist, 'linear', 'extrap'); % [ADDED] Interpolate Torque
    
    % Create Table (EXACT ORDER REQUESTED)
    export_table = table(query_dist', T_at_meter', Torque_at_meter', RPM_at_meter', Eff_at_meter', ...
        'VariableNames', {'Distance_m', 'Time_s', 'Motor_Torque_Nm', 'Motor_Speed_RPM', 'Efficiency'});
    
    % --- FIND DESKTOP PATH AUTOMATICALLY ---
    if ispc % Windows
        userDir = getenv('USERPROFILE');
        desktopPath = fullfile(userDir, 'Desktop');
    else % Mac or Linux
        userDir = getenv('HOME');
        desktopPath = fullfile(userDir, 'Desktop');
    end
    
    % Define Full File Path
    filename = 'Simulation_Data_Every_Meter.csv';
    fullFilePath = fullfile(desktopPath, filename);
    
    % Write Table to Desktop
    writetable(export_table, fullFilePath);
    
    % Print Location to Console
    fprintf('SUCCESS! CSV saved to: %s\n', fullFilePath);
end
% --- SUBFUNCTION ---
function T_lim = motor_limit_from_map(rpm_m, params)
    T_lim = interp1(params.motor_rpm, params.motor_Tmax, rpm_m, 'linear', 'extrap');
    T_lim = max(T_lim, 0);   
end
