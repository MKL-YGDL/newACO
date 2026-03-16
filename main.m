function main()
% MAIN - UASN路由协议性能对比分析主程序
% 对比协议：传统ACO、DE、ACO+DE、ACO+DE+Chaos
% 评估指标：延迟、吞吐量、能耗、网络生命周期

    %% 初始化环境
    clc; clear; close all;
    addpath(genpath(pwd));
    
    disp('======================================================');
    disp('   UASN Routing Protocol Performance Comparison');
    disp('   Metrics: Latency | Throughput | Energy Efficiency');
    disp('======================================================');
    
    %% 加载配置
    cfg = simulationConfig();
    rng(cfg.randomSeed);
    
    %% 创建共享网络环境（保证公平对比）
    fprintf('\n[1/5] Creating shared underwater network environment...\n');
    sharedNetwork = UASN_Network(cfg);
    
    %% 运行各协议对比测试
    numProtocols = 4;
    results = cell(numProtocols, 1);
    protocolNames = {'ACO', 'DE', 'ACO+DE', 'ACO+DE+Chaos'};
    
    fprintf('\n[2/5] Running protocol comparison tests...\n');
    for i = 1:numProtocols
        fprintf('\n--- Testing Protocol %d/%d: %s ---\n', i, numProtocols, protocolNames{i});
        
        % 克隆网络确保公平性
        testNetwork = sharedNetwork.clone();
        
        % 根据协议类型运行对应测试
        switch i
            case 1
                results{i} = runACO(testNetwork, cfg);
            case 2
                results{i} = runDE(testNetwork, cfg);
            case 3
                results{i} = runACO_DE(testNetwork, cfg);
            case 4
                results{i} = runACO_DE_Chaos(testNetwork, cfg);
        end
        
        results{i}.protocolName = protocolNames{i};
        fprintf('Protocol %s completed: %d packets, avg latency=%.3fs, throughput=%.2f kbps\n', ...
                protocolNames{i}, results{i}.totalPackets, ...
                mean(results{i}.latencyHistory), results{i}.avgThroughput);
    end
    
    %% 性能对比分析
    fprintf('\n[3/5] Analyzing performance metrics...\n');
    comparison = performComparisonAnalysis(results, cfg);
    %% 数据验证与保护（添加到main.m第55行附近）
    fprintf('\n[Data Validation] Checking results integrity...\n');
    for i = 1:length(results)
    % 确保latencyHistory不为空
    if isempty(results{i}.latencyHistory)
        warning('Protocol %s: Empty latencyHistory, filling with NaN', results{i}.protocolName);
        results{i}.latencyHistory = NaN;
    end
    
    % 确保totalPackets记录正确
    if results{i}.totalPackets == 0
        warning('Protocol %s: No packets transmitted', results{i}.protocolName);
    end
    
    % 确保能量数据存在
    if ~isfield(results{i}, 'totalEnergyConsumed')
        results{i}.totalEnergyConsumed = 0;
    end
end
    %% 生成可视化图表
    fprintf('\n[4/5] Generating comprehensive visualizations...\n');
    plotter = ComparisonPlotter(cfg);
    plotter.generateAllFigures(results, comparison);
    
    timeSeriesPlotter = TimeSeriesPlotter(cfg);
    timeSeriesPlotter.plotMetricsOverTime(results);
    
    %% 导出结果数据
    fprintf('\n[5/5] Exporting results...\n');
    exporter = DataExporter();
    exporter.saveAllResults(results, comparison);
    
    %% 最终报告
    displayFinalReport(comparison, protocolNames);
    
    disp('======================================================');
    disp('All tests completed successfully!');
    disp(['Results saved to: ', fullfile(pwd, 'results')]);
    disp('======================================================');
end

%% 协议运行函数
function res = runACO(network, cfg)
    protocol = ACO_Protocol(network, cfg);
    res = protocol.run();
end

function res = runDE(network, cfg)
    protocol = DE_Protocol(network, cfg);
    res = protocol.run();
end

function res = runACO_DE(network, cfg)
    protocol = ACO_DE_Protocol(network, cfg);
    res = protocol.run();
end

function res = runACO_DE_Chaos(network, cfg)
    protocol = ACO_DE_Chaos_Protocol(network, cfg);
    res = protocol.run();
end

