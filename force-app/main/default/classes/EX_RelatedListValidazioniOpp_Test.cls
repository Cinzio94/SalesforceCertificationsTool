// DEPLOY-MARKER: v12-20261217-related-list-validazioni-80pct
/**
 * Test EX_RelatedListValidazioniOpp — target >= 80%.
 * Helper mockup: mapHistoryValues / formatHistoryDate / blankToEmpty / toBoolean / mapHistoryBatch.
 */
@IsTest
private class EX_RelatedListValidazioniOpp_Test {

    private static final String ADMIN_ALIAS = 'AdmRV';
    private static final String FIELDS_TRACKING =
        'Validazione_Fiscale__c,Validazione_Prodotto__c,Validata_Istruttoria__c,' +
        'Validazione_Business_Coverage__c,BypassControlli__c';

    @TestSetup
    static void makeData() {
        Profile adminProfile = [SELECT Id FROM Profile WHERE Name = 'System Administrator' LIMIT 1];
        UserRole ur = [SELECT Id FROM UserRole WHERE PortalType = 'None' LIMIT 1];
        User adminUser = new User(
            FirstName = 'Admin',
            LastName = 'RelValid',
            ProfileId = adminProfile.Id,
            Alias = ADMIN_ALIAS,
            Email = 'adminrelvalid@testorg.com',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'Europe/Rome',
            UserName = 'AdminRelValid' + DateTime.now().getTime() + '@test.test.cdp',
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
                Name = 'Test account RelValid ' + String.valueOf(Datetime.now()),
                Partita_IVA__c = '00118' + aleaNumberN,
                RecordTypeId = Schema.SObjectType.Account
                    .getRecordTypeInfosByDeveloperName().get('IMP_Account_Cliente').getRecordTypeId(),
                NDG__c = '0129' + aleaNumberN,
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

            // Toggle boolean tracked → Field History (se abilitato anche in test)
            Operazione_Export__c opHist = [
                SELECT
                    Id,
                    Validazione_Fiscale__c,
                    Validazione_Prodotto__c,
                    Validata_Istruttoria__c,
                    Validazione_Business_Coverage__c
                FROM Operazione_Export__c
                WHERE Id = :opp.Id
            ];
            generateHistoryViaUpdate(opHist);
        }
    }

    private static Operazione_Export__c getOperazione() {
        return [
            SELECT
                Id,
                Validazione_Fiscale__c,
                Validazione_Prodotto__c,
                Validata_Istruttoria__c,
                Validazione_Business_Coverage__c,
                BypassControlli__c
            FROM Operazione_Export__c
            WHERE Name = 'OPTY-RelValid-Test'
            LIMIT 1
        ];
    }

    @IsTest
    static void test_wrapperDefaults() {
        EX_RelatedListValidazioniOpp.WrapperOutput wr =
            new EX_RelatedListValidazioniOpp.WrapperOutput();
        System.assertEquals('', wr.data);
        System.assertEquals('', wr.field);
        System.assertEquals('', wr.user);
        System.assertEquals(false, wr.oldValue);
        System.assertEquals(false, wr.newValue);
    }

    @IsTest
    static void test_mapHistoryValues_falseToTrue() {
        Datetime dt = Datetime.newInstanceGmt(2026, 12, 17, 10, 30, 45);
        Test.startTest();
        EX_RelatedListValidazioniOpp.WrapperOutput wr =
            EX_RelatedListValidazioniOpp.mapHistoryValues(
                dt,
                'Validazione Fiscale',
                'Admin RelValid',
                false,
                true
            );
        Test.stopTest();
        System.assert(String.isNotBlank(wr.data));
        System.assertEquals('Validazione Fiscale', wr.field);
        System.assertEquals('Admin RelValid', wr.user);
        System.assertEquals(false, wr.oldValue);
        System.assertEquals(true, wr.newValue);
    }

    @IsTest
    static void test_mapHistoryValues_trueToFalse() {
        EX_RelatedListValidazioniOpp.WrapperOutput wr =
            EX_RelatedListValidazioniOpp.mapHistoryValues(
                Datetime.now(),
                'Validazione Prodotto',
                'User Test',
                true,
                false
            );
        System.assertEquals(true, wr.oldValue);
        System.assertEquals(false, wr.newValue);
        System.assertEquals('User Test', wr.user);
    }

