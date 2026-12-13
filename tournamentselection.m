function MatingPool=tournamentselection(f,Np)
% Tournament Selection=binary

MatingPool=NaN(Np,1); %Vector to store the index of parent solutions
indx=randperm(Np); % Randomly shuffling the index of population member


for i=1:Np-1 % Poolsize is Np 
    Candidate=[indx(i) indx(i+1) ]; %Selecting memeber for tournament
    CandidateObj=f(Candidate);
    [~,ind]=min(CandidateObj); % Selectig winner based on fitness value
    MatingPool(i)=Candidate(ind); % Storing the index of the winner
end

% Tournament Selection between last and first member has to be done as it
% could not be done in the main loop

Candidate=[indx(Np) indx(1)];
CandidateObj=f(Candidate);
[~,ind]=min(CandidateObj);
MatingPool(Np)=Candidate(ind);
