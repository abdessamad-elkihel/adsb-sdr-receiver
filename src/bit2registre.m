function [registre] = bit2registre(vector, lon_ref, lat_ref)
    
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%% Paramètres %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
                                                                                                         %
    flight_ftc = [9:18, 20:22];         % FTC correspondant à des trames de position en vol              %
    ground_position_ftc = 5:8;          % FTC pour des trames de position au sol                         %
    airborne_velocity_ftc = 19;         % FTC pour la vitesse en vol                                     %
    taille_preambule = 8;               % Longueur du préambule en bits                                  %
                                                                                                         %
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

    %%% Initialisation de la structure registre (AVANT le test CRC) %%%
    registre = struct('adresse', [], 'format', [], 'type', [], 'nom', [], ...
                      'altitude', [], 'timeFlag', [], 'cprFlag', [], ...
                      'latitude', [], 'longitude', []);

    %%% Décodage CRC et vérification de l'intégrité du message %%%
    [donnees_decodees, erreur_detectee] = decoder_CRC(vector); 
    
    if erreur_detectee
        disp('Erreur détectée dans le message reçu.');
        return;   % registre vide retourné proprement
    end

    disp('%%%%% Début du Message %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%');
    disp('Aucune erreur détectée. Le message est intègre.');

    vector = donnees_decodees';

    %%% Format de la trame %%%
    registre.format = bin2dec(num2str(vector(1:5)));
    disp("Format: " + registre.format + " (Trame ADSB)");

    %%% Adresse de l'avion %%%
    OACI_interval = 16 - taille_preambule + [1 24];
    registre.adresse = dec2hex(bin2dec(num2str(vector(OACI_interval(1):OACI_interval(2)))));
    disp("Adresse de l'avion: " + registre.adresse);

    %%% Extraction des bits de la trame ADSB %%%
    adsb_msg = vector(33:88);  
    
    %%% Extraction du CPR Flag %%%
    registre.cprFlag = bin2dec(num2str(adsb_msg(22)));
    disp("CPR Flag: " + registre.cprFlag);

    %%% Extraction du Time Flag %%%
    registre.timeFlag = bin2dec(num2str(adsb_msg(21)));
    disp("Time Flag: " + registre.timeFlag);

    %%% Extraction du FTC %%%
    registre.type = bi2de(adsb_msg(1:5), 'left-msb');
    disp("Type du message ADSB: " + registre.type + " qui correspond à un:");          


