classdef UASN_Network < handle
% UASN_NETWORK - 水下声传感器网络类
    
    properties
        NodePositions
        CommunicationGraph
        Config
        Statistics
    end
    
    methods
        function obj = UASN_Network(cfg)
            obj.Config = cfg;
            obj.Statistics = struct('totalTx', 0, 'totalRx', 0, 'collisionCount', 0, 'dropCount', 0);
            obj.initializeNodes();
            obj.buildTopology();
        end
    end
    
    methods
        function initializeNodes(obj)
            n = obj.Config.network.nodeCount;
            depth = obj.Config.network.depth;
            area = obj.Config.network.areaSize;
            
            obj.NodePositions = zeros(n, 6);
            
            centerX = area(1)/2;
            centerY = area(2)/2;
            
            for i = 1:obj.Config.network.surfaceNodes
                angle = 2*pi*(i-1)/obj.Config.network.surfaceNodes;
                radius = min(area)*0.15;
                obj.NodePositions(i, :) = [i, centerX + radius*cos(angle), centerY + radius*sin(angle), 0, obj.Config.energy.initial, 1];
            end
            
            midStart = obj.Config.network.surfaceNodes + 1;
            midEnd = n - obj.Config.network.bottomNodes;
            nMid = midEnd - midStart + 1;
            
            for i = midStart:midEnd
                layer = floor((i-midStart) / (nMid/4));
                z = 50 + layer * (depth * 0.2);
                angle = 2*pi*(i-midStart)/nMid;
                radius = min(area)*0.12 * (1 + 0.3*rand());
                obj.NodePositions(i, :) = [i, centerX + radius*cos(angle), centerY + radius*sin(angle), z, obj.Config.energy.initial, 1];
            end
            
            botStart = n - obj.Config.network.bottomNodes + 1;
            for i = botStart:n
                angle = 2*pi*(i-botStart)/obj.Config.network.bottomNodes;
                radius = min(area)*0.1;
                obj.NodePositions(i, :) = [i, centerX + radius*cos(angle), centerY + radius*sin(angle), depth, obj.Config.energy.initial, 1];
            end
            
            src = obj.Config.network.sourcenode;
            sink = obj.Config.network.sinkNode;
            
            obj.NodePositions(src, 2:4) = [centerX, centerY, depth];
            obj.NodePositions(sink, 2:4) = [centerX, centerY, 0];
            
            fprintf('  [UASN_Network] Initialized %d nodes (%d surface, %d bottom)\n', n, obj.Config.network.surfaceNodes, obj.Config.network.bottomNodes);
        end
    end
    
    methods
        function buildTopology(obj)
            fprintf('  [UASN_Network] Building communication topology...\n');
            
            n = obj.Config.network.nodeCount;
            range = obj.Config.network.commRange;
            edges = [];
            weights = [];
            qualities = [];
            
            edgeCount = 0;
            for i = 1:n
                for j = i+1:n
                    dist = obj.distance(i, j);
                    if dist <= range
                        try
                            quality = AcousticChannel.linkQuality(i, j, obj);
                        catch
                            quality = 0.5;
                        end
                        
                        edges = [edges; i, j];
                        weights = [weights; dist];
                        qualities = [qualities; quality];
                        edgeCount = edgeCount + 1;
                    end
                end
            end
            
            if edgeCount == 0
                error('No edges created! Check communication range (%d m) and node density.', range);
            end
            
            fprintf('  [UASN_Network] Creating graph with %d edges...\n', edgeCount);
            
            obj.CommunicationGraph = graph(edges(:,1), edges(:,2), weights);
            obj.CommunicationGraph.Edges.Quality = qualities;
            
            obj.ensureConnectivity();
            
            fprintf('  [UASN_Network] Topology built: %d nodes, %d edges\n', numnodes(obj.CommunicationGraph), numedges(obj.CommunicationGraph));
        end
    end
    
    methods
        function ensureConnectivity(obj)
            src = obj.Config.network.sourcenode;
            sink = obj.Config.network.sinkNode;
            G = obj.CommunicationGraph;
            
            try
                bins = conncomp(G);
                if bins(src) ~= bins(sink)
                    warning('Source and sink in different components! Adding bridge...');
                    dist = obj.distance(src, sink);
                    obj.CommunicationGraph = addedge(obj.CommunicationGraph, src, sink, dist);
                    obj.CommunicationGraph.Edges.Quality(end) = 0.9;
                    fprintf('  [UASN_Network] Added direct bridge between source and sink\n');
                else
                    fprintf('  [UASN_Network] Source and sink are in same component (good)\n');
                end
            catch ME
                fprintf('  [UASN_Network] Warning: Connectivity check failed: %s\n', ME.message);
            end
        end
    end
    
    methods
        function d = distance(obj, i, j)
            p1 = obj.NodePositions(i, 2:4);
            p2 = obj.NodePositions(j, 2:4);
            d = sqrt(sum((p1-p2).^2));
        end
    end
    
    methods
        function latency = calculateLatency(obj, path, packetSize)
            latency = 0;
            for i = 1:length(path)-1
                u = path(i);
                v = path(i+1);
                
                if obj.CommunicationGraph.findedge(u, v) == 0
                    latency = latency + 10;
                    continue;
                end
                
                dist = obj.distance(u, v);
                propDelay = dist / obj.Config.acoustic.soundSpeed;
                txDelay = packetSize / obj.Config.acoustic.bandwidth;
                procDelay = 0.001 + 0.002*rand();
                queueDelay = obj.calculateQueueDelay(v);
                
                latency = latency + propDelay + txDelay + procDelay + queueDelay;
            end
        end
    end
    
    methods
        function qd = calculateQueueDelay(obj, node)
            energyRatio = obj.NodePositions(node, 5) / obj.Config.energy.initial;
            qd = 0.005 * (2 - energyRatio);
        end
    end
    
    methods
        function success = transmit(obj, path, packetSize)
            success = true;
            
            for i = 1:length(path)-1
                u = path(i);
                v = path(i+1);
                
                if obj.NodePositions(u, 5) <= 0 || obj.NodePositions(v, 5) <= 0
                    success = false;
                    obj.Statistics.dropCount = obj.Statistics.dropCount + 1;
                    return;
                end
                
                dist = obj.distance(u, v);
                Etx = EnergyConsumption.transmit(dist, packetSize, obj.Config);
                Erx = EnergyConsumption.receive(packetSize, obj.Config);
                
                obj.NodePositions(u, 5) = obj.NodePositions(u, 5) - Etx;
                obj.NodePositions(v, 5) = obj.NodePositions(v, 5) - Erx;
                
                if obj.NodePositions(u, 5) <= 0
                    obj.NodePositions(u, 6) = 0;
                end
                if obj.NodePositions(v, 5) <= 0
                    obj.NodePositions(v, 6) = 0;
                    success = false;
                end
                
                obj.Statistics.totalTx = obj.Statistics.totalTx + 1;
                obj.Statistics.totalRx = obj.Statistics.totalRx + 1;
            end
            
            obj.energyHarvesting(path);
        end
    end
    
    methods
        function energyHarvesting(obj, activePath)
            idleNodes = setdiff(1:obj.Config.network.nodeCount, activePath);
            for i = 1:length(idleNodes)
                node = idleNodes(i);
                if obj.NodePositions(node, 5) < obj.Config.energy.initial
                    depth = obj.NodePositions(node, 4);
                    rate = obj.Config.energy.harvestingRate * (1 - depth/obj.Config.network.depth);
                    obj.NodePositions(node, 5) = min(obj.Config.energy.initial, obj.NodePositions(node, 5) + rate);
                end
            end
        end
    end
    
    methods
        function throughput = getInstantThroughput(obj, windowSize)
            recentTx = obj.Statistics.totalTx;
            throughput = (recentTx * obj.Config.traffic.packetSize * 8) / windowSize;
        end
    end
    
    methods
        function cloned = clone(obj)
            cloned = UASN_Network(obj.Config);
            cloned.NodePositions = obj.NodePositions;
            cloned.Statistics = obj.Statistics;
        end
    end
    
    methods
        function alive = getAliveNodes(obj)
            alive = find(obj.NodePositions(:,6) == 1);
        end
    end
    
    methods
        function count = getDeadNodeCount(obj)
            count = sum(obj.NodePositions(:,6) == 0);
        end
    end
end