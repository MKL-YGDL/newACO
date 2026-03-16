function cfg = simulationConfig()
% SIMULATIONCONFIG - 网络与算法参数配置（优化版）

    %% 水下环境物理参数
    cfg.environment.waterDepth = 500;
    cfg.environment.surfaceTemp = 25;
    cfg.environment.bottomTemp = 4;
    cfg.environment.salinity = 35;
    cfg.environment.acidity = 8;
    cfg.environment.currentSpeed = 0.5;
    
    %% 水声信道参数
    cfg.acoustic.frequency = 20e3;
    cfg.acoustic.bandwidth = 5e3;
    cfg.acoustic.soundSpeed = 1500;
    cfg.acoustic.spreadingFactor = 1.5;
    
    %% 网络拓扑参数 - 关键修改：减少节点，降低路径复杂度
    cfg.network.nodeCount = 40;                 % 从60减少到40
    cfg.network.surfaceNodes = 4;               % 从6减少到4
    cfg.network.bottomNodes = 8;                % 从12减少到8
    cfg.network.areaSize = [600, 600];            % 从800减少到600
    cfg.network.depth = 500;
    cfg.network.commRange = 500;                  % 从800减少到500（减少边数）
    cfg.network.sourcenode = 35;                  % 对应新的节点数
    cfg.network.sinkNode = 2;                     % 汇聚节点
    cfg.network.deploymentArea = [600, 600];
    
    %% 数据流量参数
    cfg.traffic.packetSize = 1024;
    cfg.traffic.packetInterval = 0.5;
    cfg.traffic.totalPackets = 200;               % 从500减少到200（加速测试）
    cfg.traffic.maxSimulationTime = 3600;
    
    %% ACO参数 - 关键修改：减少迭代次数
    cfg.aco.maxIter = 10;                         % 从50减少到10
    cfg.aco.antsNo = 20;                          % 从30减少到20
    cfg.aco.initialPheromone = 1.0;
    cfg.aco.initPheromone = 1.0;
    cfg.aco.evapRate = 0.15;
    cfg.aco.evaporationRate = 0.15;
    cfg.aco.alpha = 1.0;
    cfg.aco.beta = 2.0;
    cfg.aco.gamma = 1.5;
    cfg.aco.Q = 100;
    
    %% 差分进化参数
    cfg.de.populationSize = 20;                   % 从30减少到20
    cfg.de.F = 0.8;
    cfg.de.CR = 0.9;
    cfg.de.strategy = 'rand/1/bin';
    cfg.de.adaptive = true;
    cfg.de.diversityThreshold = 0.1;
    
    %% 混沌参数
    cfg.chaos.type = 'Logistic';
    cfg.chaos.probability = 0.25;
    cfg.chaos.perturbProbability = 0.25;
    cfg.chaos.iterations = 5;                     % 从8减少到5
    cfg.chaos.searchIterations = 5;
    cfg.chaos.perturbRatio = 0.3;
    
    %% 能耗模型参数
    cfg.energy.initial = 100;
    cfg.energy.initialEnergy = 100;
    cfg.energy.elec = 50e-9;
    cfg.energy.txCircuit = 50e-9;
    cfg.energy.amp = 10e-12;
    cfg.energy.rxCircuit = 50e-9;
    cfg.energy.recv = 50e-9;
    cfg.energy.harvestingRate = 0.01;
    cfg.energy.harvestRate = 0.01;
    cfg.energy.harvestDepthFactor = 0.3;
    
    %% 性能评估权重
    cfg.weights.delay = 0.25;
    cfg.weights.energy = 0.35;
    cfg.weights.reliability = 0.25;
    cfg.weights.throughput = 0.15;
    
    %% 性能评估其他参数
    cfg.metrics.latencyWindow = 10;
    cfg.metrics.throughputWindow = 5;
    cfg.metrics.energyWeight = 0.4;
    cfg.metrics.latencyWeight = 0.3;
    cfg.metrics.throughputWeight = 0.3;
    
    %% 仿真控制参数
    cfg.simulation.maxPackets = 200;              % 从500减少到200
    cfg.simulation.maxIterations = 500;           % 从2000减少到500
    cfg.simulation.energyThreshold = 0;
    cfg.simulation.deadNodeRatio = 0.3;
    cfg.simulation.plotInterval = 10;
    cfg.simulation.logInterval = 1;
    
    %% 随机种子
    cfg.randomSeed = 42;
    
    %% 输出配置
    cfg.output.saveResults = true;
    cfg.output.plotRealtime = false;
    cfg.output.verbose = true;
end