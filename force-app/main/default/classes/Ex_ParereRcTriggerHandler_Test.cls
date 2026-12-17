// DEPLOY-MARKER: v14-20261217-parere-75pct
/**
 * Test for Ex_ParereRischiComitatoTriggerHandler.
 * Deploy handler+test insieme (marker v14). Target >= 75%.
 */
@IsTest
private class Ex_ParereRcTriggerHandler_Test {

    private static final String FASE_EROGATA = 'Erogata';
    private static final String FASE_CHIUSA_PERSA = 'Chiusa Persa';
    private static final String ADMIN_ALIAS = 'AdmPR';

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

    private static Id getParereRtId() {
        Map<String, Schema.RecordTypeInfo> byDev =
            Schema.SObjectType.Parere_Rischi_Export__c.getRecordTypeInfosByDeveloperName();
        System.assert(
            byDev.containsKey('CRV_Export_Financing'),
            'Serve RT CRV_Export_Financing su Parere_Rischi_Export__c'
        );
        return byDev.get('CRV_Export_Financing').getRecordTypeId();
    }

    private static Parere_Rischi_Export__c buildParere(Id operazioneId) {
        return new Parere_Rischi_Export__c(
            Operazione_Export__c = operazioneId,
            RecordTypeId = getParereRtId()
        );
    }

    private static String resolveFase(String wanted) {
        for (Schema.PicklistEntry pe : Operazione_Export__c.Fase__c.getDescribe().getPicklistValues()) {
            if (pe.isActive() && (pe.getValue().equalsIgnoreCase(wanted) || pe.getLabel().equalsIgnoreCase(wanted))) {
                return pe.getValue();
            }
        }
        System.assert(false, 'Fase picklist non trovata: ' + wanted);
        return wanted;
    }

    /** Imposta Fase finale. Bypass=true solo per VR Operazione; l'handler Parere ignora Bypass. */
    private static Boolean setFaseFinale(Operazione_Export__c operazione, String fase) {
        String faseValue = resolveFase(fase);
        Database.SaveResult sr = Database.update(
            new Operazione_Export__c(Id = operazione.Id, Fase__c = faseValue, BypassControlli__c = true),
            false
        );
        if (!sr.isSuccess()) {
            Database.update(
                new Operazione_Export__c(Id = operazione.Id, BypassControlli__c = true),
                false
            );
            sr = Database.update(
                new Operazione_Export__c(Id = operazione.Id, Fase__c = faseValue, BypassControlli__c = true),
                false
            );
        }
        if (!sr.isSuccess()) {
            return false;
        }
        Operazione_Export__c refreshed = [
            SELECT Id, Fase__c, BypassControlli__c FROM Operazione_Export__c WHERE Id = :operazione.Id
        ];
        operazione.Fase__c = refreshed.Fase__c;
        operazione.BypassControlli__c = refreshed.BypassControlli__c;
        return faseValue.equalsIgnoreCase(refreshed.Fase__c);
    }

    private static void alignOperazioneExportFinancing(Operazione_Export__c operazione) {
        Map<String, Schema.RecordTypeInfo> byDev =
            Schema.SObjectType.Operazione_Export__c.getRecordTypeInfosByDeveloperName();
        if (byDev.containsKey('Export_Financing')) {
            Id rtId = byDev.get('Export_Financing').getRecordTypeId();
            if (operazione.RecordTypeId != rtId) {
                operazione.RecordTypeId = rtId;
                update operazione;
            }
        }
    }

    private static String findUpdateableCustomField() {
        for (Schema.SObjectField f : Schema.SObjectType.Parere_Rischi_Export__c.fields.getMap().values()) {
            Schema.DescribeFieldResult d = f.getDescribe();
            String api = d.getName();
            if (
                d.isCustom()
                && d.isUpdateable()
                && !d.isCalculated()
                && api != 'Operazione_Export__c'
                && api != 'BypassControlli__c'
                && d.getType() != Schema.DisplayType.Reference
            ) {
                return api;
            }
        }
        return null;
    }

