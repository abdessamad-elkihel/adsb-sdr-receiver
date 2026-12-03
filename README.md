# Récepteur ADS-B sur radio logicielle (MATLAB, USRP B205mini)

Projet de 2e année, CentraleSupélec (campus de Rennes) : un récepteur ADS-B
(signaux à 1090 MHz émis par les avions), de la simulation de la couche physique au
décodage des trames.

Auteurs : Abdessamad Elkihel, Zakaria Ennoumi

## Ce qui a été fait

**1. Simulation de la couche physique** (`src/phase1_simulation_ppm.m`)
- Modulation PPM, canal AWGN, filtres adaptés et décision au maximum de vraisemblance
- DSP simulée (méthode de Welch) comparée à la DSP théorique
- Simulation Monte-Carlo du taux d'erreur binaire : le BER simulé suit la courbe
  théorique de 0 à 10 dB

| BER simulé vs théorie | DSP simulée vs théorique |
|---|---|
| ![BER](docs/ber_simulation_vs_theorie.png) | ![DSP](docs/dsp_simulee_vs_theorique.png) |

**2. Décodage des trames (couche MAC)** (`src/phase2_decodage_trames.m`)
- Vérification CRC-24, adresse OACI, altitude, position (décodage CPR) et indicatif
- Testé sur 27 trames réelles pré-démodulées : les 27 passent le CRC, et la trajectoire
  d'un avion en croisière (~35 000 ft) est reconstruite

**3. Réception réelle avec l'USRP** (`src/phase3_*.m`)
- Acquisition à 1090 MHz, détection des trames par corrélation avec le préambule
- Les trames sont bien détectées, mais aucune ne passe le CRC. Causes probables :
  SNR trop faible (antenne en intérieur) et synchronisation PPM imprécise.
  Pistes : antenne extérieure, filtrage, recherche du meilleur instant d'échantillonnage.

## Organisation

```
src/
  phase1_simulation_ppm.m      simulation PPM, DSP, BER
  phase2_decodage_trames.m     décodage d'un lot de trames
  phase3_signal_enregistre.m   chaîne de réception sur un signal enregistré
  phase3_acquisition_usrp.m    acquisition en direct avec l'USRP
  bit2registre.m               trame de 112 bits -> champs décodés
  decoder_CRC.m, decoder_altitude.m, decoder_lat_lon.m, decoder_nom.m
  cprNL.m, cprMod.m            fonctions CPR
```

Prérequis : MATLAB avec Communications Toolbox, et le support package USRP pour la phase 3.
Les fichiers de données du TP ne sont pas inclus dans ce dépôt.