%% 对比分析函数
function comp = performComparisonAnalysis(results, cfg)
    numProtocols = length(results);
    comp = struct();
    
    % 1. 延迟分析
    comp.latency.mean = zeros(numProtocols, 1);
    comp.latency.std = zeros(numProtocols, 1);
    comp.latency.min = zeros(numProtocols, 1);
    comp.latency.max = zeros(numProtocols, 1);
    comp.latency.p95 = zeros(numProtocols, 1);
    
    % 2. 吞吐量分析
    comp.throughput.avg = zeros(numProtocols, 1);
    comp.throughput.peak = zeros(numProtocols, 1);
    comp.throughput.stability = zeros(numProtocols, 1);
    
    % 3. 能耗效率
    comp.energy.perPacket = zeros(numProtocols, 1);
    comp.energy.total = zeros(numProtocols, 1);
    comp.energy.networkLifetime = zeros(numProtocols, 1);
    
    % 4. 综合评分
    comp.overallScore = zeros(numProtocols, 1);
    
    % 提取协议名称
    comp.protocolNames = cell(numProtocols, 1);
    
    for i = 1:numProtocols
        r = results{i};
        comp.protocolNames{i} = r.protocolName;
        
        % 延迟统计
        if ~isempty(r.latencyHistory)
            comp.latency.mean(i) = mean(r.latencyHistory);
            comp.latency.std(i) = std(r.latencyHistory);
            comp.latency.min(i) = min(r.latencyHistory);
            comp.latency.max(i) = max(r.latencyHistory);
            comp.latency.p95(i) = prctile(r.latencyHistory, 95);
        end
        
        % 吞吐量统计
        comp.throughput.avg(i) = r.avgThroughput;
        comp.throughput.peak(i) = r.peakThroughput;
        if ~isempty(r.throughputHistory)
            cv = std(r.throughputHistory) / (mean(r.throughputHistory) + eps);
            comp.throughput.stability(i) = 1 / (1 + cv);
        end
        
        % 能耗统计
        comp.energy.perPacket(i) = r.totalEnergyConsumed / max(r.totalPackets, 1);
        comp.energy.total(i) = r.totalEnergyConsumed;
        comp.energy.networkLifetime(i) = r.networkLifetime;
    end
    
    % 计算综合评分（加权）
    w_latency = 0.3;
    w_throughput = 0.3;
    w_energy = 0.2;
    w_lifetime = 0.2;
    
    % 提取所有值用于归一化
    allThroughput = zeros(numProtocols, 1);
    allLifetime = zeros(numProtocols, 1);
    for j = 1:numProtocols
        allThroughput(j) = results{j}.avgThroughput;
        allLifetime(j) = results{j}.networkLifetime;
    end
    maxThroughput = max(allThroughput);
    maxLifetime = max(allLifetime);
    
    for i = 1:numProtocols
        % 归一化到0-1（越高越好）
        norm_latency = 1 / (1 + comp.latency.mean(i));  % 延迟越低越好
        
        if maxThroughput > 0
            norm_throughput = comp.throughput.avg(i) / maxThroughput;
        else
            norm_throughput = 0;
        end
        
        norm_energy = 1 / (1 + comp.energy.perPacket(i));
        
        if maxLifetime > 0
            norm_lifetime = comp.energy.networkLifetime(i) / maxLifetime;
        else
            norm_lifetime = 0;
        end
        
        comp.overallScore(i) = w_latency*norm_latency + ...
                               w_throughput*norm_throughput + ...
                               w_energy*norm_energy + ...
                               w_lifetime*norm_lifetime;
    end
    
    % 排名
    [comp.rankedScores, comp.ranking] = sort(comp.overallScore, 'descend');
end

%% 最终报告
function displayFinalReport(comp, names)
    fprintf('\n\n========== FINAL PERFORMANCE RANKING ==========\n');
    fprintf('Rank\tProtocol\t\tOverall Score\tAvg Latency(s)\tThroughput(kbps)\tLifetime(s)\n');
    fprintf('--------------------------------------------------------------------------------\n');
    
    for i = 1:length(comp.ranking)
        idx = comp.ranking(i);
        fprintf('%d\t%-20s\t%.3f\t\t%.3f\t\t%.2f\t\t\t%.1f\n', ...
                i, names{idx}, comp.overallScore(idx), ...
                comp.latency.mean(idx), comp.throughput.avg(idx)/1000, ...
                comp.energy.networkLifetime(idx));
    end
    
    fprintf('\nBest Protocol: %s (Score: %.3f)\n', ...
            names{comp.ranking(1)}, comp.overallScore(comp.ranking(1)));
    fprintf('=================================================\n');
end