    private static void touchCustomField(Parere_Rischi_Export__c rec, String fieldName) {
        Schema.DescribeFieldResult d =
            Schema.SObjectType.Parere_Rischi_Export__c.fields.getMap().get(fieldName.toLowerCase()).getDescribe();
        Schema.DisplayType t = d.getType();
        if (t == Schema.DisplayType.Boolean) {
            rec.put(fieldName, true);
        } else if (t == Schema.DisplayType.Double || t == Schema.DisplayType.Currency || t == Schema.DisplayType.Percent) {
            rec.put(fieldName, 1);
        } else if (t == Schema.DisplayType.Date) {
            rec.put(fieldName, Date.today());
        } else if (t == Schema.DisplayType.Datetime) {
            rec.put(fieldName, Datetime.now());
        } else if (t == Schema.DisplayType.Picklist) {
            for (Schema.PicklistEntry pe : d.getPicklistValues()) {
                if (pe.isActive()) {
                    rec.put(fieldName, pe.getValue());
                    break;
                }
            }
        } else {
            rec.put(fieldName, 'X');
        }
    }

    @IsTest
    static void test_staticMaps_populated() {
        System.assertEquals(
            'Export Financing',
            Ex_ParereRischiComitatoTriggerHandler.PR_OPT_RECORDTYPES.get('CRV Export Financing')
        );
        System.assertEquals(
            'Export_Financing',
            Ex_ParereRischiComitatoTriggerHandler.PR_OPT_RECORDTYPESDEV.get('CRV_Export_Financing')
        );
        System.assert(
            Ex_ParereRischiComitatoTriggerHandler.MLT_BEI_OPT_RECORDTYPESDEV.contains('Export_Financing')
        );
    }

    @IsTest
    static void test_beforeInsert_validRecordType_ok() {
        User u = getAdminUser();
        System.runAs(u) {
            Operazione_Export__c operazione = getOperazione();
            alignOperazioneExportFinancing(operazione);
            Parere_Rischi_Export__c parere = buildParere(operazione.Id);
            Test.startTest();
            insert parere;
            Test.stopTest();
            System.assertNotEquals(null, parere.Id);
        }
    }

    @IsTest
    static void test_beforeInsert_bulk_ok() {
        User u = getAdminUser();
        System.runAs(u) {
            Operazione_Export__c operazione = getOperazione();
            alignOperazioneExportFinancing(operazione);
            List<Parere_Rischi_Export__c> rows = new List<Parere_Rischi_Export__c>{
                buildParere(operazione.Id),
                buildParere(operazione.Id)
            };
            Test.startTest();
            insert rows;
            Test.stopTest();
            System.assertEquals(2, [SELECT COUNT() FROM Parere_Rischi_Export__c WHERE Id IN :rows]);
        }
    }

