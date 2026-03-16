function result = hasPath(G, s, t)
% HASPATH - 检查图中两节点之间是否存在路径
% 兼容不同 MATLAB 版本

    try
        % 尝试使用 MATLAB 内置函数（如果存在）
        result = haspath(G, s, t);
    catch
        % 备用方案：使用 conncomp 或 shortestpath
        try
            % 方法1：使用 conncomp 检查是否在同一连通分量
            bins = conncomp(G);
            result = (bins(s) == bins(t));
        catch
            try
                % 方法2：尝试计算最短路径
                [~, dist] = shortestpath(G, s, t);
                result = ~isinf(dist) && ~isempty(dist);
            catch
                % 方法3：手动 BFS
                result = bfsCheck(G, s, t);
            end
        end
    end
end

function result = bfsCheck(G, startNode, targetNode)
    % 手动 BFS 实现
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
        
        % 获取邻居
        try
            neigh = neighbors(G, current);
            for i = 1:length(neigh)
                if ~visited(neigh(i))
                    visited(neigh(i)) = true;
                    queue(end+1) = neigh(i);
                end
            end
        catch
            % 如果 neighbors 失败，尝试通过边查找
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