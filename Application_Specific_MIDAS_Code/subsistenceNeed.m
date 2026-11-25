function need = subsistenceNeed(agent, location, t, modelParameters)
%subsistenceNeed  (Step 7b, D10) What an agent needs to consume in quarter(s)
%   t at LOCATION, deducted from its wealth each quarter and from forecast
%   income when plans are valued. Returns an array the size of t.
%   This default is one cost for everyone, everywhere:
%   modelParameters.subsistenceCost (default 0, so behaviour is unchanged).
%   An application can replace this file to vary need by place, time, age or
%   gender (e.g. a regional cost-of-living index, a child multiplier).
cost = 0;
if isfield(modelParameters, 'subsistenceCost'), cost = modelParameters.subsistenceCost; end
need = cost * ones(size(t));
end