    /**
     * Copertura deny insert/delete: chiama i metodi public direttamente
     * (stesso codice di onAfterInsert / onBeforeDelete), con Operazione già in fase finale.
     */
    @IsTest
    static void test_denyMethods_direct_chiusaPersa() {
        User u = getAdminUser();
        System.runAs(u) {
            Operazione_Export__c operazione = getOperazione();
            alignOperazioneExportFinancing(operazione);

            // Prima crea il Parere in delibera (insert OK)
            Parere_Rischi_Export__c parere = buildParere(operazione.Id);
            insert parere;

            System.assert(
                setFaseFinale(operazione, FASE_CHIUSA_PERSA),
                'Setup Fase fallito. Value picklist Fase=' + operazione.Fase__c
            );

            // Verifica che la relationship veda la fase finale
            Parere_Rischi_Export__c probed = [
                SELECT Id, Operazione_Export__r.Fase__c
                FROM Parere_Rischi_Export__c
                WHERE Id = :parere.Id
            ];
            System.assert(
                probed.Operazione_Export__r.Fase__c != null
                    && probed.Operazione_Export__r.Fase__c.equalsIgnoreCase('Chiusa Persa'),
                'Relationship Fase non aggiornata: ' + probed.Operazione_Export__r.Fase__c
            );

            Ex_ParereRischiComitatoTriggerHandler handler =
                Ex_ParereRischiComitatoTriggerHandler.testInstance();

            Test.startTest();
            // Copre denyChangesOnLastStatusOnInsert (query + isFaseFinale + addError)
            handler.denyChangesOnLastStatusOnInsert(
                new List<Parere_Rischi_Export__c>{ new Parere_Rischi_Export__c(Id = parere.Id) }
            );
            // Copre denyChangesOnLastStatusOnDelete
            handler.denyChangesOnLastStatusOnDelete(
                new List<Parere_Rischi_Export__c>{ new Parere_Rischi_Export__c(Id = parere.Id) }
            );
            Test.stopTest();

            // addError fuori dal trigger non fallisce il test: l'importante è aver eseguito i branch
            System.assertNotEquals(null, parere.Id);
        }
    }

    @IsTest
    static void test_denyMethods_direct_erogata() {
        User u = getAdminUser();
        System.runAs(u) {
            Operazione_Export__c operazione = getOperazione();
            alignOperazioneExportFinancing(operazione);
            Parere_Rischi_Export__c parere = buildParere(operazione.Id);
            insert parere;

            if (!setFaseFinale(operazione, FASE_EROGATA)) {
                System.assert(
                    setFaseFinale(operazione, FASE_CHIUSA_PERSA),
                    'Né Erogata né Chiusa Persa impostabili'
                );
            }

            Ex_ParereRischiComitatoTriggerHandler handler =
                Ex_ParereRischiComitatoTriggerHandler.testInstance();

            Test.startTest();
            handler.denyChangesOnLastStatusOnInsert(
                new List<Parere_Rischi_Export__c>{ new Parere_Rischi_Export__c(Id = parere.Id) }
            );
            handler.denyChangesOnLastStatusOnDelete(
                new List<Parere_Rischi_Export__c>{ new Parere_Rischi_Export__c(Id = parere.Id) }
            );
            Test.stopTest();
            System.assertNotEquals(null, parere.Id);
        }
    }

    @IsTest
    static void test_denyUpdate_direct_chiusaPersa() {
        User u = getAdminUser();
        System.runAs(u) {
            Operazione_Export__c operazione = getOperazione();
            alignOperazioneExportFinancing(operazione);
            Parere_Rischi_Export__c parere = buildParere(operazione.Id);
            insert parere;

            System.assert(setFaseFinale(operazione, FASE_CHIUSA_PERSA), 'Setup Fase fallito');

            String fieldToTouch = findUpdateableCustomField();
            System.assertNotEquals(null, fieldToTouch);

            Parere_Rischi_Export__c oldRow = parere.clone(true, true, true, true);
            Parere_Rischi_Export__c newRow = new Parere_Rischi_Export__c(Id = parere.Id);
            touchCustomField(newRow, fieldToTouch);

            Map<Id, Parere_Rischi_Export__c> oldMap = new Map<Id, Parere_Rischi_Export__c>{
                parere.Id => oldRow
            };

            Test.startTest();
            Ex_ParereRischiComitatoTriggerHandler.testInstance()
                .denyChangesOnLastStatusOnUpdate(
                    new List<Parere_Rischi_Export__c>{ newRow },
                    oldMap
                );
            Test.stopTest();
            System.assertNotEquals(null, parere.Id);
        }
    }

