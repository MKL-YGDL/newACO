classdef DE_Protocol < RouteProtocol
% DE_PROTOCOL - 差分进化优化路由协议
    
    properties
        Population
        Fitness
        F
        CR
    end
    
    methods
        function obj = DE_Protocol(network, cfg)
            obj@RouteProtocol(network, cfg);
            obj.initializeDE();
        end
        
        function initializeDE(obj)
            n = obj.Config.de.populationSize;
            dim = obj.PathManager.candidateCount;
            
            obj.Population = zeros(n, 1);
            x = rand();
            for i = 1:n
                x = 4*x*(1-x);
                obj.Population(i) = 1 + x*(dim-1);
            end
            
            obj.Fitness = inf(n, 1);
            obj.F = obj.Config.de.F;
            obj.CR = obj.Config.de.CR;
        end
        
        function evolve(obj)
            n = length(obj.Population);
            newPop = obj.Population;
            
            for i = 1:n
                candidates = setdiff(1:n, i);
                idx = candidates(randperm(length(candidates), 3));
                r1 = idx(1); r2 = idx(2); r3 = idx(3);
                
                mutant = obj.Population(r1) + obj.F*(obj.Population(r2)-obj.Population(r3));
                
                if rand() < obj.CR
                    trial = mutant;
                else
                    trial = obj.Population(i);
                end
                
                trial = max(1, min(obj.PathManager.candidateCount, trial));
                newPop(i) = trial;
            end
            
            for i = 1:n
                newFit = obj.evaluateSolution(round(newPop(i)));
                if newFit < obj.Fitness(i)
                    obj.Population(i) = newPop(i);
                    obj.Fitness(i) = newFit;
                end
            end
            
            [minFit, minIdx] = min(obj.Fitness);
            obj.BestFitness = minFit;
            obj.CurrentSolution = round(obj.Population(minIdx));
            obj.BestPath = obj.PathManager.getPath(obj.CurrentSolution);
        end
        
        function res = run(obj)
            res = obj.initializeResults();
            res.protocolName = 'DE';
            packetCount = 0;
            startTime = tic;
            
            while packetCount < obj.Config.traffic.totalPackets
                for gen = 1:obj.Config.aco.maxIter
                    obj.evolve();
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
                    fprintf('DE: %d packets transmitted\n', packetCount);
                end
            end
            
            res = obj.finalizeResults(res, packetCount, startTime);
        end
    end
end