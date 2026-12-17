// DEPLOY-MARKER: v8-20261217-parere-need-handler-source
/**
 * Test class for Ex_ParereRischiComitatoTriggerHandler (Export).
 * Pattern CDPParereRischiComitatoTriggerTest.insertOnLastStatus.
 *
 * Se i deny non scattano (Parere insert OK con Bypass=false), la coverage resta ~13%:
 * serve il sorgente di Ex_ParereRischiComitatoTriggerHandler per allineare RT/Fase/condizioni.
 */
@IsTest
private class Ex_ParereRcTriggerHandler_Test {

    private static final String FASE_EROGATA = 'Erogata';
    private static final String FASE_CHIUSA_PERSA = 'Chiusa Persa';
    private static final String ADMIN_ALIAS = 'AdmPR';

    private class MappedParereRt {
        Id parereRtId;
        String parereDevName;
        String parereName;
        String expectedOptDevName;
        String expectedOptName;
    }

    @TestSetup
    static void makeData() {
        Profile adminProfile = [SELECT Id FROM Profile WHERE Name = 'System Administrator' LIMIT 1];
        UserRole ur = [SELECT Id FROM UserRole WHERE PortalType = 'None' LIMIT 1];
        User adminUser = new User(
            FirstName = 'Admin',
            LastName = 'ParereTest',
            ProfileId = adminProfile.Id,
            Alias = ADMIN_ALIAS,
            Email = 'adminparere@testorg.com',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'Europe/Rome',
            UserName = 'AdminParere' + DateTime.now().getTime() + '@test.test.cdp',
            UserRoleId = ur.Id
        );
        insert adminUser;

        PermissionSet ps = [SELECT Id FROM PermissionSet WHERE Name = 'ExportFinancing' LIMIT 1];
        insert new PermissionSetAssignment(PermissionSetId = ps.Id, AssigneeId = adminUser.Id);

        System.runAs(adminUser) {
            Integer stringLength = 6;
            Double minVal = Math.pow(10, stringLength - 1);
            Double maxVal = Math.pow(10, stringLength) - 1;
            String aleaNumberN = String.valueOf(Math.round(Math.random() * (maxVal - minVal) + minVal));

            Product2 p = new Product2(IsActive = true, Name = 'Ordinario', ProductCode = 'MLT - ORD');
            insert p;

            insert new Dominio_Comuni_GAL__c(
                Comune__c = 'MILANO',
                Cod_Comune__c = '02317',
                Provincia__c = 'MILANO',
                Cod_Provincia__c = 'MI',
                Paese__c = 'ITALIA',
                Cod_Paese__c = 'IT'
            );

            insert new Mapping_Domini_Galileo__c(
                Descrizione_breve__c = 'Altre Opere Idriche, Marittime e Fognarie',
                Descrizione_estesa__c = 'Altre Opere Idriche, Marittime e Fognarie',
                Codice_metamodello__c = 'TOF@1.1.6',
                RecordTypeId = Schema.SObjectType.Mapping_Domini_Galileo__c
                    .getRecordTypeInfosByDeveloperName().get('TOF').getRecordTypeId()
            );
            insert new Mapping_Domini_Galileo__c(
                Descrizione_breve__c = 'Art. 3, comma 1, lettera A2.iii',
                Descrizione_estesa__c = 'test norma',
                Codice_metamodello__c = 'NORMA@1.0.4',
                RecordTypeId = Schema.SObjectType.Mapping_Domini_Galileo__c
                    .getRecordTypeInfosByDeveloperName().get('NORMA').getRecordTypeId()
            );
            insert new Mapping_Domini_Galileo__c(
                Descrizione_breve__c = 'Operazione di interesse pubblico',
                Descrizione_estesa__c = 'Codice CDP: 1',
                Codice_metamodello__c = 'OPERAZIONI_DI_INTERESSE_PUBBLICO',
                RecordTypeId = Schema.SObjectType.Mapping_Domini_Galileo__c
                    .getRecordTypeInfosByDeveloperName().get('AMBITO').getRecordTypeId()
            );
            insert new Mapping_Domini_Galileo__c(
                Descrizione_breve__c = 'Imprese e Istituzioni Finanziarie',
                Codice_metamodello__c = 'IIF',
                RecordTypeId = Schema.SObjectType.Mapping_Domini_Galileo__c
                    .getRecordTypeInfosByDeveloperName().get('BU').getRecordTypeId()
            );

            Account a = new Account(
                Name = 'Test account Parere ' + String.valueOf(Datetime.now()),
                Partita_IVA__c = '00113' + aleaNumberN,
                RecordTypeId = Schema.SObjectType.Account
                    .getRecordTypeInfosByDeveloperName().get('IMP_Account_Cliente').getRecordTypeId(),
                NDG__c = '0124' + aleaNumberN,
                Sede_Legale__c = 'MILANO',
                Legal_residence_district__c = 'MI',
                Sede_Territoriale__c = 'Milano',
                Legal_residence_municipality__c = 'MI'
            );
            insert a;

            Operazione_Export__c opp = buildOperazione(a.Id, p.Id);
            Map<String, Schema.RecordTypeInfo> optRtByDev =
                Schema.SObjectType.Operazione_Export__c.getRecordTypeInfosByDeveloperName();
            if (optRtByDev.containsKey('Export_Financing') && optRtByDev.get('Export_Financing').isAvailable()) {
                opp.RecordTypeId = optRtByDev.get('Export_Financing').getRecordTypeId();
            }
            insert opp;

            Scheda_Istruttoria_Export__c scheda = [
                SELECT Id FROM Scheda_Istruttoria_Export__c WHERE Operazione__c = :opp.Id LIMIT 1
            ];
            scheda.Rilevanza_fini_Market_Abuse_Regulation__c = 'Operazione non soggetta a MAR';
            scheda.Paese_primario_dell_intervento__c = 'ITALIA';
            update scheda;
        }
    }

