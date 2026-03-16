classdef PathCalculator < handle
% PATHCALCULATOR - 路径计算与管理（优化版）
    
    properties
        Network
        Config
        CandidatePaths
        PathMetrics
        MaxPaths = 500;      % 新增：最大路径数量限制
    end
    
    properties (Dependent)
        candidateCount
    end
    
    methods
        function obj = PathCalculator(network, cfg)
            obj.Network = network;
            obj.Config = cfg;
            
            % 从配置读取最大路径限制（如果有）
            if isfield(cfg, 'pathCalculator') && isfield(cfg.pathCalculator, 'maxPaths')
                obj.MaxPaths = cfg.pathCalculator.maxPaths;
            end
            
            obj.precomputePaths();
        end
        
        function precomputePaths(obj)
            fprintf('  [PathCalculator] Starting path precomputation...\n');
            
            G = obj.Network.CommunicationGraph;
            src = obj.Config.network.sourcenode;
            sink = obj.Config.network.sinkNode;
            
            fprintf('  [PathCalculator] Source node: %d, Sink node: %d\n', src, sink);
            
            nNodes = numnodes(G);
            if src > nNodes || sink > nNodes || src < 1 || sink < 1
                error('Source (%d) or sink (%d) out of range (1-%d)', src, sink, nNodes);
            end
            
            try
                srcNeighbors = neighbors(G, src);
                sinkNeighbors = neighbors(G, sink);
                fprintf('  [PathCalculator] Source neighbors: %d, Sink neighbors: %d\n', ...
                        length(srcNeighbors), length(sinkNeighbors));
            catch ME
                error('Failed to get neighbors: %s', ME.message);
            end
            
            obj.CandidatePaths = {};
            validPairs = 0;
            invalidPairs = 0;
            skippedPairs = 0;
            
            totalPairs = length(srcNeighbors) * length(sinkNeighbors);
            fprintf('  [PathCalculator] Checking up to %d neighbor pairs (max paths: %d)...\n', ...
                    totalPairs, obj.MaxPaths);
            
            % 首先尝试直接路径
            try
                [directPath, directDist] = shortestpath(G, src, sink);
                if ~isempty(directPath) && ~isinf(directDist)
                    obj.CandidatePaths{end+1} = directPath;
                    validPairs = validPairs + 1;
                    fprintf('  [PathCalculator] Found direct path (length: %d)\n', length(directPath));
                end
            catch
                % 忽略错误
            end
            
            % 限制检查的路径对数量
            maxPairsToCheck = min(totalPairs, obj.MaxPaths * 2);
            checkedPairs = 0;
            
            for i = 1:length(srcNeighbors)
                % 如果已达到最大路径数，提前退出
                if length(obj.CandidatePaths) >= obj.MaxPaths
                    skippedPairs = totalPairs - checkedPairs;
                    fprintf('  [PathCalculator] Reached max paths limit (%d), skipping remaining pairs\n', obj.MaxPaths);
                    break;
                end
                
                for j = 1:length(sinkNeighbors)
                    checkedPairs = checkedPairs + 1;
                    
                    % 检查上限
                    if length(obj.CandidatePaths) >= obj.MaxPaths
                        skippedPairs = totalPairs - checkedPairs;
                        break;
                    end
                    
                    % 限制总检查对数
                    if checkedPairs > maxPairsToCheck
                        skippedPairs = totalPairs - checkedPairs;
                        fprintf('  [PathCalculator] Reached max check limit, skipping remaining pairs\n');
                        break;
                    end
                    
                    sn = srcNeighbors(i);
                    tn = sinkNeighbors(j);
                    
                    if sn == tn
                        invalidPairs = invalidPairs + 1;
                        continue;
                    end
                    
                    if ~obj.checkConnectivity(G, sn, tn)
                        invalidPairs = invalidPairs + 1;
                        continue;
                    end
                    
                    try
                        [path, dist] = shortestpath(G, sn, tn);
                        
                        if ~isempty(path) && ~isinf(dist) && length(path) > 1
                            fullPath = [src, path, sink];
                            obj.CandidatePaths{end+1} = fullPath;
                            validPairs = validPairs + 1;
                            
                            % 每找到50条路径输出一次进度
                            if mod(validPairs, 50) == 0
                                fprintf('  [PathCalculator] Found %d valid paths so far...\n', validPairs);
                            end
                        else
                            invalidPairs = invalidPairs + 1;
                        end
                    catch
                        invalidPairs = invalidPairs + 1;
                    end
                end
                
                % 检查是否已退出内层循环
                if length(obj.CandidatePaths) >= obj.MaxPaths || checkedPairs > maxPairsToCheck
                    break;
                end
            end
            
            fprintf('  [PathCalculator] Valid: %d, Invalid: %d, Skipped: %d, Total checked: %d\n', ...
                    validPairs, invalidPairs, skippedPairs, checkedPairs);
            
            nPaths = length(obj.CandidatePaths);
            
            if nPaths == 0
                error('No valid paths found!');
            elseif nPaths < 3
                warning('Only %d paths found.', nPaths);
            end
            
            fprintf('  [PathCalculator] Computing metrics for %d paths...\n', nPaths);
            
            obj.PathMetrics = struct();
            obj.PathMetrics.latency = zeros(nPaths, 1);
            obj.PathMetrics.energy = zeros(nPaths, 1);
            obj.PathMetrics.reliability = zeros(nPaths, 1);
            obj.PathMetrics.hopCount = zeros(nPaths, 1);
            
            if isfield(obj.Config, 'traffic') && isfield(obj.Config.traffic, 'packetSize')
                packetSize = obj.Config.traffic.packetSize;
            else
                packetSize = 1024;
            end
            
            % 批量计算指标，每10条输出一次进度
            for i = 1:nPaths
                path = obj.CandidatePaths{i};
                
                try
                    obj.PathMetrics.latency(i) = obj.Network.calculateLatency(path, packetSize);
                    obj.PathMetrics.energy(i) = obj.calculatePathEnergy(path);
                    obj.PathMetrics.reliability(i) = obj.calculatePathReliability(path);
                    obj.PathMetrics.hopCount(i) = length(path) - 1;
                catch ME
                    obj.PathMetrics.latency(i) = inf;
                    obj.PathMetrics.energy(i) = inf;
                    obj.PathMetrics.reliability(i) = 0;
                    obj.PathMetrics.hopCount(i) = length(path) - 1;
                end
                
                if mod(i, 100) == 0
                    fprintf('  [PathCalculator] Computed %d/%d path metrics...\n', i, nPaths);
                end
            end
            
            fprintf('PathCalculator: %d candidate paths generated successfully\n', nPaths);
        end
        
        function connected = checkConnectivity(obj, G, s, t)
            try
                bins = conncomp(G);
                connected = (bins(s) == bins(t));
            catch
                try
                    [~, dist] = shortestpath(G, s, t);
                    connected = ~isinf(dist) && ~isempty(dist);
                catch
                    connected = obj.bfsConnectivity(G, s, t);
                end
            end
        end
        
        function result = bfsConnectivity(obj, G, startNode, targetNode)
            n = numnodes(G);
            visited = false(n, 1);
            queue = startNode;
            visited(startNode) = true;
            
            while ~isempty(queue)
                current = queue(1);
                queue(1) = [];
                
                if current == targetNode
                    result = true;
                    return;
                end
                
                try
                    neigh = neighbors(G, current);
                    for i = 1:length(neigh)
                        if ~visited(neigh(i))
                            visited(neigh(i)) = true;
                            queue(end+1) = neigh(i);
                        end
                    end
                catch
                    edges = G.Edges.EndNodes;
                    for i = 1:size(edges, 1)
                        if edges(i, 1) == current && ~visited(edges(i, 2))
                            visited(edges(i, 2)) = true;
                            queue(end+1) = edges(i, 2);
                        elseif edges(i, 2) == current && ~visited(edges(i, 1))
                            visited(edges(i, 1)) = true;
                            queue(end+1) = edges(i, 1);
                        end
                    end
                end
            end
            
            result = false;
        end
        
        function E = calculatePathEnergy(obj, path)
            if isfield(obj.Config, 'traffic') && isfield(obj.Config.traffic, 'packetSize')
                packetSize = obj.Config.traffic.packetSize;
            else
                packetSize = 1024;
            end
            
            E = 0;
            for i = 1:length(path)-1
                dist = obj.Network.distance(path(i), path(i+1));
                E = E + EnergyConsumption.transmit(dist, packetSize, obj.Config);
                E = E + EnergyConsumption.receive(packetSize, obj.Config);
            end
        end
        
        function R = calculatePathReliability(obj, path)
            R = 1;
            for i = 1:length(path)-1
                edgeIdx = findedge(obj.Network.CommunicationGraph, path(i), path(i+1));
                if edgeIdx > 0
                    q = obj.Network.CommunicationGraph.Edges.Quality(edgeIdx);
                    R = R * q;
                else
                    R = R * 0.1;
                end
            end
        end
        
        function fit = evaluateFitness(obj, pathIdx, network)
            if pathIdx > length(obj.CandidatePaths) || pathIdx < 1
                fit = inf;
                return;
            end
            
            path = obj.CandidatePaths{pathIdx};
            
            for i = 1:length(path)
                if network.NodePositions(path(i), 5) <= 0
                    fit = inf;
                    return;
                end
            end
            
            w = obj.Config.weights;
            normLatency = obj.PathMetrics.latency(pathIdx) / (max(obj.PathMetrics.latency)+eps);
            normEnergy = obj.PathMetrics.energy(pathIdx) / (max(obj.PathMetrics.energy)+eps);
            normRel = 1 - obj.PathMetrics.reliability(pathIdx);
            
            if isfield(w, 'delay')
                latencyWeight = w.delay;
            elseif isfield(w, 'latency')
                latencyWeight = w.latency;
            else
                latencyWeight = 0.25;
            end
            
            if isfield(w, 'energy')
                energyWeight = w.energy;
            else
                energyWeight = 0.35;
            end
            
            if isfield(w, 'throughput')
                throughputWeight = w.throughput;
            elseif isfield(w, 'reliability')
                throughputWeight = w.reliability;
            else
                throughputWeight = 0.15;
            end
            
            fit = latencyWeight*normLatency + energyWeight*normEnergy + throughputWeight*normRel;
            
            minEnergy = min(network.NodePositions(path, 5));
            fit = fit + 0.5 / (minEnergy + 0.01);
        end
        
        function path = getPath(obj, idx)
            if idx <= length(obj.CandidatePaths) && idx >= 1
                path = obj.CandidatePaths{idx};
            else
                path = [];
            end
        end
        
        function E = getPathEnergy(obj, idx)
            if idx <= length(obj.PathMetrics.energy) && idx >= 1
                E = obj.PathMetrics.energy(idx);
            else
                E = inf;
            end
        end
        
        function R = getPathReliability(obj, idx)
            if idx <= length(obj.PathMetrics.reliability) && idx >= 1
                R = obj.PathMetrics.reliability(idx);
            else
                R = 0;
            end
        end
    end
    
    methods
        function n = get.candidateCount(obj)
            n = length(obj.CandidatePaths);
        end
    end
end