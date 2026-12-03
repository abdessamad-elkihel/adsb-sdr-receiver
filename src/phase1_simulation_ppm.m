
clear all; close all;

% --- Paramètres ---
fc       = 1090e6;          % Fréquence centrale 1090 MHz
Tsym     = 1e-6;            % Durée symbole 1µs
fs       = 20e6;            % Taux d'échantillonnage (6 MHz recommandé pour USRP)
Ts       = 1/fs;            
Fs       = round(Tsym/Ts);  % Facteur de suréchantillonnage
gain     = 70;              
duration = 0.05;            % durée pour simulation/acquisition radio (en s)
                            % en simulation : 0.05 s (Nb bits)
                            % en acquisition : 5s

% Nb : nombre de bits pour cette configuration
Nb = duration / Tsym;
% Nsamples : nombre d'échantillons pour cette configuration
Nsamples = duration / Ts;

NFFT     = 256;             % Taille de la FFT pour visualisation de la psd

Eb_N0_dB = 0:1:10;          % Eb/N0 en dB de 0 à 10 dB 

BER = zeros(1, length(Eb_N0_dB));% vecteur pour Bit Error Rate 
errors = 2000;                   % Critère d'arrêt de la simulation Monte Carlo de BER

Ns = Nsamples / Nb;      

%% 1- Traitement pour un seul train binaire
% -------------------------------------------------------------------------

% Génération du train binaire (bits_tx)
bits_tx = randi([0 1], 1, 1000);

bits_tx_10 = bits_tx(1:10);        
figure;
plot(bits_tx_10);
grid on;
title("bits tx");

% Génération des impulsions de modulation (p0, p1)
p0 = [zeros(1, Nsamples/(2*Nb)), ones(1,  Nsamples/(2*Nb))];
p1 = [ones(1, Nsamples/(2*Nb)), zeros(1,  Nsamples/(2*Nb))];

figure;
plot(p0);
grid on;
title("p0");

figure;
plot(p1);
grid on;
title("p1");


% Signal (sl)
sl = [];
for k = 1:length(bits_tx)
    if bits_tx(k) == 0
        sl = [sl, p0];
    else
        sl = [sl, p1];
    end
end

%% Illustration temporelle d'un signal PPM (A faire pour un seul train binaire sans bruit) %%%

Ns = Nsamples / Nb;         
sl_10 = sl(1:10*Ns);        

figure;
plot(sl_10);
grid on;
ylim([-0.5 1.5]);
title('Signal PPM - 10 premiers symboles');
xlabel('Indices temporels');
ylabel('Amplitude');


%% DSP expérimentale (A faire pour un seul train binaire sans bruit) %%%
% A comparer avec votre calcul théorique 
nfft = 512;        

S_freq = fftshift(fft(sl, nfft));
DSP = (1/(fs * nfft)) * abs(S_freq).^2;
DSP_norm = DSP/max(DSP);

[DSP_welch, f_welch] = pwelch(sl, rectwin(nfft), [], nfft, fs, 'centered');
DSP_welch_norm = DSP_welch/max(DSP_welch);
figure;
plot(DSP_welch_norm);
grid on;
title("DSP welch normalized")

figure;
plot(DSP_norm);
grid on;
title("DSP normalized")


            
Tc = Tsym / 2;             

f = linspace(-fs/2, fs/2, nfft); 

DSP_theo = (sinc(f * Tc)).^2; 

DSP_welch_dB = 10 * log10(DSP_welch / max(DSP_welch));
DSP_theo_dB  = 10 * log10(DSP_theo / max(DSP_theo));


figure();
plot(f/1e6, DSP_welch_dB, 'b', 'LineWidth', 1.5, 'DisplayName', 'Simulation ');
hold on;
plot(f/1e6, DSP_theo_dB, 'r--', 'LineWidth', 1.5, 'DisplayName', 'Théorie ');

grid on;
xlabel('Fréquence (MHz)');
ylabel('Densité Spectrale de Puissance (dB)');
title('comparaison de la DSP');
xlim([-10 10]);
ylim([-50 2]);




