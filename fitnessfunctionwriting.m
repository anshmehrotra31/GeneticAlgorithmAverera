clc
clear
rng(2,"twister") % Fixing the random number generator and seed

%% Problem setting
lb=[38 34 4 4.8 12 4] % Lower bound   % M_start and M_min are torques on both motors combined not torque on wheel
ub=[38 34 4 4.8 12 4] % Upper bound     Order-(V_max,V_min,M_start,M_min,Gr,M_max)
params.m=160;
params.r=0.28;
params.g=9.81;
params.urr=0.005;
params.rho=1.224;
params.Cd=0.17;
params.A=0.88;
params.S_total=3670;
params.vair = 0;
[elevation_fun, dist,slope_angle_smooth] = TrackProcessorInteractive_Rad3();
[dist_data, rad_data, turn_status] = cornering_func();
prob = @(X) EV_Fitness_Functionupdated9R(X, elevation_fun, params, dist_data, rad_data, turn_status,slope_angle_smooth); % Fitness Function


%% Algorithm Parameters

Np=50 % Population Size
T=15 % Number of iterations
etac=25 % Distribution index for crossover
etam=25 % Distribution index for mutation
Pc=0.7 % Crossover Probability
Pm=0.15 % Mutation Probability

%% Genetic algorithm

f=NaN(Np,1) % Vector to store the fitness fucntion value of the population
OffspringObj=NaN(Np,1) % - - - - - - - -of the offspring
D=length(lb) % Number of decision varaibles
P=repmat(lb,Np,1)+repmat((ub-lb),Np,1).*rand(Np,D) % Generation of inital population
for p=1:Np  
    f(p)=prob(P(p,:))  % Evalutaing the fitness funtion of initial popultaion
    %% 
end

%% Iteration Loop

for t=1:T


    %% Tournament Selection
    MatingPool=tournamentselection(f,Np); % Performing the tournement to select mating pool
    Parent=P(MatingPool,:) % Selecting Parent Solution

    %% Crossover
    offspring=CrossoverSBX(Parent,Pc,etac,lb,ub)

    %% Mutation
    offspring=MutationPoly(offspring,Pm,etam,lb,ub);

    for(j=1:Np)
        OffspringObj(j)=prob(offspring(j,:)); % Evaluating the fitness of the offspring
    end


    CombinedPopulation = [P ; offspring]  % mu+lambda combining
    [f,ind]=sort([f;OffspringObj])

    f=f(1:Np)
    P=CombinedPopulation(ind(1:Np),:)
end

[bestfitness,ind]=min(f);
bestsol=P(ind,:);