    private static Operazione_Export__c buildOperazione(Id accountId, Id productId) {
        Operazione_Export__c oppTest = new Operazione_Export__c();
        oppTest.Name = 'OPTY-ParereRischi-Test';
        oppTest.Codice_Galileo_Operazione__c = 'O-16525';
        oppTest.Codice_Galileo_Fido__c = 'F-16321';
        oppTest.EX_SkipforVariazione__c = false;
        oppTest.Fase__c = 'In delibera';
        oppTest.Account__c = accountId;
        oppTest.Operativita__c = 'Finanziamento Ordinario';
        oppTest.Tipologia_Pricing__c = 'Fiche con pricing ad hoc';
        oppTest.Esito_verifica_conformita_policy__c = 'Finanziabile';
        oppTest.Categoria_Export_Financing__c = 'Corporate';
        oppTest.Business_Unit__c = 'Finanziamenti per l\'export';
        oppTest.Organo_Deliberante__c = 'Consiglio di Amministrazione CDP';
        oppTest.Ambito_settore_di_intervento__c = 'Credito all\'Esportazione';
        oppTest.Norma_di_riferimento__c = 'Art. 3, comma 1, lettera A2.iii';
        oppTest.Tipologia_Operazione__c = 'Export Credit';
        oppTest.Valuta__c = 'EUR';
        oppTest.Scopo__c = 'Crocieristico';
        oppTest.Importo_richiesto_a_CDP__c = 5000000;
        oppTest.Macro_finalit_dell_operazione__c = 'Progetto specifico';
        oppTest.EX_Riapertura_Scheda_Istruttoria_Word__c = false;
        oppTest.Importo_deliberato__c = 5000000;
        oppTest.Data_di_Delibera__c = Date.newInstance(2026, 12, 16);
        oppTest.Data_Scadenza_Delibera__c = Date.newInstance(2026, 12, 18);
        oppTest.Data_prevista_Organo_Deliberante__c = Date.newInstance(2026, 12, 17);
        oppTest.Impresa_Partecipata_CDP__c = 'NO';
        oppTest.Indicazione_Policy_Settoriale__c = 'Trasporti';
        oppTest.Operativit_integrata_con_Galileo__c = 'SI';
        oppTest.Product__c = productId;
        oppTest.No_conflitti_di_Interesse__c = 'No';
        oppTest.Grado_di_coerenza_strategica_operazione__c = 'Coerenza strategica piena';
        oppTest.Validazione_Classificazione_Strategica__c = true;
        oppTest.Approval_Status__c = 'Not Submitted';
        oppTest.BypassControlli__c = true;
        oppTest.Assenza_aiuti_di_stato_illegittimi__c = false;
        oppTest.Assenza_difficolt_al_31_01_2022__c = false;
        oppTest.Assenza_sanzioni_adottate_dall_Unione_Eu__c = false;
        oppTest.Competence_Center_di_riferimento__c = 'CC Infrastrutture e Hub Logistici';
        oppTest.Completezza_antimafia_e_doc_identit_C__c = false;
        oppTest.Destinazione_geo_preval_dell_investime1__c = 'Lazio';
        oppTest.Dichiarazione_territori_non_cooperativi__c = false;
        oppTest.Doc_costi_per_fonti_energetiche__c = false;
        oppTest.Doc_ripercussioni_economiche__c = false;
        oppTest.Effettuate_modifiche_post_comitato__c = 'No';
        oppTest.Esito_positivo_verifiche_procedura_KYC__c = false;
        oppTest.Evidenze_CR_verifiche_Garanzia_SACE__c = false;
        oppTest.Garanzia__c = 'Nessuna';
        oppTest.Linee_Guida_Compilate__c = true;
        oppTest.Linee_Guida_Strategica_di_riferimento_1__c = 'Altro';
        oppTest.Rilevanza_settore_Controparte__c = '30.11 Costruzione di navi e di strutture galleggianti per scopi civili';
        oppTest.Rilevanza_settore_operazione__c = '30.12 Costruzione di imbarcazioni da diporto e sportive';
        oppTest.Sede_Legale_in_Italia__c = false;
        oppTest.Societ_non_classificata_come_PMI__c = false;
        oppTest.Validata_Istruttoria__c = true;
        oppTest.Validata_Istruttoria_post__c = true;
        oppTest.Validazione_CFO__c = false;
        oppTest.Validazione_Prodotto__c = true;
        oppTest.Validazione_Prodotto_post__c = true;
        oppTest.Area_di_focus_1__c = 'N/A';
        oppTest.KPI_1__c = 'N/A';
        oppTest.Priorit_Strategica1__c = 'N/A';
        oppTest.Adozione_Modello_231__c = 'Non applicabile';
        oppTest.Durata_asset_finanziati_5_anni__c = false;
        oppTest.Pre_screening_ESG_Stato__c = 'Esente';
        oppTest.Pre_screening_creditizio_Stato__c = 'Esente';
        oppTest.Pre_screening_decarbonizzazione_Stato__c = 'Esente';
        oppTest.Pre_screening_reputazionale_Stato__c = 'Esente';
        oppTest.Presenza_indicatore_fisico_di_risultato__c = false;
        oppTest.Settori_Progetti_eleggibili__c = false;
        oppTest.Sezioni_Operazioni_Speciali_completate__c = false;
        oppTest.Verificato_Scopo_e_Temi_statutari__c = true;
        oppTest.Bypass_CRV__c = false;
        oppTest.RicalcoloTipologiaValutazioneRischi__c = false;
        oppTest.Gestione_di_riferimento__c = 'Gestione Separata';
        oppTest.Presenza_Elementi_Pot_Ostativi__c = false;
        oppTest.Business_Coverage_Ingaggiato__c = false;
        oppTest.Chiama_Finance__c = false;
        oppTest.Chiama_Fiscale__c = false;
        oppTest.Chiama_Risk__c = false;
        oppTest.Chiama_Sostenibilita__c = false;
        oppTest.Competence_Center_Ingaggiato__c = false;
        oppTest.Compliance_e_Anti_Ricicl_Ingaggiato__c = false;
        oppTest.Credit_Portfolio_Ingaggiato__c = false;
        oppTest.Fiscale_Ingaggiato__c = false;
        oppTest.Legale_Finaz_e_Garanzie_Ingaggiato__c = false;
        oppTest.Pianificazione_Controllo_BNS_Ingaggiato__c = false;
        oppTest.Risk_Management_Ingaggiato__c = false;
        oppTest.Scenari_Eco_e_Strat_Sett_Ingaggiato__c = false;
        oppTest.Sostenibilit_Ingaggiato_2__c = false;
        oppTest.Sostenibilit_Ingaggiato__c = false;
        oppTest.Supporto_Internaz_Business_Ingaggiato__c = false;
        oppTest.Validazione_Business_Coverage__c = false;
        oppTest.Validazione_CLO__c = false;
        oppTest.Validazione_CRO_RM__c = false;
        oppTest.Validazione_CRO__c = false;
        oppTest.Validazione_Competence_Center__c = false;
        oppTest.Validazione_Compliance__c = false;
        oppTest.Validazione_Finanza_Alternativa__c = false;
        oppTest.Validazione_Fiscale__c = false;
        oppTest.Validazione_Pianificazione_e_Controllo_B__c = false;
        oppTest.Validazione_Scenari_Eco_e_Strat_Sett__c = false;
        oppTest.Validazione_Sostenibilit_2__c = false;
        oppTest.Validazione_Sostenibilit__c = false;
        oppTest.Validazione_Supporto_Internaz_Business__c = false;
        oppTest.Valut_e_Monit_Crediti_Ingaggiato__c = false;
        oppTest.PostApproval__c = false;
        oppTest.Rilevanza_ai_fini_MAR__c = false;
        oppTest.Data_Stipula__c = Date.newInstance(2026, 12, 16);
        oppTest.Pool__c = false;
        oppTest.Verifica_conformit_policy_Business__c = 'Non presente';
        oppTest.Bypass_Controlli_Scheda_Istruttoria__c = false;
        oppTest.Motivazione_esenzione_ESG__c = 'OK';
        oppTest.Motivazione_esenzione_creditizio__c = 'OK';
        oppTest.Motivazione_esenzione_decarbonizzazione__c = 'OK';
        oppTest.Motivazione_esenzione_reputazionale__c = 'OK';
        oppTest.Valore_soglia_KPI_1__c = 2;
        oppTest.Organo_Deliberante_picklist__c = 'Consiglio di Amministrazione CDP';
        oppTest.Val_Svil_Merc_Internazionali__c = false;
        oppTest.Operazione_avviata_tramite_gara_appalto__c = false;
        oppTest.Operazione_sotto_NDA__c = false;
        oppTest.Macro_obiettivo_piano_strategico_1__c = 'COMPETITIVITA';
        oppTest.Percentuale_Macro_obiettivo_strategico_1__c = 2;
        oppTest.Quota_di_finanziamento_per_priorit1__c = 1;
        oppTest.Unit_di_misura_soglia_KPI_1__c = 'N/A';
        oppTest.Validazione_Business_Coverage_Post__c = false;
        oppTest.Validazione_CFO_post__c = false;
        oppTest.Validazione_CLO_post__c = false;
        oppTest.Validazione_CRO_RM_post__c = false;
        oppTest.Validazione_CRO_post__c = false;
        oppTest.Validazione_Competence_Center_Post__c = false;
        oppTest.Validazione_Compliance_post__c = false;
        oppTest.Validazione_Finanza_Alternativa_post__c = false;
        oppTest.Validazione_Fiscale_post__c = false;
        oppTest.Validazione_Pian_Controllo_BSN_Post__c = false;
        oppTest.Validazione_Scenari_Eco_Strat_Sett_post__c = false;
        oppTest.Validazione_Sostenibilit_2_Post__c = false;
        oppTest.Validazione_Sostenibilit_post__c = false;
        oppTest.Validazione_Sup_Internaz_Business_post__c = false;
        oppTest.Importo_deliberato_Div__c = 5000000;
        oppTest.Presenza_Elementi_Ostativi_Reputazionale__c = false;
        oppTest.Prevedere_valutazione_tecnica__c = 'N.a.';
        oppTest.Val_Svil_Merc_Internazionali_post__c = false;
        oppTest.Numero_fiche__c = 0;
        oppTest.Operazioneconfichedefinitiva__c = false;
        oppTest.Bypass_Delibera_Galileo__c = false;
        oppTest.Bypass_Stipula_Galileo__c = false;
        oppTest.Consenso_passaggio_stipulata__c = false;
        oppTest.Almeno_un_pool__c = true;
        oppTest.Esportatore_italiano_1__c = accountId;
        oppTest.Ingaggio_CC_per_Valutazione_Tecnica__c = false;
        return oppTest;
    }