%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%% Identification de l'avion %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

    if 1 <= registre.type && registre.type <= 4

            disp("################ Message d'identification ################");

            %%% Catégorie de l'appareil %%%
            cat = bi2de(adsb_msg(6:8), 'left-msb');  
            disp("Catégorie de l'appareil: " + cat);
            
            %%% Nom de l'appareil %%%
            nom_decode = [];
            bits_nom = adsb_msg(8:56);
            
            for k = 0:1:7
                segment_encode = bits_nom(k*6+1 : (k+1)*6);
                nom_decode = [nom_decode, decoder_nom(num2str(segment_encode'))];
            end
            registre.nom = strjoin(cellstr(nom_decode), '');
            disp("Nom de l'appareil: " + registre.nom);
    end
        
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%% Position au sol %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

    if ismember(registre.type, ground_position_ftc) 
            
            disp("################ Message de position au sol ################")
            
            disp("Altitude de l'aéroport: " + 166 + " ft");

            %%% indicateur du mouvement %%%
            mouvement_identif = bi2de(vector(38:44)', 'left-msb');
            disp("Indicateur de Mouvement: " + mouvement_identif);

            %%% indicateur du statut %%%
            status = bi2de(adsb_msg(6:7), 'left-msb');
            disp("Statut: " + status); 
            
            %%% Extraction et conversion de la latitude et la longitude %%%
            latitude_sol_encodee  = [adsb_msg(14:20) adsb_msg(23:39)];
            longitude_sol_encodee = adsb_msg(40:56);
            [registre.latitude, registre.longitude] = decoder_lat_lon(registre.cprFlag, lat_ref, latitude_sol_encodee, lon_ref, longitude_sol_encodee);
            
            disp("Latitude: "  + registre.latitude  + "°");
            disp("Longitude: " + registre.longitude + "°");
    end


%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%% Position en vol %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

    if ismember(registre.type, flight_ftc)
            
            disp("################ Message de position en vol #################");
            
            %%% Indicateur du statut %%%
            status = bi2de(adsb_msg(6:7), 'left-msb');
            disp("Statut: " + status); 
            
            %%% Indicateur du type d'antenne %%%
            type_antenne = bi2de(adsb_msg(8), 'left-msb');
            disp("Type de l'antenne: " + type_antenne); 
           
            %%% Altitude %%%
            registre.altitude = decoder_altitude(adsb_msg(9:20));
            disp("Altitude: " + registre.altitude + " ft");
            
            %%% Extraction et conversion de la latitude et la longitude %%%
            latitude_encodee  = adsb_msg(23:39);
            longitude_encodee = adsb_msg(40:56);
            [registre.latitude, registre.longitude] = decoder_lat_lon(registre.cprFlag, lat_ref, latitude_encodee, lon_ref, longitude_encodee);

            disp("Latitude: "  + registre.latitude  + "°");
            disp("Longitude: " + registre.longitude + "°");
    end


%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%% Vitesse en vol %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

    if ismember(registre.type, airborne_velocity_ftc) 
   
            disp("################ Message de la vitesse en vol #################");
            
            %%% Sous-Type %%%
            sous_type = bi2de(adsb_msg(6:8), 'left-msb');
            if sous_type == 2
                sous_type_str = "Vitesse supersonique";
            elseif sous_type == 1
                sous_type_str = "Vitesse Normale";
            else
                sous_type_str = "Sous-type " + sous_type;
            end
            disp("Type de la vitesse: " + sous_type_str);
           
            %% Velocity over ground (sous-types 1 et 2)
            if sous_type == 1 || sous_type == 2
                
                intent_change = adsb_msg(9);
                disp("Indice intent Change: " + intent_change);
                
                ifr_cap = adsb_msg(10);
                disp("ifr_cap_flag: " + ifr_cap);

                nav_acc_cat = bi2de(adsb_msg(11:13), 'left-msb');
                disp("Catégorie de la précision de navigation pour la vitesse: " + nav_acc_cat);
                
                direction_est_west = adsb_msg(14);
                if direction_est_west == 0
                    disp("Direction de la vitesse Est/West: Est");
                else
                    disp("Direction de la vitesse Est/West: West");
                end
            
                vitesse_est_west = bi2de(adsb_msg(15:24), 'left-msb');
                if vitesse_est_west == 0
                    disp("Pas d'informations sur la vitesse Est/West.")
                else
                    if sous_type == 2
                        vitesse_est_west = vitesse_est_west * 4;
                    end
                    disp("Vitesse Est/West: " + vitesse_est_west + " kt");
                end

                direction_nord_sud = adsb_msg(25);
                if direction_nord_sud == 0
                    disp("Direction de la vitesse Nord/Sud: Nord");
                else
                    disp("Direction de la vitesse Nord/Sud: Sud");
                end

                vitesse_nord_sud = bi2de(adsb_msg(26:35), 'left-msb');
                if vitesse_nord_sud == 0
                    disp("Pas d'informations sur la vitesse Nord/Sud.")
                else
                    if sous_type == 2
                        vitesse_nord_sud = vitesse_nord_sud * 4;
                    end
                    disp("Vitesse Nord/Sud: " + vitesse_nord_sud + " kt");
                end

                source_taux_vertical = adsb_msg(36);
                if source_taux_vertical == 0
                    disp("Source du taux vertical: GNSS");
                else
                    disp("Source du taux vertical: Baro");
                end

                signe_vertical_rate = adsb_msg(37);
                if signe_vertical_rate == 0
                    disp("Signe du taux vertical: up");
                else
                    disp("Signe du taux vertical: down");
                end
                
                taux_vertical = bi2de(adsb_msg(38:46)', 'left-msb');
                taux_vertical = taux_vertical * 64;
                disp("Taux vertical: " + taux_vertical + " ft/min");
                
                bds = adsb_msg(49);
                if bds == 0
                    disp("Différence géométrique/baro: Above baro alt.");
                else
                    disp("Différence géométrique/baro: Below baro alt.");
                end

                diff_alt = bi2de(adsb_msg(50:56)', 'left-msb');
                diff_alt = diff_alt * 25;
                disp("Différence géométrique/baro: " + diff_alt + " ft");
            end

            %% Airspeed and heading (sous-types 3 et 4)
            if sous_type == 3 || sous_type == 4

                status = adsb_msg(14);
                if status == 0
                    disp("Statut: Cap magnétique indisponible.");
                else
                    disp("Statut: Cap magnétique disponible");
                    cap_magnetique = bi2de(adsb_msg(15:24), 'left-msb') / 1024 * 360;
                    disp("Cap magnétique: " + cap_magnetique + "°");
                end
                
                type_ias_tas = adsb_msg(10);
                if type_ias_tas == 0
                    disp("Type vitesse: IAS");
                else
                    disp("Type vitesse: TAS");
                end
            
                airspeed = bi2de(adsb_msg(26:35), 'left-msb');
                if airspeed == 0
                    disp("Pas d'informations sur la vitesse en vol.")
                else
                    if sous_type == 4
                        airspeed = airspeed * 4;
                    end
                    disp("Vitesse en vol: " + airspeed + " kt");
                end

                source_taux_vertical = adsb_msg(36);
                if source_taux_vertical == 0
                    disp("Source du taux vertical: GNSS");
                else
                    disp("Source du taux vertical: Baro");
                end

                signe_vertical_rate = adsb_msg(37);
                if signe_vertical_rate == 0
                    disp("Signe du taux vertical: up");
                else
                    disp("Signe du taux vertical: down");
                end
                
                taux_vertical = bi2de(adsb_msg(38:46)', 'left-msb');
                taux_vertical = taux_vertical * 64;
                disp("Taux vertical: " + taux_vertical + " ft/min");

                bds = adsb_msg(49);
                if bds == 0
                    disp("Différence géométrique/baro: Above baro alt.");
                else
                    disp("Différence géométrique/baro: Below baro alt.");
                end

                diff_alt = bi2de(adsb_msg(50:56)', 'left-msb');
                diff_alt = diff_alt * 25;
                disp("Différence géométrique/baro: " + diff_alt + " ft");
            end

    end % end vitesse en vol

    disp('%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%% Fin du Message. %%%%%%%');

end % end de la fonction
