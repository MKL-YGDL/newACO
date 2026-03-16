classdef ACO_DE_Chaos_Protocol < RouteProtocol
% ACO_DE_CHAOS_PROTOCOL - 完整混合优化协议（ACO+DE+混沌）
% 注意：不继承ACO_DE_Protocol，避免方法冲突，直接继承RouteProtocol
    
    properties
        ACO_Pheromone
        ACO_Heuristic
        DE_Population
        DE_Fitness
        DiversityHistory
        ChaosMap
        ChaosCount
    end
    
    methods
        function obj = ACO_DE_Chaos_Protocol(network, cfg)
            obj@RouteProtocol(network, cfg);
            obj.initializeAll();
        end
    end
    
    methods
        function initializeAll(obj)
            % 初始化ACO组件
            nPaths = obj.PathManager.candidateCount;
            obj.ACO_Pheromone = ones(nPaths, 1);
            obj.ACO_Heuristic = ones(nPaths, 1);
            
            % 初始化DE组件
            obj.DE_Population = obj.chaosInit(obj.Config.de.populationSize, nPaths);
            obj.DE_Fitness = inf(obj.Config.de.populationSize, 1);
            
            obj.DiversityHistory = [];
            
            % 初始化混沌组件
            obj.ChaosMap = zeros(nPaths, 1);
            x = rand();
            for i = 1:nPaths
                x = 4*x*(1-x);
                obj.ChaosMap(i) = x;
            end
            obj.ChaosCount = 0;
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
            % ACO阶段
            nAnts = obj.Config.aco.antsNo;
            acoSols = zeros(nAnts, 1);
            acoFit = inf(nAnts, 1);
            
            % 更新启发信息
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
            
            % ACO解构建
            for i = 1:nAnts
                prob = (obj.ACO_Pheromone.^obj.Config.aco.alpha) .* ...
                       (obj.ACO_Heuristic.^obj.Config.aco.beta);
                prob = prob / sum(prob);
                
                acoSols(i) = obj.rouletteSelect(prob);
                acoFit(i) = obj.evaluateSolution(acoSols(i));
            end
            
            % DE阶段：注入精英解
            eliteIdx = find(acoFit < prctile(acoFit, 30));
            for i = 1:min(length(eliteIdx), length(obj.DE_Population))
                obj.DE_Population(i) = acoSols(eliteIdx(i)) + 0.1*randn();
            end
            
            % DE进化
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
            
            % 计算多样性
            diversity = std(obj.DE_Population) / (mean(obj.DE_Population)+eps);
            obj.DiversityHistory(end+1) = diversity;
            
            % 混沌扰动
            if diversity < 0.05 || rand() < obj.Config.chaos.probability
                obj.applyChaosPerturbation();
            end
            
            % 更新信息素
            obj.updatePheromone([acoSols; obj.DE_Population], [acoFit; obj.DE_Fitness]);
            
            % 更新最优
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
        function applyChaosPerturbation(obj)
            nPerturb = ceil(length(obj.DE_Population) * 0.3);
            [~, worstIdx] = sort(obj.DE_Fitness, 'descend');
            targets = worstIdx(1:nPerturb);
            
            for i = 1:length(targets)
                idx = targets(i);
                
                bestChaos = obj.DE_Population(idx);
                bestFit = obj.DE_Fitness(idx);
                
                for iter = 1:obj.Config.chaos.iterations
                    obj.ChaosMap(idx) = 4*obj.ChaosMap(idx)*(1-obj.ChaosMap(idx));
                    
                    candidate = 1 + obj.ChaosMap(idx)*(obj.PathManager.candidateCount-1);
                    candidate = candidate + 0.05*randn()*obj.PathManager.candidateCount;
                    candidate = max(1, min(obj.PathManager.candidateCount, candidate));
                    
                    fit = obj.evaluateSolution(round(candidate));
                    if fit < bestFit
                        bestChaos = candidate;
                        bestFit = fit;
                    end
                end
                
                obj.DE_Population(idx) = bestChaos;
                obj.DE_Fitness(idx) = bestFit;
            end
            
            obj.ChaosCount = obj.ChaosCount + 1;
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
            res.protocolName = 'ACO+DE+Chaos';
            packetCount = 0;
            startTime = tic;
            chaosTriggers = [];
            
            while packetCount < obj.Config.traffic.totalPackets
                for iter = 1:obj.Config.aco.maxIter
                    obj.runHybridIteration();
                    
                    if ~isempty(obj.DiversityHistory) && obj.DiversityHistory(end) > 0 && ...
                       (obj.DiversityHistory(end) < 0.05 || rand() < 0.01)
                        chaosTriggers(end+1) = packetCount;
                    end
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
                
                if mod(packetCount, 100) == 0 && ~isempty(obj.DiversityHistory)
                    fprintf('ACO+DE+Chaos: %d packets, chaos=%d, diversity=%.3f\n', ...
                            packetCount, obj.ChaosCount, obj.DiversityHistory(end));
                end
            end
            
            res.diversityHistory = obj.DiversityHistory;
            res.chaosTriggers = chaosTriggers;
            res.chaosCount = obj.ChaosCount;
            res = obj.finalizeResults(res, packetCount, startTime);
        end
    end
    
end