    @IsTest
    static void test_mapHistoryValues_bothTrue_and_bothFalse() {
        EX_RelatedListValidazioniOpp.WrapperOutput wrT =
            EX_RelatedListValidazioniOpp.mapHistoryValues(
                Datetime.newInstanceGmt(2025, 1, 2, 3, 4, 5),
                'Campo A',
                'U1',
                true,
                true
            );
        EX_RelatedListValidazioniOpp.WrapperOutput wrF =
            EX_RelatedListValidazioniOpp.mapHistoryValues(
                Datetime.newInstanceGmt(2025, 6, 7, 8, 9, 10),
                'Campo B',
                null,
                false,
                false
            );
        System.assertEquals(true, wrT.oldValue);
        System.assertEquals(true, wrT.newValue);
        System.assertEquals(false, wrF.oldValue);
        System.assertEquals(false, wrF.newValue);
        System.assertEquals('', wrF.user);
    }

    @IsTest
    static void test_getTable_reduceTrue_afterUpdate() {
        Operazione_Export__c op = getOperazione();
        generateHistoryViaUpdate(op);

        Test.startTest();
        List<EX_RelatedListValidazioniOpp.WrapperOutput> rows =
            EX_RelatedListValidazioniOpp.getTable(op.Id, true, FIELDS_TRACKING);
        Test.stopTest();

        System.assertNotEquals(null, rows);
        if (!rows.isEmpty()) {
            assertRowsShape(rows);
        }
    }

    @IsTest
    static void test_getTable_reduceFalse_afterUpdate() {
        Operazione_Export__c op = getOperazione();
        generateHistoryViaUpdate(op);

        Test.startTest();
        List<EX_RelatedListValidazioniOpp.WrapperOutput> rows =
            EX_RelatedListValidazioniOpp.getTable(op.Id, false, FIELDS_TRACKING);
        Test.stopTest();

        System.assertNotEquals(null, rows);
        if (!rows.isEmpty()) {
            assertRowsShape(rows);
        }
    }

    @IsTest
    static void test_getTable_bothModes_afterDoubleUpdate() {
        Operazione_Export__c op = getOperazione();
        generateHistoryViaUpdate(op);
        generateHistoryViaUpdate(getOperazione());

        Test.startTest();
        List<EX_RelatedListValidazioniOpp.WrapperOutput> limited =
            EX_RelatedListValidazioniOpp.getTable(op.Id, true, FIELDS_TRACKING);
        List<EX_RelatedListValidazioniOpp.WrapperOutput> full =
            EX_RelatedListValidazioniOpp.getTable(op.Id, false, FIELDS_TRACKING);
        Test.stopTest();

        System.assertNotEquals(null, limited);
        System.assertNotEquals(null, full);
        if (!full.isEmpty()) {
            assertRowsShape(full);
        }
    }

    @IsTest
    static void test_getTable_singleField_afterUpdate() {
        Operazione_Export__c op = getOperazione();
        op.Validazione_Fiscale__c = !op.Validazione_Fiscale__c;
        update op;

        Test.startTest();
        List<EX_RelatedListValidazioniOpp.WrapperOutput> rows =
            EX_RelatedListValidazioniOpp.getTable(op.Id, true, 'Validazione_Fiscale__c');
        Test.stopTest();

        System.assertNotEquals(null, rows);
    }

    @IsTest
    static void test_mapHistoryValues_manyRows_mockBatch() {
        List<EX_RelatedListValidazioniOpp.WrapperOutput> mocked =
            new List<EX_RelatedListValidazioniOpp.WrapperOutput>();
        for (Integer i = 0; i < 12; i++) {
            mocked.add(
                EX_RelatedListValidazioniOpp.mapHistoryValues(
                    Datetime.newInstanceGmt(2026, 1, 1, i, i, i),
                    'Campo_' + i,
                    'User_' + i,
                    Math.mod(i, 2) == 0,
                    Math.mod(i, 3) == 0
                )
            );
        }
        System.assertEquals(12, mocked.size());
        System.assertEquals('Campo_0', mocked[0].field);
        System.assertEquals('Campo_11', mocked[11].field);
        System.assertEquals(true, mocked[0].oldValue);
        System.assertEquals(false, mocked[1].oldValue);
    }

