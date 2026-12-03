clear all; close all;

% --- Paramètres ---
fc       = 1090e6;          % Fréquence centrale 1090 MHz
Tsym     = 1e-6;            % Durée symbole 1µs
fs       = 6e6;             % Taux d'échantillonnage (6 MHz recommandé pour USRP)
Ts       = 1/fs;            
Fs       = round(Tsym/Ts);  % Facteur de suréchantillonnage
gain     = 70;              
duration = 5;               
seuil_detection = 0.5;      % Seuil de corrélation normalisée (tester de 0,3 à 0,8)

numSamples = fs * duration; 
fprintf('=== Récepteur ADS-B — USRP B205mini ===\n');

% =========================================================================
%  ACQUISITION USRP
% =========================================================================
% Note: Vérifiez que le SerialNum correspond bien à votre USRP
rx = comm.SDRuReceiver( ...
    'Platform',        'B200',      ... 
    'SerialNum',       'XXXXXXX',   ... % a mettre jour selon votre module USRP
    'CenterFrequency', fc,          ... 
    'Gain',            gain,        ... 
    'SampleRate',      fs,          ... 
    'SamplesPerFrame', numSamples,  ... 
    'OutputDataType',  'double');       

fprintf('Acquisition en cours (%d s)...\n', duration);
[samples, ~, lost] = rx();
if lost > 0, warning('Échantillons perdus : %d', lost); end
release(rx);

% Signal  = load('RadioSignal.mat'); % Signal pre-capturé
% samples = Signal.rcv;

% Traitement sur l'enveloppe (ADS-B est modulé en amplitude/PPM)
magSamples = abs(samples).'; 

% =========================================================================
%  GÉNÉRATION DU PRÉAMBULE (Standard Mode S)
% =========================================================================
Tp_samples = 8 * Fs; 
sp = zeros(1, Tp_samples);

% Impulsions à 0, 1, 3.5 et 4.5 µs
sp(1 : round(0.5*Fs)) = 1;                         
sp(round(1*Fs)+1 : round(1.5*Fs)) = 1;               
sp(round(3.5*Fs)+1 : round(4*Fs)) = 1;           
sp(round(4.5*Fs)+1 : round(5*Fs)) = 1;           

preambleTemplate = sp;
energy_sp = sum(sp.^2);

% =========================================================================
%  DÉTECTION PAR CORRÉLATION 
% =========================================================================
fprintf('Calcul de la corrélation...\n');

N    = length(magSamples);
Lsp  = length(sp);

% Corrélation normalisée glissante
corr_out = zeros(1, N - Lsp);
for k = 1:N - Lsp
    segment     = magSamples(k : k + Lsp - 1);
    energie_seg = sum(segment.^2);
    if energie_seg > 0
        corr_out(k) = sum(segment .* sp) / sqrt(energie_seg * energy_sp);
    end
end

% Détecter les indices > seuil
indices_bruts = find(corr_out > seuil_detection);

% Supprimer les doublons trop proches (une seule détection par trame)
frame_len         = 120 * Fs;   % 120µs en samples
indices_detection = [];
i = 1;
while i <= length(indices_bruts)
    indices_detection(end+1) = indices_bruts(i);
    next = find(indices_bruts > indices_bruts(i) + frame_len/2, 1);
    if isempty(next), break; end
    i = next;
end

fprintf('Trames détectées : %d\n', length(indices_detection));

% =========================================================================
%  DÉMODULATION PPM + DÉCISION ML
% =========================================================================

% Impulsions PPM
p0 = [zeros(1, Fs/2), ones(1,  Fs/2)];  % bit 0
p1 = [ones(1,  Fs/2), zeros(1, Fs/2)];  % bit 1

h0 = fliplr(p0);   % matched filter bit 0
h1 = fliplr(p1);   % matched filter bit 1

% Coordonnées de référence (Rennes)
lat_ref =  48.11;
lon_ref = -1.67;

bits_tous  = [];
registres  = {};

for idx = 1:length(indices_detection)

    debut_data = indices_detection(idx) + Tp_samples;
    fin_data   = debut_data + 112 * Fs - 1;

    if fin_data > N, continue; end

    trame = magSamples(debut_data : fin_data);

    % Matched filter
    r1 = conv(trame, h1, 'same');
    r0 = conv(trame, h0, 'same');

    % Décision ML bit à bit
    bits = zeros(1, 112);
    for k = 1:112
        inst = (k-1)*Fs + round(Fs/2);
        if inst > length(r1), break; end
        bits(k) = double(r1(inst) > r0(inst));
    end

    bits_tous(end+1, :) = bits;

    % Décodage ADS-B
    fprintf('\n=== Trame %d (sample %d) ===\n', idx, indices_detection(idx));
    try
        reg = bit2registre(bits', lon_ref, lat_ref);
        registres{end+1} = reg;
    catch e
        fprintf('Erreur décodage trame %d : %s\n', idx, e.message);
    end
end

% =========================================================================
%  TABLEAU RÉCAPITULATIF
% =========================================================================
fprintf('\n\n========== RÉCAPITULATIF ==========\n');
fprintf('%-6s | %-8s | %-4s | %-4s | %-12s | %-12s | %-8s\n', ...
        'Trame','ICAO','DF','FTC','Latitude','Longitude','Altitude');
fprintf('%s\n', repmat('-', 1, 70));

for i = 1:length(registres)
    r = registres{i};
    fprintf('%-6d | %-8s | %-4s | %-4s | %-12s | %-12s | %-8s\n', ...
        i, ...
        string(r.adresse), ...
        string(r.format),  ...
        string(r.type),    ...
        string(r.latitude), ...
        string(r.longitude), ...
        string(r.altitude));
end

% Compter les avions distincts
adresses = {};
for i = 1:length(registres)
    if ~isempty(registres{i}.adresse)
        adresses{end+1} = registres{i}.adresse;
    end
end
fprintf('\nAvions distincts détectés : %d\n', length(unique(adresses)));

plot(abs(samples(1:10000)));
title('Signal brut');