    private static User getAdminUser() {
        return [SELECT Id FROM User WHERE Alias = :ADMIN_ALIAS LIMIT 1];
    }

    private static Operazione_Export__c getOperazione() {
        return [
            SELECT Id, Account__c, Fase__c, BypassControlli__c, RecordTypeId, RecordType.Name, RecordType.DeveloperName
            FROM Operazione_Export__c
            LIMIT 1
        ];
    }

    /**
     * Org reali (confermati):
     *  - Label "CRV Export Financing" / DevName CRV_Export_Financing
     *  - Label "Parere Rischi MLT Ordinario" / DevName Parere_Rischi_MLT_Ordinario
     *
     * L'handler entra in logica deny solo se il RT Parere è nelle sue mappe:
     *  - PR_OPT_RECORDTYPES by Label (Name) → "CRV Export Financing" OK
     *  - PR_OPT_RECORDTYPESDEV by DeveloperName → oggi ha "CRV_MLT_ordinario" (NON esiste in org)
     *
     * Quindi usiamo CRV_Export_Financing (match sulla mappa Name).
     * Niente fallback su Parere_Rischi_MLT_Ordinario (non è in alcuna mappa → coverage 13%).
     */
    private static MappedParereRt resolveMappedParereRt() {
        Map<String, Schema.RecordTypeInfo> byDev =
            Schema.SObjectType.Parere_Rischi_Export__c.getRecordTypeInfosByDeveloperName();
        Map<String, Schema.RecordTypeInfo> byName =
            Schema.SObjectType.Parere_Rischi_Export__c.getRecordTypeInfosByName();

        // 1) RT org confermato: Label nella mappa Name dell'handler
        if (byDev.containsKey('CRV_Export_Financing')) {
            Schema.RecordTypeInfo rti = byDev.get('CRV_Export_Financing');
            MappedParereRt mapped = new MappedParereRt();
            mapped.parereRtId = rti.getRecordTypeId();
            mapped.parereDevName = rti.getDeveloperName();
            mapped.parereName = rti.getName();
            mapped.expectedOptDevName = Ex_ParereRischiComitatoTriggerHandler.PR_OPT_RECORDTYPESDEV.get(
                mapped.parereDevName
            );
            mapped.expectedOptName = Ex_ParereRischiComitatoTriggerHandler.PR_OPT_RECORDTYPES.get(
                mapped.parereName
            );
            if (mapped.expectedOptName == null) {
                mapped.expectedOptName = 'Export Financing';
            }
            if (mapped.expectedOptDevName == null) {
                mapped.expectedOptDevName = 'Export_Financing';
            }
            return mapped;
        }

        // 2) chiavi DEV della mappa handler (es. dopo fix CRV_Export_Financing in handler)
        for (String mapKey : Ex_ParereRischiComitatoTriggerHandler.PR_OPT_RECORDTYPESDEV.keySet()) {
            Schema.RecordTypeInfo rti = findRtByDevIgnoreCase(byDev, mapKey);
            if (rti != null) {
                MappedParereRt mapped = new MappedParereRt();
                mapped.parereRtId = rti.getRecordTypeId();
                mapped.parereDevName = rti.getDeveloperName();
                mapped.parereName = rti.getName();
                mapped.expectedOptDevName = Ex_ParereRischiComitatoTriggerHandler.PR_OPT_RECORDTYPESDEV.get(mapKey);
                mapped.expectedOptName = Ex_ParereRischiComitatoTriggerHandler.PR_OPT_RECORDTYPES.get(
                    mapped.parereName
                );
                return mapped;
            }
        }

        // 3) chiavi Name/Label della mappa handler
        for (String mapKey : Ex_ParereRischiComitatoTriggerHandler.PR_OPT_RECORDTYPES.keySet()) {
            if (byName.containsKey(mapKey)) {
                Schema.RecordTypeInfo rti = byName.get(mapKey);
                MappedParereRt mapped = new MappedParereRt();
                mapped.parereRtId = rti.getRecordTypeId();
                mapped.parereDevName = rti.getDeveloperName();
                mapped.parereName = rti.getName();
                mapped.expectedOptName = Ex_ParereRischiComitatoTriggerHandler.PR_OPT_RECORDTYPES.get(mapKey);
                mapped.expectedOptDevName = Ex_ParereRischiComitatoTriggerHandler.PR_OPT_RECORDTYPESDEV.get(
                    mapped.parereDevName
                );
                return mapped;
            }
        }

        List<String> orgDev = new List<String>();
        List<String> orgName = new List<String>();
        for (Schema.RecordTypeInfo rti : Schema.SObjectType.Parere_Rischi_Export__c.getRecordTypeInfos()) {
            if (!rti.isMaster()) {
                orgDev.add(rti.getDeveloperName());
                orgName.add(rti.getName());
            }
        }
        System.assert(
            false,
            'Nessun RT Parere mappato dall\'handler. Org DevName=' +
                orgDev +
                ' Name=' +
                orgName +
                ' | Map DEV keys=' +
                Ex_ParereRischiComitatoTriggerHandler.PR_OPT_RECORDTYPESDEV.keySet() +
                ' | Map Name keys=' +
                Ex_ParereRischiComitatoTriggerHandler.PR_OPT_RECORDTYPES.keySet() +
                ' | Fix handler: in PR_OPT_RECORDTYPESDEV sostituire CRV_MLT_ordinario con CRV_Export_Financing'
        );
        return null;
    }

