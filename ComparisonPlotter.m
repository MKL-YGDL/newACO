classdef ComparisonPlotter < handle
% COMPARISONPLOTTER - 对比可视化绘图器（最终修复版）

    properties
        Config
        Colors  % 在构造函数中初始化
        LineStyles = {'-', '--', '-.', ':', '-', '--', '-.', ':'};
        Markers = {'o', 's', '^', 'd', 'v', '>', '<', 'p'};
    end

    methods
        function obj = ComparisonPlotter(cfg)
            obj.Config = cfg;
            % 初始化颜色矩阵（10x3 RGB矩阵）
            obj.Colors = [
                0.2 0.6 0.8;   % 蓝
                0.9 0.4 0.2;   % 橙红
                0.4 0.7 0.4;   % 绿
                0.8 0.3 0.8;   % 紫
                0.9 0.7 0.2;   % 黄
                0.3 0.5 0.9;   % 深蓝
                0.6 0.3 0.2;   % 棕
                0.4 0.6 0.6;   % 青灰
                0.7 0.5 0.3;   % 土黄
                0.5 0.5 0.5    % 灰
            ];
            
            set(groot, 'defaultAxesFontName', 'Times New Roman');
            set(groot, 'defaultAxesFontSize', 12);
        end
    end

    methods
        function generateAllFigures(obj, results, comparison)
            % 生成所有对比图表
            
            fprintf('[ComparisonPlotter] Generating comparison figures...\n');
            
            if ~exist('results/figures', 'dir')
                mkdir('results/figures');
            end
            
            try
                obj.plotLatencyBoxplot(results);
                saveas(gcf, 'results/figures/latency_boxplot.png');
                fprintf('  ✓ Latency boxplot saved\n');
            catch ME
                warning('Latency boxplot failed: %s', ME.message);
            end
            
            try
                obj.plotThroughputComparison(results);
                saveas(gcf, 'results/figures/throughput_comparison.png');
                fprintf('  ✓ Throughput comparison saved\n');
            catch ME
                warning('Throughput comparison failed: %s', ME.message);
            end
            
            try
                obj.plotEnergyEfficiency(results);
                saveas(gcf, 'results/figures/energy_efficiency.png');
                fprintf('  ✓ Energy efficiency saved\n');
            catch ME
                warning('Energy efficiency failed: %s', ME.message);
            end
            
            try
                obj.plotOverallScore(comparison);
                saveas(gcf, 'results/figures/overall_score.png');
                fprintf('  ✓ Overall score saved\n');
            catch ME
                warning('Overall score failed: %s', ME.message);
            end
            
            try
                obj.plotConvergenceComparison(results);
                saveas(gcf, 'results/figures/convergence_comparison.png');
                fprintf('  ✓ Convergence comparison saved\n');
            catch ME
                warning('Convergence comparison failed: %s', ME.message);
            end
            
            fprintf('[ComparisonPlotter] All figures generated successfully!\n');
        end
    end

    methods
        function plotLatencyBoxplot(obj, results)
            % 延迟分布箱线图（修复颜色参数）
            
            figure('Name', 'Latency Distribution', 'Position', [100, 100, 900, 600]);
            hold on;
            
            numProtocols = length(results);
            dataCell = cell(numProtocols, 1);
            labels = cell(numProtocols, 1);
            
            % 提取并验证数据
            for i = 1:numProtocols
                latencyData = results{i}.latencyHistory;
                
                if isempty(latencyData)
                    dataCell{i} = NaN;
                    warning('Protocol %s has empty latency data', results{i}.protocolName);
                else
                    latencyData = latencyData(:);
                    latencyData = latencyData(~isnan(latencyData) & ~isinf(latencyData));
                    
                    if isempty(latencyData)
                        dataCell{i} = NaN;
                    else
                        dataCell{i} = latencyData;
                    end
                end
                
                labels{i} = results{i}.protocolName;
            end
            
            % 统一数据长度
            maxLen = max(cellfun(@length, dataCell));
            if maxLen == 0
                error('All protocols have no valid latency data');
            end
            
            dataMatrix = NaN(maxLen, numProtocols);
            for i = 1:numProtocols
                len = length(dataCell{i});
                if len > 0
                    dataMatrix(1:len, i) = dataCell{i};
                end
            end
            
            % ===== 修复：正确设置颜色 =====
            % boxplot的Colors参数需要是颜色矩阵，每行对应一个组
            groupColors = obj.Colors(1:numProtocols, :);
            
            % 绘制箱线图（不使用Colors参数，手动设置）
            bp = boxplot(dataMatrix, 'Labels', labels, ...
                        'Notch', 'on', ...
                        'Symbol', 'k+', ...
                        'OutlierSize', 4);
            
            % 手动设置箱体颜色
            set(bp, 'LineWidth', 1.5);
            
            % 设置每个箱子的颜色
            h = findobj(gca, 'Tag', 'Box');
            for i = 1:length(h)
                % 注意：boxplot返回的对象顺序是从后往前的
                idx = length(h) - i + 1;
                if idx <= numProtocols
                    patch(get(h(i), 'XData'), get(h(i), 'YData'), ...
                          groupColors(idx, :), 'FaceAlpha', 0.6, 'EdgeColor', 'k');
                end
            end
            
            xlabel('Routing Protocol', 'FontSize', 13, 'FontWeight', 'bold');
            ylabel('End-to-End Latency (s)', 'FontSize', 13, 'FontWeight', 'bold');
            title('Latency Distribution Comparison', 'FontSize', 15, 'FontWeight', 'bold');
            grid on;
            box on;
            
            % 添加统计标注
            for i = 1:numProtocols
                validData = dataCell{i}(~isnan(dataCell{i}));
                if ~isempty(validData)
                    q3 = prctile(validData, 75);
                    text(i, q3 + 0.05*range(ylim()), ...
                        sprintf('μ=%.3f\nσ=%.3f', mean(validData), std(validData)), ...
                        'HorizontalAlignment', 'center', ...
                        'VerticalAlignment', 'bottom', ...
                        'FontSize', 9, 'Color', groupColors(i, :));
                end
            end
            
            hold off;
        end
        
        function plotThroughputComparison(obj, results)
            % 吞吐量对比图
            
            figure('Name', 'Throughput Comparison', 'Position', [150, 150, 900, 500]);
            
            numProtocols = length(results);
            protocolNames = cell(numProtocols, 1);
            avgThroughput = zeros(numProtocols, 1);
            peakThroughput = zeros(numProtocols, 1);
            
            for i = 1:numProtocols
                protocolNames{i} = results{i}.protocolName;
                avgThroughput(i) = results{i}.avgThroughput / 1000;
                peakThroughput(i) = results{i}.peakThroughput / 1000;
            end
            
            x = 1:numProtocols;
            width = 0.35;
            
            % 使用颜色矩阵
            color1 = [0.2 0.6 0.8];
            color2 = [0.9 0.4 0.2];
            
            bar(x - width/2, avgThroughput, width, 'FaceColor', color1, ...
                'EdgeColor', 'k', 'LineWidth', 1.2, 'DisplayName', 'Average');
            hold on;
            bar(x + width/2, peakThroughput, width, 'FaceColor', color2, ...
                'EdgeColor', 'k', 'LineWidth', 1.2, 'DisplayName', 'Peak');
            
            set(gca, 'XTick', x, 'XTickLabel', protocolNames);
            xlabel('Routing Protocol', 'FontSize', 13, 'FontWeight', 'bold');
            ylabel('Throughput (kbps)', 'FontSize', 13, 'FontWeight', 'bold');
            title('Throughput Performance Comparison', 'FontSize', 15, 'FontWeight', 'bold');
            legend('Location', 'best');
            grid on;
            box on;
            
            % 添加数值标签
            for i = 1:numProtocols
                text(i - width/2, avgThroughput(i), sprintf('%.1f', avgThroughput(i)), ...
                    'HorizontalAlignment', 'center', 'VerticalAlignment', 'bottom', 'FontSize', 10);
                text(i + width/2, peakThroughput(i), sprintf('%.1f', peakThroughput(i)), ...
                    'HorizontalAlignment', 'center', 'VerticalAlignment', 'bottom', 'FontSize', 10);
            end
            
            hold off;
        end
        
        function plotEnergyEfficiency(obj, results)
            % 能耗效率对比
            
            figure('Name', 'Energy Efficiency', 'Position', [200, 200, 900, 500]);
            
            numProtocols = length(results);
            protocolNames = cell(numProtocols, 1);
            energyPerPacket = zeros(numProtocols, 1);
            networkLifetime = zeros(numProtocols, 1);
            
            for i = 1:numProtocols
                protocolNames{i} = results{i}.protocolName;
                energyPerPacket(i) = results{i}.totalEnergyConsumed / max(results{i}.totalPackets, 1);
                networkLifetime(i) = results{i}.networkLifetime / 60;
            end
            
            yyaxis left;
            color1 = [0.4 0.7 0.4];
            b1 = bar(energyPerPacket, 'FaceColor', color1, 'EdgeColor', 'k', 'LineWidth', 1.2);
            ylabel('Energy per Packet (J)', 'FontSize', 13, 'FontWeight', 'bold');
            set(gca, 'YColor', color1);
            
            yyaxis right;
            color2 = [0.8 0.3 0.3];
            b2 = plot(1:numProtocols, networkLifetime, 'o-', 'Color', color2, ...
                'LineWidth', 2, 'MarkerSize', 10, 'MarkerFaceColor', color2);
            ylabel('Network Lifetime (min)', 'FontSize', 13, 'FontWeight', 'bold');
            set(gca, 'YColor', color2);
            
            set(gca, 'XTick', 1:numProtocols, 'XTickLabel', protocolNames);
            xlabel('Routing Protocol', 'FontSize', 13, 'FontWeight', 'bold');
            title('Energy Efficiency Analysis', 'FontSize', 15, 'FontWeight', 'bold');
            legend([b1, b2], {'Energy/Packet', 'Network Lifetime'}, 'Location', 'best');
            grid on;
            box on;
        end
        
        function plotOverallScore(obj, comparison)
            % 综合评分
            
            figure('Name', 'Overall Performance Score', 'Position', [250, 250, 800, 600]);
            
            numProtocols = length(comparison.protocolNames);
            scores = comparison.overallScore;
            [sortedScores, idx] = sort(scores, 'descend');
            sortedNames = comparison.protocolNames(idx);
            
            % 创建渐变色
            colors = jet(numProtocols);
            
            b = bar(sortedScores, 'FaceColor', 'flat', 'EdgeColor', 'k', 'LineWidth', 1.5);
            for i = 1:numProtocols
                b.CData(i, :) = colors(i, :);
            end
            
            set(gca, 'XTick', 1:numProtocols, 'XTickLabel', sortedNames);
            xlabel('Routing Protocol (Ranked)', 'FontSize', 13, 'FontWeight', 'bold');
            ylabel('Overall Performance Score', 'FontSize', 13, 'FontWeight', 'bold');
            title('Overall Performance Ranking', 'FontSize', 15, 'FontWeight', 'bold');
            grid on;
            box on;
            
            % 添加排名和分数
            for i = 1:numProtocols
                text(i, sortedScores(i) + 0.02*max(scores), sprintf('#%d\n%.3f', i, sortedScores(i)), ...
                    'HorizontalAlignment', 'center', 'VerticalAlignment', 'bottom', ...
                    'FontSize', 11, 'FontWeight', 'bold');
            end
            
            % 添加图例说明权重
            annotation('textbox', [0.15, 0.02, 0.7, 0.08], 'String', ...
                'Score Weights: Latency(0.3) | Throughput(0.3) | Energy(0.2) | Lifetime(0.2)', ...
                'EdgeColor', 'none', 'HorizontalAlignment', 'center', 'FontSize', 10, 'Color', [0.4 0.4 0.4]);
        end
        
        function plotConvergenceComparison(obj, results)
            % 收敛过程对比
            
            figure('Name', 'Convergence Analysis', 'Position', [300, 300, 1000, 500]);
            
            numProtocols = length(results);
            hold on;
            
            for i = 1:numProtocols
                if isfield(results{i}, 'fitnessHistory') && ~isempty(results{i}.fitnessHistory)
                    plot(results{i}.fitnessHistory, ...
                        'Color', obj.Colors(i, :), ...
                        'LineStyle', obj.LineStyles{i}, ...
                        'LineWidth', 2, ...
                        'DisplayName', results{i}.protocolName);
                elseif isfield(results{i}, 'diversityHistory') && ~isempty(results{i}.diversityHistory)
                    yyaxis right;
                    plot(results{i}.diversityHistory, ...
                        'Color', obj.Colors(i, :), ...
                        'LineStyle', obj.LineStyles{i}, ...
                        'LineWidth', 1.5, ...
                        'Marker', obj.Markers{i}, ...
                        'MarkerSize', 4, ...
                        'DisplayName', [results{i}.protocolName ' (Diversity)']);
                    yyaxis left;
                end
            end
            
            xlabel('Iteration/Packet', 'FontSize', 13, 'FontWeight', 'bold');
            ylabel('Fitness Value', 'FontSize', 13, 'FontWeight', 'bold');
            title('Algorithm Convergence Comparison', 'FontSize', 15, 'FontWeight', 'bold');
            legend('Location', 'best');
            grid on;
            box on;
            hold off;
        end
    end
end