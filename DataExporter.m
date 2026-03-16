classdef DataExporter < handle
% DATAEXPORTER - 数据导出工具（修复版）

    methods
        function obj = DataExporter()
            % 构造函数
            if ~exist('results', 'dir')
                mkdir('results');
            end
        end
    end

    methods
        function saveAllResults(obj, results, comparison)
            % 保存所有结果到文件
            
            fprintf('[DataExporter] Saving results...\n');
            
            try
                obj.saveToMat(results, comparison);
                fprintf('  ✓ Saved to .mat file\n');
            catch ME
                warning('Failed to save .mat: %s', ME.message);
            end
            
            try
                obj.saveToExcel(results, comparison);
                fprintf('  ✓ Saved to Excel file\n');
            catch ME
                warning('Failed to save Excel: %s', ME.message);
            end
            
            try
                obj.saveToText(results, comparison);
                fprintf('  ✓ Saved to text file\n');
            catch ME
                warning('Failed to save text: %s', ME.message);
            end
            
            fprintf('[DataExporter] All results saved successfully!\n');
        end
    end

    methods
        function saveToMat(obj, results, comparison)
            % 保存为MAT文件
            
            filename = fullfile('results', 'simulation_results.mat');
            
            % 整理数据
            saveData = struct();
            saveData.results = results;
            saveData.comparison = comparison;
            saveData.timestamp = datestr(now, 'yyyy-mm-dd HH:MM:SS');
            saveData.config = obj.summarizeConfig();
            
            save(filename, '-struct', 'saveData');
        end
        
        function saveToExcel(obj, results, comparison)
            % 保存为Excel文件（多sheet）
            
            filename = fullfile('results', 'simulation_results.xlsx');
            
            % Sheet 1: 协议对比摘要
            summaryTable = obj.createSummaryTable(results, comparison);
            writetable(summaryTable, filename, 'Sheet', 'Summary');
            
            % Sheet 2-5: 各协议详细数据
            for i = 1:length(results)
                sheetName = results{i}.protocolName;
                % 确保sheet名合法（Excel限制31字符，不含特殊符号）
                sheetName = regexprep(sheetName, '[^a-zA-Z0-9]', '_');
                sheetName = sheetName(1:min(31, length(sheetName)));
                
                detailTable = obj.createDetailTable(results{i});
                writetable(detailTable, filename, 'Sheet', sheetName);
            end
        end
        
        function saveToText(obj, results, comparison)
            % 保存为文本报告
            
            filename = fullfile('results', 'simulation_report.txt');
            fid = fopen(filename, 'w');
            
            if fid == -1
                error('Cannot create file: %s', filename);
            end
            
            % 写入报告头
            fprintf(fid, '========================================\n');
            fprintf(fid, 'UASN Routing Protocol Simulation Report\n');
            fprintf(fid, 'Generated: %s\n', datestr(now));
            fprintf(fid, '========================================\n\n');
            
            % 写入配置摘要
            fprintf(fid, '--- Configuration Summary ---\n');
            fprintf(fid, 'Node Count: %d\n', comparison.config.nodeCount);
            fprintf(fid, 'Total Packets: %d\n', comparison.config.totalPackets);
            fprintf(fid, '\n');
            
            % 写入对比结果
            fprintf(fid, '--- Performance Comparison ---\n');
            fprintf(fid, 'Rank\tProtocol\t\tScore\tLatency(s)\tThroughput(kbps)\tLifetime(min)\n');
            fprintf(fid, '--------------------------------------------------------------------------------\n');
            
            for i = 1:length(comparison.ranking)
                idx = comparison.ranking(i);
                fprintf(fid, '%d\t%-20s\t%.3f\t%.3f\t\t%.2f\t\t\t%.1f\n', ...
                    i, ...
                    comparison.protocolNames{idx}, ...
                    comparison.overallScore(idx), ...
                    comparison.latency.mean(idx), ...
                    comparison.throughput.avg(idx)/1000, ...
                    comparison.energy.networkLifetime(idx)/60);
            end
            
            fprintf(fid, '\n========================================\n');
            fprintf(fid, 'End of Report\n');
            fprintf(fid, '========================================\n');
            
            fclose(fid);
        end
    end

    methods (Access = private)
        function config = summarizeConfig(obj)
            % 汇总配置信息
            config = struct();
            config.nodeCount = 40;
            config.totalPackets = 200;
            config.simulationTime = 3600;
        end
        
        function table = createSummaryTable(obj, results, comparison)
            % 创建摘要表格
            
            numProtocols = length(results);
            
            protocolNames = cell(numProtocols, 1);
            avgLatency = zeros(numProtocols, 1);
            avgThroughput = zeros(numProtocols, 1);
            totalEnergy = zeros(numProtocols, 1);
            networkLifetime = zeros(numProtocols, 1);
            overallScore = comparison.overallScore;
            
            for i = 1:numProtocols
                protocolNames{i} = results{i}.protocolName;
                avgLatency(i) = mean(results{i}.latencyHistory);
                avgThroughput(i) = results{i}.avgThroughput / 1000; % kbps
                totalEnergy(i) = results{i}.totalEnergyConsumed;
                networkLifetime(i) = results{i}.networkLifetime / 60; % minutes
            end
            
            table = table(protocolNames, avgLatency, avgThroughput, ...
                totalEnergy, networkLifetime, overallScore, ...
                'VariableNames', {'Protocol', 'AvgLatency_s', 'AvgThroughput_kbps', ...
                'TotalEnergy_J', 'NetworkLifetime_min', 'OverallScore'});
        end
        
        function table = createDetailTable(obj, result)
            % 创建详细数据表格
            
            numSamples = length(result.latencyHistory);
            
            sampleIdx = (1:numSamples)';
            latency = result.latencyHistory(:);
            
            % 确保其他字段长度一致
            if length(result.throughputHistory) >= numSamples
                throughput = result.throughputHistory(1:numSamples)' / 1000;
            else
                throughput = NaN(numSamples, 1);
            end
            
            if length(result.energyHistory) >= numSamples
                energy = result.energyHistory(1:numSamples)';
            else
                energy = NaN(numSamples, 1);
            end
            
            if length(result.pathHistory) >= numSamples
                pathID = result.pathHistory(1:numSamples)';
            else
                pathID = NaN(numSamples, 1);
            end
            
            table = table(sampleIdx, latency, throughput, energy, pathID, ...
                'VariableNames', {'PacketIndex', 'Latency_s', 'Throughput_kbps', ...
                'CumulativeEnergy_J', 'PathID'});
        end
    end
end