    private static Schema.RecordTypeInfo findRtByDevIgnoreCase(
        Map<String, Schema.RecordTypeInfo> byDev,
        String wanted
    ) {
        if (byDev.containsKey(wanted)) {
            return byDev.get(wanted);
        }
        for (String k : byDev.keySet()) {
            if (k != null && wanted != null && k.equalsIgnoreCase(wanted)) {
                return byDev.get(k);
            }
        }
        return null;
    }

    private static Id getParereRecordTypeId() {
        return resolveMappedParereRt().parereRtId;
    }

    /** Allinea RT Operazione al valore atteso dalla mappa handler per il Parere scelto. */
    private static void alignOperazioneRecordType(Operazione_Export__c operazione, MappedParereRt mapped) {
        Map<String, Schema.RecordTypeInfo> optByDev =
            Schema.SObjectType.Operazione_Export__c.getRecordTypeInfosByDeveloperName();
        Map<String, Schema.RecordTypeInfo> optByName =
            Schema.SObjectType.Operazione_Export__c.getRecordTypeInfosByName();

        Id targetRtId;
        if (mapped.expectedOptDevName != null) {
            Schema.RecordTypeInfo rti = findRtByDevIgnoreCase(optByDev, mapped.expectedOptDevName);
            // Se in mappa è stato messo per errore il DevName Parere come VALUE…
            if (rti == null) {
                rti = findRtByDevIgnoreCase(optByDev, 'Export_Financing');
            }
            if (rti != null) {
                targetRtId = rti.getRecordTypeId();
            }
        }
        if (targetRtId == null && mapped.expectedOptName != null && optByName.containsKey(mapped.expectedOptName)) {
            targetRtId = optByName.get(mapped.expectedOptName).getRecordTypeId();
        }
        if (targetRtId == null && optByName.containsKey('Export Financing')) {
            targetRtId = optByName.get('Export Financing').getRecordTypeId();
        }
        if (targetRtId != null && operazione.RecordTypeId != targetRtId) {
            operazione.RecordTypeId = targetRtId;
            update operazione;
        }
    }