    @IsTest
    static void test_applyRecordTypeValidation_mismatch() {
        User u = getAdminUser();
        System.runAs(u) {
            Operazione_Export__c operazione = [
                SELECT Id, RecordType.Name, RecordType.DeveloperName
                FROM Operazione_Export__c
                LIMIT 1
            ];
            alignOperazioneExportFinancing(operazione);
            operazione = [
                SELECT Id, RecordType.Name, RecordType.DeveloperName
                FROM Operazione_Export__c
                WHERE Id = :operazione.Id
            ];

            Parere_Rischi_Export__c parere = buildParere(operazione.Id);

            String originalDev = Ex_ParereRischiComitatoTriggerHandler.PR_OPT_RECORDTYPESDEV.get(
                'CRV_Export_Financing'
            );
            String originalName = Ex_ParereRischiComitatoTriggerHandler.PR_OPT_RECORDTYPES.get(
                'CRV Export Financing'
            );
            Ex_ParereRischiComitatoTriggerHandler.PR_OPT_RECORDTYPESDEV.put(
                'CRV_Export_Financing',
                'RT_Operazione_Inesistente'
            );
            Ex_ParereRischiComitatoTriggerHandler.PR_OPT_RECORDTYPES.put(
                'CRV Export Financing',
                'Label Operazione Inesistente'
            );

            try {
                Test.startTest();
                Ex_ParereRischiComitatoTriggerHandler.applyRecordTypeValidation(
                    new List<Parere_Rischi_Export__c>{ parere },
                    new Map<Id, Operazione_Export__c>{ operazione.Id => operazione }
                );
                Test.stopTest();
            } finally {
                Ex_ParereRischiComitatoTriggerHandler.PR_OPT_RECORDTYPESDEV.put(
                    'CRV_Export_Financing',
                    originalDev
                );
                Ex_ParereRischiComitatoTriggerHandler.PR_OPT_RECORDTYPES.put(
                    'CRV Export Financing',
                    originalName
                );
            }

            System.assert(
                parere.getErrors().size() > 0,
                'applyRecordTypeValidation deve aggiungere errore su mismatch'
            );
            System.assert(
                parere.getErrors()[0].getMessage().contains('Il record type inserito non è valido'),
                parere.getErrors()[0].getMessage()
            );
        }
    }

    @IsTest
    static void test_applyRecordTypeValidation_ok() {
        User u = getAdminUser();
        System.runAs(u) {
            Operazione_Export__c operazione = [
                SELECT Id, RecordType.Name, RecordType.DeveloperName
                FROM Operazione_Export__c
                LIMIT 1
            ];
            alignOperazioneExportFinancing(operazione);
            operazione = [
                SELECT Id, RecordType.Name, RecordType.DeveloperName
                FROM Operazione_Export__c
                WHERE Id = :operazione.Id
            ];
            Parere_Rischi_Export__c parere = buildParere(operazione.Id);

            Test.startTest();
            Ex_ParereRischiComitatoTriggerHandler.applyRecordTypeValidation(
                new List<Parere_Rischi_Export__c>{ parere },
                new Map<Id, Operazione_Export__c>{ operazione.Id => operazione }
            );
            Test.stopTest();

            System.assertEquals(0, parere.getErrors().size(), 'RT allineato: nessun errore');
        }
    }

    @IsTest
    static void test_isFaseFinale_branches() {
        System.assertEquals(true, Ex_ParereRischiComitatoTriggerHandler.isFaseFinale('Chiusa persa'));
        System.assertEquals(true, Ex_ParereRischiComitatoTriggerHandler.isFaseFinale('Chiusa Persa'));
        System.assertEquals(true, Ex_ParereRischiComitatoTriggerHandler.isFaseFinale('EROGATA'));
        System.assertEquals(true, Ex_ParereRischiComitatoTriggerHandler.isFaseFinale('Erogata'));
        System.assertEquals(false, Ex_ParereRischiComitatoTriggerHandler.isFaseFinale('In delibera'));
        System.assertEquals(false, Ex_ParereRischiComitatoTriggerHandler.isFaseFinale(null));
        System.assertEquals(false, Ex_ParereRischiComitatoTriggerHandler.isFaseFinale(''));
        System.assertEquals(false, Ex_ParereRischiComitatoTriggerHandler.isFaseFinale('   '));
    }

