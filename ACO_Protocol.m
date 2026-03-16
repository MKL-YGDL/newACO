classdef ACO_Protocol < RouteProtocol
% ACO_PROTOCOL - 基础蚁群优化路由协议
    
    properties
        PheromoneMatrix
        HeuristicInfo
    end
    
    methods
        function obj = ACO_Protocol(network, cfg)
            obj@RouteProtocol(network, cfg);
            obj.initializeACO();
        end
        
        function initializeACO(obj)
            nPaths = obj.PathManager.candidateCount;
            
            if isfield(obj.Config, 'aco') && isfield(obj.Config.aco, 'initialPheromone')
                initPhero = obj.Config.aco.initialPheromone;
            elseif isfield(obj.Config, 'aco') && isfield(obj.Config.aco, 'initPheromone')
                initPhero = obj.Config.aco.initPheromone;
            else
                initPhero = 1.0;
            end
            
            obj.PheromoneMatrix = ones(nPaths, 1) * initPhero;
            obj.HeuristicInfo = ones(nPaths, 1);
            obj.updateHeuristic();
        end
        
        function updateHeuristic(obj)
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
                
                obj.HeuristicInfo(i) = (1/(1+latency)) * (1/(1+energy)) * reliability;
            end
        end
        
        function runIteration(obj)
            nAnts = obj.Config.aco.antsNo;
            solutions = zeros(nAnts, 1);
            fitness = inf(nAnts, 1);
            
            for i = 1:nAnts
                prob = (obj.PheromoneMatrix .^ obj.Config.aco.alpha) .* ...
                       (obj.HeuristicInfo .^ obj.Config.aco.beta);
                prob = prob / sum(prob);
                
                solutions(i) = obj.rouletteSelect(prob);
                fitness(i) = obj.evaluateSolution(solutions(i));
            end
            
            [minFit, minIdx] = min(fitness);
            if minFit < obj.BestFitness
                obj.BestFitness = minFit;
                obj.CurrentSolution = solutions(minIdx);
                obj.BestPath = obj.PathManager.getPath(obj.CurrentSolution);
            end
            
            obj.updatePheromone(solutions, fitness);
        end
        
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
            
            obj.PheromoneMatrix = (1 - evapRate) * obj.PheromoneMatrix;
            
            [sortedFit, idx] = sort(fitness);
            eliteCount = max(1, round(0.2 * length(solutions)));
            
            for i = 1:eliteCount
                sol = solutions(idx(i));
                delta = initPhero / (sortedFit(i) + 0.01);
                obj.PheromoneMatrix(sol) = obj.PheromoneMatrix(sol) + delta;
            end
            
            maxPhero = 10 * initPhero;
            obj.PheromoneMatrix = min(obj.PheromoneMatrix, maxPhero);
        end
        
        function res = run(obj)
            res = obj.initializeResults();
            res.protocolName = 'ACO';
            packetCount = 0;
            startTime = tic;
            
            while packetCount < obj.Config.traffic.totalPackets
                for iter = 1:obj.Config.aco.maxIter
                    obj.updateHeuristic();
                    obj.runIteration();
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
                    fprintf('ACO: %d packets transmitted, avg latency=%.3fs\n', packetCount, mean(res.latencyHistory(max(1,end-99):end)));
                end
            end
            
            res = obj.finalizeResults(res, packetCount, startTime);
        end
    end
end