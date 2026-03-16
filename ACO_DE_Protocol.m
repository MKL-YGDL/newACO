classdef ACO_DE_Protocol < RouteProtocol
% ACO_DE_PROTOCOL - ACO与DE混合优化协议
    
    properties
        ACO_Pheromone
        ACO_Heuristic
        DE_Population
        DE_Fitness
        DiversityHistory
    end
    
    methods
        function obj = ACO_DE_Protocol(network, cfg)
            obj@RouteProtocol(network, cfg);
            obj.initializeHybrid();
        end
    end
    
    methods
        function initializeHybrid(obj)
            nPaths = obj.PathManager.candidateCount;
            obj.ACO_Pheromone = ones(nPaths, 1);
            obj.ACO_Heuristic = ones(nPaths, 1);
            
            obj.DE_Population = obj.chaosInit(obj.Config.de.populationSize, nPaths);
            obj.DE_Fitness = inf(obj.Config.de.populationSize, 1);
            
            obj.DiversityHistory = [];
        end
    end
    
    methods
        function pop = chaosInit(obj, n, dim)
            pop = zeros(n, 1);
            x = rand();
            for i = 1:n
                x = 4*x*(1-x);
                pop(i) = 1 + x*(dim-1);
            end
        end
    end
    
    methods
        function runHybridIteration(obj)
            nAnts = obj.Config.aco.antsNo;
            acoSols = zeros(nAnts, 1);
            acoFit = inf(nAnts, 1);
            
            for i = 1:obj.PathManager.candidateCount
                path = obj.PathManager.getPath(i);
                
                if isfield(obj.Config, 'traffic') && isfield(obj.Config.traffic, 'packetSize')
                    packetSize = obj.Config.traffic.packetSize;
                else
                    packetSize = 1024;
                end
                
                latency = obj.Network.calculateLatency(path, packetSize);
                energy = obj.PathManager.getPathEnergy(i);
                reliability = obj.PathManager.getPathReliability(i);
                obj.ACO_Heuristic(i) = (1/(1+latency)) * (1/(1+energy)) * reliability;
            end
            
            for i = 1:nAnts
                prob = (obj.ACO_Pheromone.^obj.Config.aco.alpha) .* ...
                       (obj.ACO_Heuristic.^obj.Config.aco.beta);
                prob = prob / sum(prob);
                
                acoSols(i) = obj.rouletteSelect(prob);
                acoFit(i) = obj.evaluateSolution(acoSols(i));
            end
            
            eliteIdx = find(acoFit < prctile(acoFit, 30));
            for i = 1:min(length(eliteIdx), length(obj.DE_Population))
                obj.DE_Population(i) = acoSols(eliteIdx(i)) + 0.1*randn();
            end
            
            newPop = obj.DE_Population;
            for i = 1:length(obj.DE_Population)
                mutant = obj.mutate(i);
                trial = obj.crossover(i, mutant);
                trial = max(1, min(obj.PathManager.candidateCount, trial));
                
                trialFit = obj.evaluateSolution(round(trial));
                if trialFit < obj.DE_Fitness(i)
                    newPop(i) = trial;
                    obj.DE_Fitness(i) = trialFit;
                end
            end
            
            obj.DE_Population = newPop;
            
            diversity = std(obj.DE_Population) / (mean(obj.DE_Population)+eps);
            obj.DiversityHistory(end+1) = diversity;
            
            obj.updatePheromone([acoSols; obj.DE_Population], [acoFit; obj.DE_Fitness]);
            
            [bestFit, bestIdx] = min(obj.DE_Fitness);
            if bestFit < obj.BestFitness
                obj.BestFitness = bestFit;
                obj.CurrentSolution = round(obj.DE_Population(bestIdx));
                obj.BestPath = obj.PathManager.getPath(obj.CurrentSolution);
            end
        end
    end
    
    methods
        function mutant = mutate(obj, idx)
            candidates = setdiff(1:length(obj.DE_Population), idx);
            r = candidates(randperm(length(candidates), 3));
            mutant = obj.DE_Population(r(1)) + ...
                     obj.Config.de.F*(obj.DE_Population(r(2))-obj.DE_Population(r(3)));
        end
    end
    
    methods
        function trial = crossover(obj, idx, mutant)
            if rand() < obj.Config.de.CR
                trial = mutant;
            else
                trial = obj.DE_Population(idx);
            end
        end
    end
    
    methods
        function updatePheromone(obj, solutions, fitness)
            if isfield(obj.Config, 'aco') && isfield(obj.Config.aco, 'evaporationRate')
                evapRate = obj.Config.aco.evaporationRate;
            elseif isfield(obj.Config, 'aco') && isfield(obj.Config.aco, 'evapRate')
                evapRate = obj.Config.aco.evapRate;
            else
                evapRate = 0.15;
            end
            
            if isfield(obj.Config, 'aco') && isfield(obj.Config.aco, 'initialPheromone')
                initPhero = obj.Config.aco.initialPheromone;
            elseif isfield(obj.Config, 'aco') && isfield(obj.Config.aco, 'initPheromone')
                initPhero = obj.Config.aco.initPheromone;
            else
                initPhero = 1.0;
            end
            
            obj.ACO_Pheromone = (1-evapRate)*obj.ACO_Pheromone;
            
            [sortedFit, idx] = sort(fitness);
            for i = 1:min(5, length(solutions))
                sol = round(solutions(idx(i)));
                sol = max(1, min(length(obj.ACO_Pheromone), sol));
                obj.ACO_Pheromone(sol) = obj.ACO_Pheromone(sol) + initPhero/(sortedFit(i)+0.01);
            end
        end
    end
    
    methods
        function res = run(obj)
            res = obj.initializeResults();
            res.protocolName = 'ACO+DE';
            packetCount = 0;
            startTime = tic;
            
            while packetCount < obj.Config.traffic.totalPackets
                for iter = 1:obj.Config.aco.maxIter
                    obj.runHybridIteration();
                end
                
                if ~isempty(obj.BestPath)
                    if isfield(obj.Config, 'traffic') && isfield(obj.Config.traffic, 'packetSize')
                        packetSize = obj.Config.traffic.packetSize;
                    else
                        packetSize = 1024;
                    end
                    
                    latency = obj.Network.calculateLatency(obj.BestPath, packetSize);
                    success = obj.Network.transmit(obj.BestPath, packetSize);
                    
                    if success
                        packetCount = packetCount + 1;
                        res = obj.recordMetrics(res, latency, packetCount, startTime);
                    end
                end
                
                if obj.Network.getDeadNodeCount() > obj.Config.network.nodeCount * 0.3
                    break;
                end
                
                if mod(packetCount, 100) == 0
                    fprintf('ACO+DE: %d packets, diversity=%.3f\n', packetCount, obj.DiversityHistory(end));
                end
            end
            
            res.diversityHistory = obj.DiversityHistory;
            res = obj.finalizeResults(res, packetCount, startTime);
        end
    end
    
end