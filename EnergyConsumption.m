classdef EnergyConsumption
% ENERGYCONSUMPTION - 能耗计算模型（静态类）
    
    methods(Static)
        function E = transmit(distance, packetSize, cfg)
            if isfield(cfg, 'energy')
                energyCfg = cfg.energy;
            else
                energyCfg = cfg;
            end
            
            if isfield(energyCfg, 'elec')
                E_elec = energyCfg.elec * packetSize;
            elseif isfield(energyCfg, 'txCircuit')
                E_elec = energyCfg.txCircuit * packetSize;
            else
                E_elec = 50e-9 * packetSize;
            end
            
            if isfield(energyCfg, 'amp')
                E_amp = energyCfg.amp * packetSize * distance^2.5;
            else
                E_amp = 10e-12 * packetSize * distance^2.5;
            end
            
            envFactor = 1 + 0.1*randn();
            E = (E_elec + E_amp) * max(0.5, envFactor);
        end
        
        function E = receive(packetSize, cfg)
            if isfield(cfg, 'energy')
                energyCfg = cfg.energy;
            else
                energyCfg = cfg;
            end
            
            if isfield(energyCfg, 'recv')
                E = energyCfg.recv * packetSize;
            elseif isfield(energyCfg, 'rxCircuit')
                E = energyCfg.rxCircuit * packetSize;
            else
                E = 50e-9 * packetSize;
            end
        end
    end
end