function r = cprMod(x, y)
% Modulo toujours positif utilisé par le décodage CPR : r = x - y * floor(x / y).
    r = x - y * floor(x / y);
end