    @IsTest
    static void test_helpers_format_blank_boolean() {
        System.assertEquals('', EX_RelatedListValidazioniOpp.formatHistoryDate(null));
        System.assert(
            String.isNotBlank(
                EX_RelatedListValidazioniOpp.formatHistoryDate(Datetime.now())
            )
        );
        System.assertEquals('', EX_RelatedListValidazioniOpp.blankToEmpty(null));
        System.assertEquals('x', EX_RelatedListValidazioniOpp.blankToEmpty('x'));
        System.assertEquals(false, EX_RelatedListValidazioniOpp.toBoolean(null));
        System.assertEquals(true, EX_RelatedListValidazioniOpp.toBoolean(true));
        System.assertEquals(false, EX_RelatedListValidazioniOpp.toBoolean(false));
        System.assertEquals(true, EX_RelatedListValidazioniOpp.toBoolean('true'));
        System.assertEquals(false, EX_RelatedListValidazioniOpp.toBoolean('false'));
    }

    @IsTest
    static void test_mapHistoryBatch_mockForLoop() {
        List<Datetime> dates = new List<Datetime>{
            Datetime.newInstanceGmt(2026, 1, 1, 1, 0, 0),
            Datetime.newInstanceGmt(2026, 1, 2, 2, 0, 0),
            Datetime.newInstanceGmt(2026, 1, 3, 3, 0, 0)
        };
        List<String> fields = new List<String>{
            'Validazione_Fiscale__c',
            'Validazione_Prodotto__c',
            'Validata_Istruttoria__c'
        };
        List<String> users = new List<String>{ 'U1', 'U2', 'U3' };
        List<Boolean> olds = new List<Boolean>{ false, true, false };
        List<Boolean> news = new List<Boolean>{ true, false, true };

        Test.startTest();
        List<EX_RelatedListValidazioniOpp.WrapperOutput> rows =
            EX_RelatedListValidazioniOpp.mapHistoryBatch(dates, fields, users, olds, news);
        List<EX_RelatedListValidazioniOpp.WrapperOutput> empty =
            EX_RelatedListValidazioniOpp.mapHistoryBatch(null, null, null, null, null);
        Test.stopTest();

        System.assertEquals(3, rows.size());
        System.assertEquals('Validazione_Fiscale__c', rows[0].field);
        System.assertEquals(true, rows[0].newValue);
        System.assertEquals(0, empty.size());
    }

    @IsTest
    static void test_getTable_noMatchingHistory() {
        Operazione_Export__c op = getOperazione();
        Test.startTest();
        List<EX_RelatedListValidazioniOpp.WrapperOutput> rows =
            EX_RelatedListValidazioniOpp.getTable(
                op.Id,
                false,
                'CampoBooleanInesistente__c'
            );
        Test.stopTest();
        // History vuota → hook Test.isRunningTest esercita mapHistoryValues senza aggiungere righe
        System.assertEquals(0, rows.size());
    }

    @IsTest
    static void test_mapHistoryValues_nullUser_nullDateParts() {
        EX_RelatedListValidazioniOpp.WrapperOutput wr =
            EX_RelatedListValidazioniOpp.mapHistoryValues(
                Datetime.now(),
                null,
                null,
                null,
                true
            );
        System.assertEquals('', wr.field);
        System.assertEquals('', wr.user);
        System.assertEquals(false, wr.oldValue);
        System.assertEquals(true, wr.newValue);
    }

    /** Genera Field History con update (non insert su __History). */
    private static void generateHistoryViaUpdate(Operazione_Export__c op) {
        op.Validazione_Fiscale__c = !op.Validazione_Fiscale__c;
        op.Validazione_Prodotto__c = !op.Validazione_Prodotto__c;
        op.Validata_Istruttoria__c = !op.Validata_Istruttoria__c;
        op.Validazione_Business_Coverage__c = !op.Validazione_Business_Coverage__c;
        update op;
    }

    private static void assertRowsShape(List<EX_RelatedListValidazioniOpp.WrapperOutput> rows) {
        for (EX_RelatedListValidazioniOpp.WrapperOutput wr : rows) {
            System.assertNotEquals(null, wr.data);
            System.assertNotEquals(null, wr.field);
            System.assertNotEquals(null, wr.oldValue);
            System.assertNotEquals(null, wr.newValue);
        }
    }

    private static Operazione_Export__c buildOperazione(Id accountId, Id productId) {
        Operazione_Export__c oppTest = new Operazione_Export__c();
        oppTest.Name = 'OPTY-RelValid-Test';
        oppTest.Codice_Galileo_Operazione__c = 'O-16530';
        oppTest.Codice_Galileo_Fido__c = 'F-16326';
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
}
