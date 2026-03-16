classdef AcousticChannel
% ACOUSTICCHANNEL - 水声信道模型（静态类）
    
    methods(Static)
        function quality = linkQuality(node1, node2, network)
            % 计算链路质量 (0-1)
            cfg = network.Config;
            pos = network.NodePositions;
            
            dist = network.distance(node1, node2);
            
            % Thorp吸收模型
            f = cfg.acoustic.frequency / 1000; % kHz
            alpha = AcousticChannel.absorption(f);
            
            % 传输损失
            TL = 20*log10(dist) + alpha*dist/1000;
            
            % 信噪比
            SNR = cfg.acoustic.txPower - TL - cfg.acoustic.noiseLevel;
            
            % 转换为质量指标
            quality = 1 / (1 + exp(-(SNR-10)/5));
            
            % 深度影响
            avgDepth = (pos(node1,4) + pos(node2,4))/2;
            depthFactor = 1 - 0.3*(avgDepth/cfg.network.depth);
            
            % 多径衰落（Rayleigh简化）
            multipath = raylrnd(0.8) / sqrt(pi/2);
            
            quality = quality * depthFactor * multipath;
            quality = max(0.1, min(1, quality));
        end
        
        function alpha = absorption(f)
            % Thorp吸收系数 dB/km
            if f > 0.4
                alpha = 0.11*f^2/(1+f^2) + 44*f^2/(4100+f^2) + 2.75e-4*f^2 + 0.003;
            else
                alpha = 0.002 + 0.11*f^2/(1+f^2) + 0.011*f^2;
            end
        end
        
        function delay = propagationDelay(dist, soundSpeed)
            delay = dist / soundSpeed;
        end
    end
end