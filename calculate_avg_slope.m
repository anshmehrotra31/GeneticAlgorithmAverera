function avg_slope = calculate_avg_slope(current_dist, target_dist, slope_angle_smooth)
i=floor(current_dist);
sum = 0;
while i<=target_dist
    sum = sum + slope_angle_smooth(i);
    i=i+1;
end
avg_slope = sum/(target_dist-current_dist);
end