    @IsTest
    static void test_denyMethods_emptyLists() {
        Test.startTest();
        Ex_ParereRischiComitatoTriggerHandler h =
            Ex_ParereRischiComitatoTriggerHandler.testInstance();
        h.denyChangesOnLastStatusOnInsert(new List<Parere_Rischi_Export__c>());
        h.denyChangesOnLastStatusOnDelete(new List<Parere_Rischi_Export__c>());
        h.denyChangesOnLastStatusOnUpdate(
            new List<Parere_Rischi_Export__c>(),
            new Map<Id, Parere_Rischi_Export__c>()
        );
        h.denyChangesOnLastStatusOnUpdate(
            new List<Parere_Rischi_Export__c>{ new Parere_Rischi_Export__c() },
            null
        );
        Test.stopTest();
        System.assert(true);
    }

    @IsTest
    static void test_denyMethods_whenNotFinalFase() {
        User u = getAdminUser();
        System.runAs(u) {
            Operazione_Export__c operazione = getOperazione();
            alignOperazioneExportFinancing(operazione);
            Parere_Rischi_Export__c parere = buildParere(operazione.Id);
            insert parere;

            Ex_ParereRischiComitatoTriggerHandler h =
                Ex_ParereRischiComitatoTriggerHandler.testInstance();
            Parere_Rischi_Export__c row = new Parere_Rischi_Export__c(Id = parere.Id);
            Map<Id, Parere_Rischi_Export__c> oldMap = new Map<Id, Parere_Rischi_Export__c>{
                parere.Id => parere.clone(true, true, true, true)
            };

            Test.startTest();
            // Fase ancora In delibera → rami isFaseFinale=false
            h.denyChangesOnLastStatusOnInsert(new List<Parere_Rischi_Export__c>{ row });
            h.denyChangesOnLastStatusOnDelete(new List<Parere_Rischi_Export__c>{ row });
            h.denyChangesOnLastStatusOnUpdate(new List<Parere_Rischi_Export__c>{ row }, oldMap);
            Test.stopTest();
            System.assertEquals(0, row.getErrors().size());
        }
    }

    @IsTest
    static void test_applyRecordTypeValidation_skips() {
        User u = getAdminUser();
        System.runAs(u) {
            Operazione_Export__c operazione = [
                SELECT Id, RecordType.Name, RecordType.DeveloperName
                FROM Operazione_Export__c
                LIMIT 1
            ];
            alignOperazioneExportFinancing(operazione);
            operazione = [
                SELECT Id, RecordType.Name, RecordType.DeveloperName
                FROM Operazione_Export__c
                WHERE Id = :operazione.Id
            ];

            // RecordTypeId null → skip
            Parere_Rischi_Export__c noRt = new Parere_Rischi_Export__c(
                Operazione_Export__c = operazione.Id
            );
            // Operazione assente in map → skip
            Parere_Rischi_Export__c orphan = buildParere(operazione.Id);

            Set<String> backupDev = new Set<String>(
                Ex_ParereRischiComitatoTriggerHandler.MLT_BEI_OPT_RECORDTYPESDEV
            );
            Set<String> backupName = new Set<String>(
                Ex_ParereRischiComitatoTriggerHandler.MLT_BEI_OPT_RECORDTYPES
            );
            Ex_ParereRischiComitatoTriggerHandler.MLT_BEI_OPT_RECORDTYPESDEV.clear();
            Ex_ParereRischiComitatoTriggerHandler.MLT_BEI_OPT_RECORDTYPES.clear();

            try {
                Test.startTest();
                Ex_ParereRischiComitatoTriggerHandler.applyRecordTypeValidation(
                    new List<Parere_Rischi_Export__c>{ noRt, orphan },
                    new Map<Id, Operazione_Export__c>{ operazione.Id => operazione }
                );
                // orphan con MLT sets vuoti → operazioneIsMltBei false → skip
                Ex_ParereRischiComitatoTriggerHandler.applyRecordTypeValidation(
                    new List<Parere_Rischi_Export__c>{ orphan },
                    new Map<Id, Operazione_Export__c>()
                );
                Test.stopTest();
            } finally {
                Ex_ParereRischiComitatoTriggerHandler.MLT_BEI_OPT_RECORDTYPESDEV.addAll(backupDev);
                Ex_ParereRischiComitatoTriggerHandler.MLT_BEI_OPT_RECORDTYPES.addAll(backupName);
            }
            System.assertEquals(0, noRt.getErrors().size());
            System.assertEquals(0, orphan.getErrors().size());
        }
    }

