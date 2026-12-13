function offspring=MutationPoly(offspring,Pm,etam,lb,ub)

[Np,D]=size(offspring);

for i=1:Np
    r=rand;
    if r<Pm % Checking for Mutation Probability
        for j=1:D
            r=rand; % Checking random number to determine Delta
            if r<0.5
                delta=(2*r)^(1/(etam+1)); % Calculating Delta value
            else
                delta=(1-2*(1-r))^(1/(etam+1)); % Calculating Delta value
            end
            offspring(i,j)=offspring(i,j)+(ub(j)-lb(j))*delta;
        end
        offspring(i,:)=max(offspring(i,:),lb);
        offspring(i,:)=min(offspring(i,:),ub);
    end
end