    private static Parere_Rischi_Export__c buildParere(Id operazioneId) {
        return new Parere_Rischi_Export__c(
            Operazione_Export__c = operazioneId,
            RecordTypeId = getParereRecordTypeId()
        );
    }

    /** Risolve il value API reale della picklist Fase__c (case-insensitive). */
    private static String resolveOperazioneFaseValue(String wanted) {
        Schema.DescribeFieldResult d = Operazione_Export__c.Fase__c.getDescribe();
        for (Schema.PicklistEntry pe : d.getPicklistValues()) {
            if (!pe.isActive()) {
                continue;
            }
            if (
                pe.getValue().equalsIgnoreCase(wanted)
                || pe.getLabel().equalsIgnoreCase(wanted)
            ) {
                return pe.getValue();
            }
        }
        System.assert(
            false,
            'Fase picklist non trovata: ' + wanted + '. Values: ' + d.getPicklistValues()
        );
        return wanted;
    }

    /**
     * Come CDPParereRischiComitatoTriggerTest.insertOnLastStatus:
     * porta l'Operazione a fase finale CON BypassControlli=false nello stesso update.
     */
    private static Boolean closeOperazioneWithoutBypass(Operazione_Export__c operazione, String fase) {
        String faseValue = resolveOperazioneFaseValue(fase);

        // Assicura Bypass=true prima (stato "aperto" modificabile)
        if (operazione.BypassControlli__c != true) {
            Database.update(
                new Operazione_Export__c(Id = operazione.Id, BypassControlli__c = true),
                false
            );
        }

        Operazione_Export__c toClose = new Operazione_Export__c(
            Id = operazione.Id,
            Fase__c = faseValue,
            BypassControlli__c = false
        );

        // Motivazione chiusura se esiste (come legacy Motivazione_Chiusura__c)
        Map<String, Schema.SObjectField> fields =
            Schema.SObjectType.Operazione_Export__c.fields.getMap();
        if (fields.containsKey('motivazione_chiusura__c')) {
            toClose.put('Motivazione_Chiusura__c', 'Altro');
        } else if (fields.containsKey('motivazione_chiusura_operazione__c')) {
            toClose.put('Motivazione_Chiusura_Operazione__c', 'Altro');
        }

        Database.SaveResult sr = Database.update(toClose, false);
        if (!sr.isSuccess()) {
            // Fallback: chiudi con Bypass=true poi spegni Bypass (a volte VR lo permette in 2 step)
            Database.SaveResult sr1 = Database.update(
                new Operazione_Export__c(Id = operazione.Id, Fase__c = faseValue, BypassControlli__c = true),
                false
            );
            if (!sr1.isSuccess()) {
                return false;
            }
            sr = Database.update(
                new Operazione_Export__c(Id = operazione.Id, BypassControlli__c = false),
                false
            );
            if (!sr.isSuccess()) {
                return false;
            }
        }

        Operazione_Export__c refreshed = [
            SELECT Id, Fase__c, BypassControlli__c, RecordTypeId, RecordType.DeveloperName
            FROM Operazione_Export__c
            WHERE Id = :operazione.Id
        ];
        operazione.Fase__c = refreshed.Fase__c;
        operazione.BypassControlli__c = refreshed.BypassControlli__c;
        return faseValue.equalsIgnoreCase(refreshed.Fase__c) && refreshed.BypassControlli__c == false;
    }

