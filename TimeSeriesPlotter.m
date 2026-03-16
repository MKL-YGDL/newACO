classdef TimeSeriesPlotter < handle
% TIMESERIESPLOTTER - 时间序列绘图器（修复版）

    properties
        Config
        Colors = [
            0.2 0.6 0.8;
            0.9 0.4 0.2;
            0.4 0.7 0.4;
            0.8 0.3 0.8
        ];
        LineStyles = {'-', '--', '-.', ':'};
    end

    methods
        function obj = TimeSeriesPlotter(cfg)
            obj.Config = cfg;
        end
    end

    methods
        function plotMetricsOverTime(obj, results)
            % 绘制各指标随时间变化（修复图例错误）
            
            numProtocols = length(results);
            
            % ===== 修复：正确提取协议名称 =====
            protocolNames = cell(numProtocols, 1);
            for i = 1:numProtocols
                protocolNames{i} = results{i}.protocolName;
            end
            
            % 创建子图
            figure('Name', 'Metrics Over Time', 'Position', [100, 100, 1200, 800]);
            
            % 1. 延迟时序
            subplot(2, 2, 1);
            obj.plotLatencyTimeSeries(results, protocolNames);
            
            % 2. 吞吐量时序
            subplot(2, 2, 2);
            obj.plotThroughputTimeSeries(results, protocolNames);
            
            % 3. 能耗累积
            subplot(2, 2, 3);
            obj.plotEnergyAccumulation(results, protocolNames);
            
            % 4. 路径切换
            subplot(2, 2, 4);
            obj.plotPathSwitching(results, protocolNames);
            
            % 添加总标题
            sgtitle('Network Performance Metrics Over Time', ...
                'FontSize', 16, 'FontWeight', 'bold');
        end
        
        function plotLatencyTimeSeries(obj, results, protocolNames)
            numProtocols = length(results);
            hold on;
            
            for i = 1:numProtocols
                timeData = results{i}.packetTimes;
                latencyData = results{i}.latencyHistory;
                
                if ~isempty(timeData) && ~isempty(latencyData)
                    % 确保长度一致
                    minLen = min(length(timeData), length(latencyData));
                    plot(timeData(1:minLen), latencyData(1:minLen), ...
                        'Color', obj.Colors(i, :), ...
                        'LineStyle', obj.LineStyles{i}, ...
                        'LineWidth', 1.5, ...
                        'DisplayName', protocolNames{i});
                end
            end
            
            xlabel('Time (s)', 'FontSize', 11);
            ylabel('Latency (s)', 'FontSize', 11);
            title('End-to-End Latency', 'FontSize', 12, 'FontWeight', 'bold');
            
            % ===== 修复：正确使用legend =====
            legend(protocolNames, 'Location', 'best', 'FontSize', 9);
            
            grid on;
            box on;
            hold off;
        end
        
        function plotThroughputTimeSeries(obj, results, protocolNames)
            numProtocols = length(results);
            hold on;
            
            for i = 1:numProtocols
                if ~isempty(results{i}.throughputTime) && ~isempty(results{i}.throughputHistory)
                    timeData = results{i}.throughputTime;
                    throughputData = results{i}.throughputHistory / 1000; % kbps
                    
                    minLen = min(length(timeData), length(throughputData));
                    plot(timeData(1:minLen), throughputData(1:minLen), ...
                        'Color', obj.Colors(i, :), ...
                        'LineStyle', obj.LineStyles{i}, ...
                        'LineWidth', 1.5);
                end
            end
            
            xlabel('Time (s)', 'FontSize', 11);
            ylabel('Throughput (kbps)', 'FontSize', 11);
            title('Instant Throughput', 'FontSize', 12, 'FontWeight', 'bold');
            legend(protocolNames, 'Location', 'best', 'FontSize', 9);
            grid on;
            box on;
            hold off;
        end
        
        function plotEnergyAccumulation(obj, results, protocolNames)
            numProtocols = length(results);
            hold on;
            
            for i = 1:numProtocols
                if ~isempty(results{i}.energyHistory)
                    energyData = results{i}.energyHistory;
                    timeAxis = (1:length(energyData)) * obj.Config.traffic.packetInterval;
                    
                    plot(timeAxis, energyData, ...
                        'Color', obj.Colors(i, :), ...
                        'LineStyle', obj.LineStyles{i}, ...
                        'LineWidth', 1.5);
                end
            end
            
            xlabel('Time (s)', 'FontSize', 11);
            ylabel('Cumulative Energy (J)', 'FontSize', 11);
            title('Energy Consumption', 'FontSize', 12, 'FontWeight', 'bold');
            legend(protocolNames, 'Location', 'best', 'FontSize', 9);
            grid on;
            box on;
            hold off;
        end
        
        function plotPathSwitching(obj, results, protocolNames)
            numProtocols = length(results);
            hold on;
            
            for i = 1:numProtocols
                if ~isempty(results{i}.pathHistory)
                    pathData = results{i}.pathHistory;
                    timeAxis = 1:length(pathData);
                    
                    % 使用阶梯图显示路径切换
                    stairs(timeAxis, pathData, ...
                        'Color', obj.Colors(i, :), ...
                        'LineStyle', obj.LineStyles{i}, ...
                        'LineWidth', 1.5);
                end
            end
            
            xlabel('Packet Index', 'FontSize', 11);
            ylabel('Path ID', 'FontSize', 11);
            title('Path Switching Dynamics', 'FontSize', 12, 'FontWeight', 'bold');
            legend(protocolNames, 'Location', 'best', 'FontSize', 9);
            grid on;
            box on;
            hold off;
        end
    end
end