%% 2- Simulation Monte Carlo (point d'arrêt errors=2000)
% -------------------------------------------------------------------------

Eb_N0_dB = 0:1:10;
BER = zeros(1, length(Eb_N0_dB));
errors_target = 2000;


Eb = sum(p1.^2); 


h1 = fliplr(p1);
h0 = fliplr(p0);
%% A faire pour chaque valeur de Eb_N0_dB (boucle à construire + Chaine de Comm)

for i = 1:length(Eb_N0_dB)
    
    total_erreurs = 0;
    total_bits = 0;
    
    % --- Génération de bruit à partir de Eb_NO_dB (noise) ---
    snr_lin = 10^(Eb_N0_dB(i)/10);
    N0 = Eb / snr_lin;
    sigma = sqrt(N0/2);
    
    while total_erreurs < errors_target
        
        % Génération du train binaire (bits_tx)
        bits_tx_loop = randi([0 1], 1, 1000);
        
        % Signal (sl)
        sl_loop = [];
        for k = 1:length(bits_tx_loop)
            if bits_tx_loop(k) == 0
                sl_loop = [sl_loop, p0];
            else
                sl_loop = [sl_loop, p1];
            end
        end
        
     
        noise = sigma * randn(1, length(sl_loop));
        
        % Signal bruité (yl)
        rl = sl_loop + noise;
        
        % Signal après matched filter p*(-t) (rl)   
        r1 = conv(rl, h1, 'same');  
        r0 = conv(rl, h0, 'same');  
        
        % Décision selon maximum de vraisemblance - ML (rm)
        bits_decides = zeros(1, length(bits_tx_loop));
        for k = 1:length(bits_tx_loop)
            % Instant d'échantillonnage au milieu du symbole
            inst = (k-1)*Ns + round(Ns/2); 
            
            if r1(inst) > r0(inst)
                bits_decides(k) = 1;
            else
                bits_decides(k) = 0;
            end
        end
        
        % Compter le nombre d'erreurs cumulés 
        nb_erreurs = sum(bits_tx_loop ~= bits_decides);
        
     
        total_erreurs = total_erreurs + nb_erreurs;
        total_bits = total_bits + length(bits_tx_loop);
        
    end 
    
       % Calcul de BER
    BER(i) = total_erreurs / total_bits;
    fprintf('SNR: %d dB fini | BER: %e\n', Eb_N0_dB(i), BER(i));
    
end

% plot en semi-logarithmique de BER en fonction de Eb/N0 en dB et
% comparaison avec la probabilité d'erreur théorique
BER_theo = 0.5 * erfc(sqrt(10.^(Eb_N0_dB/10) / 2));

figure;
semilogy(Eb_N0_dB, BER, 'bo-', 'LineWidth', 1.5, 'DisplayName', 'Simulation Monte-Carlo');
hold on;
semilogy(Eb_N0_dB, BER_theo, 'r--', 'LineWidth', 1.5, 'DisplayName', 'Théorie (PPM)');
grid on;
xlabel('E_b/N_0 (dB)');
ylabel('Taux d''erreur binaire (BER)');
title('Courbe de BER : Simulation vs Théorie');
legend;




%% CRC - Phase1

poly = [1 1 1 1 1 1 1 1 1 1 1 1 1 0 1 0 0 0 0 0 0 1 0 0 1];

% Créer les objets CRC
crcGen = comm.CRCGenerator('Polynomial', poly);
crcDet = comm.CRCDetector('Polynomial', poly);

% Tâche 1 : sans erreur
msg = randi([0 1], 88, 1);       

codeword = crcGen(msg);           

[~, err_flag] = crcDet(codeword);

fprintf('=== Sans erreur ===\n');
fprintf('Erreur détectée : %d (attendu : 0)\n', err_flag);

% Tâche 2 : 1 bit flippé
codeword_error = codeword;
codeword_error(40) = ~codeword_error(40);  

[~, err_flag_error] = crcDet(codeword_error);

fprintf('\n=== Avec 1 bit flippé (bit 40) ===\n');
fprintf('Erreur détectée : %d (attendu : 1)\n', err_flag_error);


%% Phase2
% Charger les trames
load('adsb_msgs.mat'); 

lat_ref = 44.83;  
lon_ref = -0.71;

% Décoder toutes les trames
for i = 1:size(adsb_msgs, 2)
    fprintf('\n=== Trame %d ===\n', i);
    registre = bit2registre(adsb_msgs(:,i), lon_ref, lat_ref);
end