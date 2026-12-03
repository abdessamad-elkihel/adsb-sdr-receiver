function NL = cprNL(lat)
% Nombre de zones de longitude (NL) pour une latitude donnée,
% selon la définition du Compact Position Reporting (CPR) ADS-B, avec Nz = 15.
    Nz = 15;
    lat = abs(lat);
    if lat == 0
        NL = 59;
    elseif lat == 87
        NL = 2;
    elseif lat > 87
        NL = 1;
    else
        a = 1 - cos(pi / (2 * Nz));
        b = cos(pi / 180 * lat)^2;
        NL = floor(2 * pi / acos(1 - a / b));
    end
end