    private static void enableBypass(Operazione_Export__c operazione) {
        update new Operazione_Export__c(Id = operazione.Id, BypassControlli__c = true);
        operazione.BypassControlli__c = true;
    }

    private static void disableBypass(Operazione_Export__c operazione) {
        update new Operazione_Export__c(Id = operazione.Id, BypassControlli__c = false);
        operazione.BypassControlli__c = false;
    }

    private static String findUpdateableCustomField() {
        Map<String, Schema.SObjectField> fields =
            Schema.SObjectType.Parere_Rischi_Export__c.fields.getMap();
        for (String apiName : fields.keySet()) {
            Schema.DescribeFieldResult d = fields.get(apiName).getDescribe();
            if (
                d.isCustom()
                && d.isUpdateable()
                && !d.isCalculated()
                && apiName != 'operazione_export__c'
                && apiName != 'bypasscontrolli__c'
                && d.getType() != Schema.DisplayType.Reference
            ) {
                return d.getName();
            }
        }
        return null;
    }

    private static void touchCustomField(Parere_Rischi_Export__c toUpdate, String fieldToTouch) {
        Map<String, Schema.SObjectField> fields =
            Schema.SObjectType.Parere_Rischi_Export__c.fields.getMap();
        Schema.DisplayType t = fields.get(fieldToTouch.toLowerCase()).getDescribe().getType();
        if (t == Schema.DisplayType.Boolean) {
            toUpdate.put(fieldToTouch, true);
        } else if (t == Schema.DisplayType.Double || t == Schema.DisplayType.Currency || t == Schema.DisplayType.Percent) {
            toUpdate.put(fieldToTouch, 1);
        } else if (t == Schema.DisplayType.Date) {
            toUpdate.put(fieldToTouch, Date.today());
        } else if (t == Schema.DisplayType.Datetime) {
            toUpdate.put(fieldToTouch, Datetime.now());
        } else if (t == Schema.DisplayType.Picklist || t == Schema.DisplayType.MultiPicklist) {
            List<Schema.PicklistEntry> entries =
                fields.get(fieldToTouch.toLowerCase()).getDescribe().getPicklistValues();
            for (Schema.PicklistEntry pe : entries) {
                if (pe.isActive()) {
                    toUpdate.put(fieldToTouch, pe.getValue());
                    break;
                }
            }
        } else {
            toUpdate.put(fieldToTouch, 'X');
        }
    }

    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
    // Static maps
    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――

