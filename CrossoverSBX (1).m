function offspring=CrossoverSBX(Parent,Pc,etac,lb,ub)

[Np,D]=size(Parent); % Determine decision variable and population size 
indx=randperm(Np); % Permutaing numbers from 1 to Np
Parent=Parent(indx,:); % Randomly shuffling parent solutions
offspring=NaN(Np,D); % Matrix to store offspring solutions

for i=1:2:Np %Selecting parents in pair for crossover
    r=rand; % Deciding a random number for deciding whether to perform crossover or not
    if r<Pc % Checking for crossover probability
        for j=1:D
            r=rand; % Generating random number to calculate Beta value
            if r<=0.5
                beta=(2*r)^(1/(etac+1)); % Calculating Beta value
            else
                beta=(1/(2*(1-r)))^(1/(etac+1)); % Calculating Beta value
            end


            offspring(i,j)=0.5*(((1+beta)*Parent(i,j))+((1-beta)*Parent(i+1,j))); % Generating offspring 1
            offspring(i+1,j)=0.5*(((1-beta)*Parent(i,j))+((1+beta)*Parent(i+1,j))); % Generating offspring 2
        end

        offspring(i,:)=max(offspring(i,:),lb); % Bounding the violating variables to their lowerbound
        offspring(i,:)=min(offspring(i,:),ub); % Bounding the violating variables to their upperbound
        offspring(i+1,:)=max(offspring(i+1,:),lb); % Bounding the violating variables to their lowerbound
        offspring(i+1,:)=min(offspring(i+1,:),ub); % Bounding the violating variables to their upperbound

    else

        offspring(i,:)=Parent(i,:); % Copying the parents as it as as offspring
        offspring(i+1,:)=Parent(i+1,:);
    end

end


