classdef (Abstract) RouteProtocol < handle
% ROUTEPROTOCOL - 路由协议抽象基类
    
    properties
        Network         % 网络对象
        Config          % 配置
        PathManager     % 路径管理器
        CurrentSolution % 当前解（整数索引）
        BestPath        % 最佳路径（节点序列）
        BestFitness     % 最佳适应度值
    end
    
    methods
        function obj = RouteProtocol(network, cfg)
            obj.Network = network;
            obj.Config = cfg;
            obj.PathManager = PathCalculator(network, cfg);
            obj.CurrentSolution = [];
            obj.BestPath = [];
            obj.BestFitness = inf;
        end
        
        function fit = evaluateSolution(obj, pathIdx)
            % 评估解的适应度
            fit = obj.PathManager.evaluateFitness(pathIdx, obj.Network);
        end
        
        function idx = rouletteSelect(obj, prob)
            cumprob = cumsum(prob);
            r = rand();
            idx = find(cumprob >= r, 1, 'first');
            if isempty(idx), idx = randi(length(prob)); end
        end
        
        function res = initializeResults(obj)
            % 初始化结果结构
            res = struct();
            res.latencyHistory = [];
            res.throughputHistory = [];
            res.throughputTime = [];
            res.energyHistory = [];
            res.pathHistory = [];
            res.packetTimes = [];
            res.totalPackets = 0;
            res.totalEnergyConsumed = 0;
            res.networkLifetime = 0;
            res.protocolName = '';
        end
        
        function res = recordMetrics(obj, res, latency, packetCount, startTime)
            % 记录性能指标
            currentTime = toc(startTime);
            
            % 延迟记录
            res.latencyHistory(end+1) = latency;
            res.packetTimes(end+1) = currentTime;
            
            % 吞吐量计算（滑动窗口）
            window = obj.Config.metrics.throughputWindow;
            recentPackets = sum(res.packetTimes > currentTime - window);
            throughput = (recentPackets * obj.Config.traffic.packetSize * 8) / window;
            res.throughputHistory(end+1) = throughput;
            res.throughputTime(end+1) = currentTime;
            
            % 能量记录
            totalE = obj.Config.energy.initialEnergy * obj.Config.network.nodeCount;
            currentE = sum(obj.Network.NodePositions(:,5));
            res.energyHistory(end+1) = totalE - currentE;
            
            % 路径记录
            res.pathHistory(end+1) = obj.CurrentSolution;
            
            res.totalPackets = packetCount;
        end
        
        function res = finalizeResults(obj, res, packetCount, startTime)
            % 最终结果处理
            totalTime = toc(startTime);
            
            % 计算平均吞吐量
            if ~isempty(res.throughputHistory)
                res.avgThroughput = mean(res.throughputHistory);
                res.peakThroughput = max(res.throughputHistory);
            else
                res.avgThroughput = 0;
                res.peakThroughput = 0;
            end
            
            % 计算网络生命周期
            res.networkLifetime = totalTime;
            
            % 总能耗
            initialTotal = obj.Config.energy.initialEnergy * obj.Config.network.nodeCount;
            finalTotal = sum(obj.Network.NodePositions(:,5));
            res.totalEnergyConsumed = initialTotal - finalTotal;
            res.remainingEnergy = finalTotal;
            
            % 死亡节点
            res.deadNodeCount = obj.Network.getDeadNodeCount();
            res.aliveNodeCount = obj.Config.network.nodeCount - res.deadNodeCount;
            
            % 延迟统计
            if ~isempty(res.latencyHistory)
                res.avgLatency = mean(res.latencyHistory);
                res.minLatency = min(res.latencyHistory);
                res.maxLatency = max(res.latencyHistory);
                res.p95Latency = prctile(res.latencyHistory, 95);
                res.jitter = std(res.latencyHistory);
            end
            
            % 协议标识
            res.protocol = class(obj);
        end
    end
    
    methods (Abstract)
        run(obj)  % 抽象方法：运行协议
    end
end