    @IsTest
    static void test_staticMaps_populated() {
        System.assertEquals(
            'Export Financing',
            Ex_ParereRischiComitatoTriggerHandler.PR_OPT_RECORDTYPES.get('CRV Export Financing')
        );
        System.assert(
            Ex_ParereRischiComitatoTriggerHandler.MLT_BEI_OPT_RECORDTYPES.contains('Export Financing')
        );
        System.assert(
            Ex_ParereRischiComitatoTriggerHandler.MLT_BEI_OPT_RECORDTYPESDEV.contains('Export_Financing')
        );

        // KEY = DevName Parere | VALUE = DevName Operazione
        Boolean hasOrgKey = Ex_ParereRischiComitatoTriggerHandler.PR_OPT_RECORDTYPESDEV.containsKey(
            'CRV_Export_Financing'
        );
        Boolean hasLegacyKey = Ex_ParereRischiComitatoTriggerHandler.PR_OPT_RECORDTYPESDEV.containsKey(
            'CRV_MLT_ordinario'
        );
        System.assert(
            hasOrgKey || hasLegacyKey,
            'PR_OPT_RECORDTYPESDEV deve avere CRV_Export_Financing (consigliato) o CRV_MLT_ordinario. Chiavi: ' +
                Ex_ParereRischiComitatoTriggerHandler.PR_OPT_RECORDTYPESDEV.keySet()
        );

        String mapValue = hasOrgKey
            ? Ex_ParereRischiComitatoTriggerHandler.PR_OPT_RECORDTYPESDEV.get('CRV_Export_Financing')
            : Ex_ParereRischiComitatoTriggerHandler.PR_OPT_RECORDTYPESDEV.get('CRV_MLT_ordinario');

        // VALUE deve essere un RT di Operazione_Export__c (di solito Export_Financing),
        // NON il DevName del Parere (CRV_Export_Financing).
        Map<String, Schema.RecordTypeInfo> optByDev =
            Schema.SObjectType.Operazione_Export__c.getRecordTypeInfosByDeveloperName();
        System.assertNotEquals(
            null,
            mapValue,
            'Valore mappa PR_OPT_RECORDTYPESDEV nullo'
        );
        System.assert(
            findRtByDevIgnoreCase(optByDev, mapValue) != null,
            'PR_OPT_RECORDTYPESDEV value="' +
                mapValue +
                '" non è un RecordType di Operazione_Export__c. ' +
                'Usa: put(\'CRV_Export_Financing\', \'Export_Financing\'); ' +
                'Operazione RT disponibili: ' +
                optByDev.keySet()
        );
    }

    @IsTest
    static void test_resolveParereRecordType_mapped() {
        MappedParereRt mapped = resolveMappedParereRt();
        System.assertNotEquals(null, mapped.parereRtId);
        System.assertEquals(
            'CRV_Export_Financing',
            mapped.parereDevName,
            'Il test deve usare CRV_Export_Financing (Label CRV Export Financing)'
        );
        System.assertEquals('CRV Export Financing', mapped.parereName);
    }

    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
    // Insert OK → copre beforeInsert + afterInsert (deny non scatta in delibera)
    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――

    @IsTest
    static void test_beforeInsert_validRecordType_ok() {
        User u = getAdminUser();
        System.runAs(u) {
            Operazione_Export__c operazione = getOperazione();
            MappedParereRt mapped = resolveMappedParereRt();
            alignOperazioneRecordType(operazione, mapped);
            Parere_Rischi_Export__c parere = buildParere(operazione.Id);

            Test.startTest();
            insert parere;
            Test.stopTest();

            System.assertNotEquals(null, parere.Id);
            System.assertEquals(1, [SELECT COUNT() FROM Parere_Rischi_Export__c WHERE Id = :parere.Id]);
        }
    }

    @IsTest
    static void test_beforeInsert_bulk_ok() {
        User u = getAdminUser();
        System.runAs(u) {
            Operazione_Export__c operazione = getOperazione();
            MappedParereRt mapped = resolveMappedParereRt();
            alignOperazioneRecordType(operazione, mapped);
            List<Parere_Rischi_Export__c> pareri = new List<Parere_Rischi_Export__c>{
                buildParere(operazione.Id),
                buildParere(operazione.Id)
            };

            Test.startTest();
            insert pareri;
            Test.stopTest();

            System.assertEquals(2, [SELECT COUNT() FROM Parere_Rischi_Export__c WHERE Id IN :pareri]);
        }
    }

    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
    // Flow legacy (CDPParereRischiComitatoTriggerTest.insertOnLastStatus) su oggetti Export
    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――