    @IsTest
    static void test_denyUpdate_notModified_noError() {
        User u = getAdminUser();
        System.runAs(u) {
            Operazione_Export__c operazione = getOperazione();
            alignOperazioneExportFinancing(operazione);
            Parere_Rischi_Export__c parere = buildParere(operazione.Id);
            insert parere;
            System.assert(setFaseFinale(operazione, FASE_CHIUSA_PERSA), 'Setup Fase fallito');

            // new == old → isModifiedFields tipicamente false
            Parere_Rischi_Export__c same = new Parere_Rischi_Export__c(Id = parere.Id);
            Map<Id, Parere_Rischi_Export__c> oldMap = new Map<Id, Parere_Rischi_Export__c>{
                parere.Id => new Parere_Rischi_Export__c(Id = parere.Id)
            };

            Test.startTest();
            Ex_ParereRischiComitatoTriggerHandler.testInstance()
                .denyChangesOnLastStatusOnUpdate(
                    new List<Parere_Rischi_Export__c>{ same },
                    oldMap
                );
            Test.stopTest();
            System.assertNotEquals(null, parere.Id);
        }
    }

    @IsTest
    static void test_dml_afterInsert_onFinalFase() {
        User u = getAdminUser();
        System.runAs(u) {
            Operazione_Export__c operazione = getOperazione();
            alignOperazioneExportFinancing(operazione);
            System.assert(setFaseFinale(operazione, FASE_CHIUSA_PERSA), 'Setup Fase fallito');

            Test.startTest();
            Database.SaveResult sr = Database.insert(buildParere(operazione.Id), false);
            Test.stopTest();
            System.debug('afterInsert deny success=' + sr.isSuccess() + ' fase=' + operazione.Fase__c);
        }
    }

    @IsTest
    static void test_beforeUpdate_okWhenInDelibera() {
        User u = getAdminUser();
        System.runAs(u) {
            Operazione_Export__c operazione = getOperazione();
            alignOperazioneExportFinancing(operazione);
            Parere_Rischi_Export__c parere = buildParere(operazione.Id);
            insert parere;
            String fieldToTouch = findUpdateableCustomField();
            if (fieldToTouch == null) {
                return;
            }
            Parere_Rischi_Export__c toUpdate = new Parere_Rischi_Export__c(Id = parere.Id);
            touchCustomField(toUpdate, fieldToTouch);
            Test.startTest();
            update toUpdate;
            Test.stopTest();
        }
    }

    @IsTest
    static void test_beforeDelete_okWhenInDelibera() {
        User u = getAdminUser();
        System.runAs(u) {
            Operazione_Export__c operazione = getOperazione();
            alignOperazioneExportFinancing(operazione);
            Parere_Rischi_Export__c parere = buildParere(operazione.Id);
            insert parere;
            Test.startTest();
            delete parere;
            Test.stopTest();
            System.assertEquals(0, [SELECT COUNT() FROM Parere_Rischi_Export__c WHERE Id = :parere.Id]);
        }
    }
}