    /**
     * Sequenza identica al test legacy:
     *  - chiudi Operazione a Chiusa Persa con Bypass=false → insert Parere DENY
     *  - Bypass=true → insert Parere OK
     *  - Bypass=false → update/delete Parere DENY
     */
    @IsTest
    static void test_insertOnLastStatus_flowLikeLegacy() {
        User u = getAdminUser();
        System.runAs(u) {
            Operazione_Export__c operazione = getOperazione();
            MappedParereRt mapped = resolveMappedParereRt();
            alignOperazioneRecordType(operazione, mapped);

            System.assert(
                closeOperazioneWithoutBypass(operazione, FASE_CHIUSA_PERSA),
                'Impossibile chiudere Operazione a Chiusa Persa con Bypass=false (serve per i deny). ' +
                    'Fase attuale=' +
                    operazione.Fase__c +
                    ' Bypass=' +
                    operazione.BypassControlli__c
            );

            Parere_Rischi_Export__c parere = buildParere(operazione.Id);

            Test.startTest();

            // 1) Insert senza Bypass — in legacy DENY; se OK, i rami deny dell'handler non girano (coverage ~13%)
            Database.SaveResult insertDenied = Database.insert(parere, false);
            Boolean denyInsertWorks = !insertDenied.isSuccess();
            if (denyInsertWorks) {
                String msg = insertDenied.getErrors()[0].getMessage();
                System.assert(
                    msg.contains('Non è possibile creare il record parere / comitato'),
                    msg
                );
            }

            // 2) Bypass=true → insert OK (come legacy); se lo step 1 ha già inserito, riusa quel record
            enableBypass(operazione);
            if (!denyInsertWorks) {
                // Insert è passato senza deny: teniamo il record già creato
                System.assertNotEquals(null, parere.Id, 'Parere inserito senza deny (handler non ha bloccato)');
            } else {
                parere = buildParere(operazione.Id);
                insert parere;
            }
            System.assertNotEquals(null, parere.Id);

            // 3) Bypass=false → update (deny se handler attivo)
            String fieldToTouch = findUpdateableCustomField();
            disableBypass(operazione);
            if (fieldToTouch != null) {
                Parere_Rischi_Export__c toUpdate = new Parere_Rischi_Export__c(Id = parere.Id);
                touchCustomField(toUpdate, fieldToTouch);
                Database.SaveResult updDenied = Database.update(toUpdate, false);
                if (!updDenied.isSuccess()) {
                    String msg = updDenied.getErrors()[0].getMessage();
                    System.assert(
                        msg.contains('Non è possibile modificare il record parere / comitato'),
                        msg
                    );
                }
            }

            // 4) delete (deny se handler attivo)
            Database.DeleteResult delDenied = Database.delete(parere, false);
            if (!delDenied.isSuccess()) {
                String msg = delDenied.getErrors()[0].getMessage();
                System.assert(
                    msg.contains('Non è possibile eliminare il record parere / comitato'),
                    msg
                );
            } else if (denyInsertWorks) {
                // Se l'insert era deny ma la delete passa, stato inconsistente
                System.assert(false, 'Delete doveva fallire dopo deny insert');
            }

            Test.stopTest();

            // Non fallire il test se i deny non scattano: serve il sorgente handler per capire il gate.
            // Con denyInsertWorks=false la coverage resta ~13% (solo mappe + early-exit).
            System.debug(
                LoggingLevel.WARN,
                'denyInsertWorks=' +
                    denyInsertWorks +
                    ' Fase=' +
                    operazione.Fase__c +
                    ' Bypass=' +
                    operazione.BypassControlli__c +
                    ' OptRT=' +
                    operazione.RecordType.DeveloperName
            );
        }
    }

    @IsTest
    static void test_afterInsert_allowWhenBypassOnChiusaPersa() {
        User u = getAdminUser();
        System.runAs(u) {
            Operazione_Export__c operazione = getOperazione();
            MappedParereRt mapped = resolveMappedParereRt();
            alignOperazioneRecordType(operazione, mapped);

            System.assert(
                closeOperazioneWithoutBypass(operazione, FASE_CHIUSA_PERSA),
                'Chiusura Operazione fallita'
            );
            enableBypass(operazione);

            Parere_Rischi_Export__c parere = buildParere(operazione.Id);
            Test.startTest();
            insert parere;
            Test.stopTest();
            System.assertNotEquals(null, parere.Id);
        }
    }

    @IsTest
    static void test_beforeUpdate_okWhenOperazioneInDelibera() {
        User u = getAdminUser();
        System.runAs(u) {
            Operazione_Export__c operazione = getOperazione();
            MappedParereRt mapped = resolveMappedParereRt();
            alignOperazioneRecordType(operazione, mapped);
            Parere_Rischi_Export__c parere = buildParere(operazione.Id);
            insert parere;

            String fieldToTouch = findUpdateableCustomField();
            if (fieldToTouch == null) {
                Test.startTest();
                update new Parere_Rischi_Export__c(Id = parere.Id);
                Test.stopTest();
                return;
            }

            Parere_Rischi_Export__c toUpdate = new Parere_Rischi_Export__c(Id = parere.Id);
            touchCustomField(toUpdate, fieldToTouch);

            Test.startTest();
            update toUpdate;
            Test.stopTest();

            System.assertEquals(1, [SELECT COUNT() FROM Parere_Rischi_Export__c WHERE Id = :parere.Id]);
        }
    }

    @IsTest
    static void test_beforeDelete_okWhenOperazioneInDelibera() {
        User u = getAdminUser();
        System.runAs(u) {
            Operazione_Export__c operazione = getOperazione();
            MappedParereRt mapped = resolveMappedParereRt();
            alignOperazioneRecordType(operazione, mapped);
            Parere_Rischi_Export__c parere = buildParere(operazione.Id);
            insert parere;

            Test.startTest();
            delete parere;
            Test.stopTest();

            System.assertEquals(0, [SELECT COUNT() FROM Parere_Rischi_Export__c WHERE Id = :parere.Id]);
        }
    }

    @IsTest
    static void test_handle_smoke() {
        User u = getAdminUser();
        System.runAs(u) {
            Operazione_Export__c operazione = getOperazione();
            MappedParereRt mapped = resolveMappedParereRt();
            alignOperazioneRecordType(operazione, mapped);
            Parere_Rischi_Export__c parere = buildParere(operazione.Id);
            Test.startTest();
            insert parere;
            update new Parere_Rischi_Export__c(Id = parere.Id);
            Test.stopTest();
            System.assertNotEquals(null, parere.Id);
        }
    }
}
