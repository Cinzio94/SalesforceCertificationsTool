/**
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 * Class Name      : EX_CdpGestioneFicheTriggerHandler_Test
 * Author          : Cursor Agent
 * Created Date    : Dec 16, 2026
 * Description     : Test class for EX_CdpGestioneFicheTriggerHandler.
 *                   Setup allineato a EXP_SetVariazioneGalileoTest.
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 */
@IsTest
private class EX_CdpGestioneFicheTriggerHandler_Test {

    private static final String TIPOLOGIA_DEFINITIVA = 'Definitiva';
    private static final String TIPOLOGIA_PRELIMINARE = 'Preliminare';
    private static final String FASE_EROGATA = 'Erogata';
    private static final String FASE_CHIUSA_PERSA = 'Chiusa Persa';
    private static final String ADMIN_ALIAS = 'AdminT';

    @TestSetup
    static void makeData() {
        Profile adminProfile = [SELECT Id FROM Profile WHERE Name = 'System Administrator' LIMIT 1];
        UserRole ur = [
            SELECT Id, DeveloperName, Name, PortalType
            FROM UserRole
            WHERE PortalType = 'None'
            LIMIT 1
        ];
        User adminUser = new User(
            FirstName = 'Admin',
            LastName = 'Test',
            ProfileId = adminProfile.Id,
            Alias = ADMIN_ALIAS,
            Email = 'admintest@testorg.com',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'Europe/Rome',
            UserName = 'AdminTest' + DateTime.now().getTime() + '@test.test.cdp',
            UserRoleId = ur.Id
        );
        insert adminUser;

        PermissionSet ps = [SELECT Id FROM PermissionSet WHERE Name = 'ExportFinancing' LIMIT 1];
        insert new PermissionSetAssignment(
            PermissionSetId = ps.Id,
            AssigneeId = adminUser.Id
        );

        System.runAs(adminUser) {
            Integer stringLength = 6;
            Double minVal = Math.pow(10, stringLength - 1);
            Double maxVal = Math.pow(10, stringLength) - 1;
            String aleaNumberN = String.valueOf(Math.round(Math.random() * (maxVal - minVal) + minVal));

            Product2 p = new Product2(
                IsActive = true,
                Name = 'Ordinario',
                ProductCode = 'MLT - ORD'
            );
            insert p;

            Dominio_Comuni_GAL__c dominioComune = new Dominio_Comuni_GAL__c(
                Comune__c = 'MILANO',
                Cod_Comune__c = '02317',
                Provincia__c = 'MILANO',
                Cod_Provincia__c = 'MI',
                Paese__c = 'ITALIA',
                Cod_Paese__c = 'IT'
            );
            insert dominioComune;

            Id rtTof = Schema.SObjectType.Mapping_Domini_Galileo__c
                .getRecordTypeInfosByDeveloperName().get('TOF').getRecordTypeId();
            insert new Mapping_Domini_Galileo__c(
                Descrizione_breve__c = 'Altre Opere Idriche, Marittime e Fognarie',
                Descrizione_estesa__c = 'Altre Opere Idriche, Marittime e Fognarie',
                Codice_metamodello__c = 'TOF@1.1.6',
                RecordTypeId = rtTof
            );

            Id rtNorma = Schema.SObjectType.Mapping_Domini_Galileo__c
                .getRecordTypeInfosByDeveloperName().get('NORMA').getRecordTypeId();
            insert new Mapping_Domini_Galileo__c(
                Descrizione_breve__c = 'Art. 3, comma 1, lettera A2.iii',
                Descrizione_estesa__c = 'test norma',
                Codice_metamodello__c = 'NORMA@1.0.4',
                RecordTypeId = rtNorma
            );

            Id rtAmbito = Schema.SObjectType.Mapping_Domini_Galileo__c
                .getRecordTypeInfosByDeveloperName().get('AMBITO').getRecordTypeId();
            insert new Mapping_Domini_Galileo__c(
                Descrizione_breve__c = 'Operazione di interesse pubblico',
                Descrizione_estesa__c = 'Codice CDP: 1',
                Codice_metamodello__c = 'OPERAZIONI_DI_INTERESSE_PUBBLICO',
                RecordTypeId = rtAmbito
            );

            Id rtBu = Schema.SObjectType.Mapping_Domini_Galileo__c
                .getRecordTypeInfosByDeveloperName().get('BU').getRecordTypeId();
            insert new Mapping_Domini_Galileo__c(
                Descrizione_breve__c = 'Imprese e Istituzioni Finanziarie',
                Descrizione_estesa__c = null,
                Codice_metamodello__c = 'IIF',
                RecordTypeId = rtBu
            );

            Id rtAccount = Schema.SObjectType.Account
                .getRecordTypeInfosByDeveloperName().get('IMP_Account_Cliente').getRecordTypeId();
            Account a = new Account(
                Name = 'Test account ' + String.valueOf(Datetime.now()),
                Partita_IVA__c = '00112' + aleaNumberN,
                RecordTypeId = rtAccount,
                NDG__c = '0123' + aleaNumberN,
                Sede_Legale__c = 'MILANO',
                Legal_residence_district__c = 'MI',
                Sede_Territoriale__c = 'Milano',
                Legal_residence_municipality__c = 'MI'
            );
            insert a;

            Operazione_Export__c oppTest = buildOperazione(a.Id, p.Id);
            insert oppTest;

            Id rtGruppoBanche = Schema.SObjectType.Pool_Export__c
                .getRecordTypeInfosByDeveloperName().get('Gruppo_Banche').getRecordTypeId();
            Pool_Export__c poolCollaboration = new Pool_Export__c(
                Account__c = a.Id,
                percent__c = 25,
                Ruolo_partecipante__c = 'capofila',
                Quota_di_partecipaz_partecipante_Div__c = 3000000,
                Quota_di_partecipazione_partecipante__c = 3000000,
                Operazione__c = oppTest.Id,
                Pool_definitivo__c = 'No',
                RecordTypeId = rtGruppoBanche
            );
            insert poolCollaboration;

            Linea_Export__c linea = buildLinea(oppTest, poolCollaboration.Id);
            insert linea;

            Tranche_Export__c tranche = [
                SELECT Id, Linea__c
                FROM Tranche_Export__c
                WHERE Linea__c = :linea.Id
                LIMIT 1
            ];
            updateTrancheDefaults(tranche, oppTest.Account__c, poolCollaboration.Id);
            update tranche;

            Scheda_Istruttoria_Export__c schedaIstruttoria = [
                SELECT Id
                FROM Scheda_Istruttoria_Export__c
                WHERE Operazione__c = :oppTest.Id
                LIMIT 1
            ];
            schedaIstruttoria.Rilevanza_fini_Market_Abuse_Regulation__c = 'Operazione non soggetta a MAR';
            schedaIstruttoria.Paese_primario_dell_intervento__c = 'ITALIA';
            update schedaIstruttoria;
        }
    }

    private static Operazione_Export__c buildOperazione(Id accountId, Id productId) {
        Operazione_Export__c oppTest = new Operazione_Export__c();
        oppTest.Name = 'OPTY-GestioneFiche-Test';
        oppTest.Codice_Galileo_Operazione__c = 'O-16524';
        oppTest.Codice_Galileo_Fido__c = 'F-16320';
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

    private static Linea_Export__c buildLinea(Operazione_Export__c oppTest, Id poolId) {
        Linea_Export__c linea2 = new Linea_Export__c();
        linea2.Operazione__c = oppTest.Id;
        linea2.Fondi_Terzi__c = 'Si';
        linea2.Numero_di_tranche__c = 1;
        linea2.Importo_totale_finanziamento__c = 11500000;
        linea2.Ammontare__c = 11500000;
        linea2.Tipologia_tasso__c = 'FISSO';
        linea2.Parametro__c = 'IRS01Y';
        linea2.Destinazione_Economica_Investimento__c = '0020';
        linea2.Durata_finanziamento_mesi__c = '222';
        linea2.Pre_ammortamento__c = '48';
        linea2.Tipo_Ammortamento__c = 'Rata costante';
        linea2.Forma_tecnica__c = 'Garanzie Finanziaria';
        linea2.Percentuale_copertura_CDP_sottostante__c = 115;
        linea2.Percentuale_prima_perdita__c = 100;
        linea2.IRS__c = '2';
        linea2.Valuta__c = 'EUR';
        linea2.Data_di_Delibera__c = Date.today();
        linea2.Importo_deliberato__c = 11500000;
        linea2.Data_Stipula__c = Date.today();
        linea2.Periodicit__c = 'SEMESTRALE';
        linea2.Stato__c = 'In Delibera';
        linea2.Esito_Test_SPPI__c = 'Superato';
        linea2.Numero_reale_tranche__c = 1;
        linea2.Nome_Linea__c = 'Linea Gestione Fiche Test';
        linea2.Flag_legge_del_contratto_italiana__c = true;
        linea2.Durata_sottostante__c = 222;
        linea2.Importo_massimo_garantito__c = 11500000;
        linea2.Tipologia_Tasso_Pam__c = 'FISSO';
        linea2.Parametro_Pam__c = 'IRS01Y';
        linea2.Periodicit_Pam__c = 'SEMESTRALE';
        linea2.Tipologia_sottostante__c = 'FINANZIAMENTO';
        linea2.Beneficiario_Garanzia_Sottostante__c = oppTest.Account__c;
        linea2.Data_fine_periodo_utilizzo__c = Date.today();
        linea2.Bypass_Xcento__c = true;
        linea2.Tipologia_oggetto_del_finanziamento__c = 'Altre Opere Idriche, Marittime e Fognarie';
        linea2.Stato_XCento__c = 'Nessuna verifica';
        linea2.Periodicit_Interessi__c = 'SEMESTRALE';
        linea2.Percentuale_capitalizzazione_interessi__c = 0;
        linea2.Pool__c = true;
        linea2.Gruppo_Banche__c = poolId;
        linea2.Raroc_tabella_di_riferimento__c = '5%';
        linea2.Tasso_di_Interesse_Eco__c = 2;
        linea2.TIT_Scheda__c = 2;
        linea2.Debitore_SPV__c = oppTest.Account__c;
        linea2.Esportatore_italiano_1__c = oppTest.Account__c;
        linea2.Importo_deliberato_Div__c = 500000;
        linea2.Importo_deliberato__c = 500000;
        linea2.Importo_stipulato_Div__c = 500000;
        return linea2;
    }

    private static void updateTrancheDefaults(Tranche_Export__c tranche, Id accountId, Id poolId) {
        tranche.Valuta__c = 'EUR';
        tranche.Importo_totale_finanziamento__c = 11500000;
        tranche.Ammontare__c = 11500000;
        tranche.Tipologia_tasso__c = 'FISSO';
        tranche.Pre_ammortamento__c = '48';
        tranche.Forma_tecnica__c = 'Garanzie Finanziaria';
        tranche.Percentuale_copertura_CDP_sottostante__c = 115;
        tranche.Percentuale_prima_perdita__c = 100;
        tranche.IRS__c = '2';
        tranche.Data_di_Delibera__c = Date.today();
        tranche.Importo_deliberato__c = 11500000;
        tranche.Importo_stipulato__c = 11500000;
        tranche.Periodicit__c = 'SEMESTRALE';
        tranche.Esito_Test_SPPI__c = 'Superato';
        tranche.Flag_legge_del_contratto_italiana__c = true;
        tranche.Durata_sottostante__c = 222;
        tranche.Importo_massimo_garantito__c = 11500000;
        tranche.Tipologia_Tasso_Pam__c = 'FISSO';
        tranche.Parametro_Pam__c = 'IRS01Y';
        tranche.Periodicit_Pam__c = 'SEMESTRALE';
        tranche.Tipologia_sottostante__c = 'FINANZIAMENTO';
        tranche.Tipologia_oggetto_del_finanziamento__c = 'Altre Opere Idriche, Marittime e Fognarie';
        tranche.Beneficiario_Garanzia_Sottostante__c = accountId;
        tranche.Raroc_tabella_di_riferimento__c = '5%';
        tranche.Tasso_di_Interesse_Eco__c = 2;
        tranche.TIT_Scheda__c = 2;
        tranche.Pool__c = true;
        tranche.Importo_stipulato_Div__c = 500000;
        tranche.Importo_stipulato__c = 500000;
        tranche.Gruppo_Banche__c = poolId;
    }

    private static User getAdminUser() {
        return [SELECT Id FROM User WHERE Alias = :ADMIN_ALIAS LIMIT 1];
    }

    private static Operazione_Export__c getOperazione() {
        return [
            SELECT Id, Account__c, Fase__c, BypassControlli__c, Numero_Fiche__c, Operazioneconfichedefinitiva__c
            FROM Operazione_Export__c
            LIMIT 1
        ];
    }

    private static Linea_Export__c getLinea() {
        return [SELECT Id, Operazione__c FROM Linea_Export__c LIMIT 1];
    }

    private static Tranche_Export__c getTranche() {
        return [SELECT Id, Linea__c FROM Tranche_Export__c LIMIT 1];
    }

    private static Scheda_Istruttoria_Export__c getScheda() {
        return [SELECT Id, Operazione__c FROM Scheda_Istruttoria_Export__c LIMIT 1];
    }

    private static Pool_Export__c getPool() {
        return [SELECT Id FROM Pool_Export__c LIMIT 1];
    }

    private static Gestione_Fiche_Export__c buildFiche(
        Id operazioneId,
        Id lineaId,
        Id trancheId,
        String tipologia
    ) {
        return new Gestione_Fiche_Export__c(
            Operazione__c = operazioneId,
            Linea__c = lineaId,
            Tranche__c = trancheId,
            Tipologia_fiches__c = tipologia,
            Componente_funding__c = 5,
            RAROC__c = 7,
            Raroc_minimo_corrispondente__c = 2,
            Rating__c = '2',
            Recovery_Rate__c = 2,
            Spread_su_Euribor_Mid_Swap_ab__c = 1.50,
            Perdita_Attesa__c = 5,
            Validit__c = Date.today().addDays(20),
            Parametro_di_riferimento__c = 'Euribor 6M',
            IRS__c = '1.10',
            Allineamento_prevalenti_condiz_Mercato__c = 'Allineato',
            Mid_swap__c = 2.20,
            RAROC_con_rimborso_anticipato__c = 3.00,
            RAROC_senza_rimborso_anticipato__c = 2.50,
            Tipologia_di_Operazione__c = 'Term Loan',
            Durata_complessiva_anni__c = 5,
            Note__c = 'Nota test finance'
        );
    }

    private static Group getOrCreateFinanceGroup() {
        List<Group> existing = [
            SELECT Id, DeveloperName
            FROM Group
            WHERE DeveloperName = 'Finance' AND Type = 'Regular'
            LIMIT 1
        ];
        if (!existing.isEmpty()) {
            return existing[0];
        }
        Group financeGroup = new Group(
            Name = 'Finance',
            DeveloperName = 'Finance',
            Type = 'Regular'
        );
        insert financeGroup;
        return financeGroup;
    }

    private static void ensureUserInFinanceGroup(Id userId) {
        Group financeGroup = getOrCreateFinanceGroup();
        List<GroupMember> members = [
            SELECT Id
            FROM GroupMember
            WHERE GroupId = :financeGroup.Id AND UserOrGroupId = :userId
            LIMIT 1
        ];
        if (members.isEmpty()) {
            insert new GroupMember(GroupId = financeGroup.Id, UserOrGroupId = userId);
        }
    }

    private static void removeUserFromFinanceGroup(Id userId) {
        Group financeGroup = getOrCreateFinanceGroup();
        List<GroupMember> members = [
            SELECT Id
            FROM GroupMember
            WHERE GroupId = :financeGroup.Id AND UserOrGroupId = :userId
        ];
        if (!members.isEmpty()) {
            delete members;
        }
    }

    private static Tranche_Export__c createSecondTranche(Linea_Export__c linea, Id accountId, Id poolId) {
        Tranche_Export__c tranche2 = new Tranche_Export__c(Linea__c = linea.Id);
        updateTrancheDefaults(tranche2, accountId, poolId);
        insert tranche2;
        return tranche2;
    }

    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
    // Static map
    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――

    @IsTest
    static void test_optFicheRecordTypesMap_populated() {
        System.assertEquals('BEI', EX_CdpGestioneFicheTriggerHandler.OPT_FICHE_RECORDTYPESDEV.get('BEI'));
        System.assertEquals(
            'MLT_Ordinario',
            EX_CdpGestioneFicheTriggerHandler.OPT_FICHE_RECORDTYPESDEV.get('MLT_Ordinario_Domestico')
        );
        System.assertEquals(6, EX_CdpGestioneFicheTriggerHandler.OPT_FICHE_RECORDTYPESDEV.size());
    }

    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
    // onAfterInsert
    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――

    @IsTest
    static void test_afterInsert_preliminare_updatesNumeroFicheAndScheda() {
        User u = getAdminUser();
        System.runAs(u) {
            Operazione_Export__c operazione = getOperazione();
            Linea_Export__c linea = getLinea();
            Tranche_Export__c tranche = getTranche();
            Scheda_Istruttoria_Export__c scheda = getScheda();

            Gestione_Fiche_Export__c fiche = buildFiche(
                operazione.Id,
                linea.Id,
                tranche.Id,
                TIPOLOGIA_PRELIMINARE
            );

            Test.startTest();
            insert fiche;
            Test.stopTest();

            Operazione_Export__c operazioneAfter = [
                SELECT Id, Numero_Fiche__c, Operazioneconfichedefinitiva__c
                FROM Operazione_Export__c
                WHERE Id = :operazione.Id
            ];
            System.assertEquals(1, operazioneAfter.Numero_Fiche__c, 'Numero_Fiche aggiornato dopo insert');
            System.assertEquals(false, operazioneAfter.Operazioneconfichedefinitiva__c);

            Gestione_Fiche_Export__c ficheAfter = [
                SELECT Id, Scheda_Istruttoria__c
                FROM Gestione_Fiche_Export__c
                WHERE Id = :fiche.Id
            ];
            System.assertEquals(scheda.Id, ficheAfter.Scheda_Istruttoria__c);
        }
    }

    @IsTest
    static void test_afterInsert_definitiva_setsOperazioneFlag() {
        User u = getAdminUser();
        System.runAs(u) {
            Operazione_Export__c operazione = getOperazione();
            Linea_Export__c linea = getLinea();
            Tranche_Export__c tranche = getTranche();

            Gestione_Fiche_Export__c fiche = buildFiche(
                operazione.Id,
                linea.Id,
                tranche.Id,
                TIPOLOGIA_DEFINITIVA
            );

            Test.startTest();
            insert fiche;
            Test.stopTest();

            Operazione_Export__c operazioneAfter = [
                SELECT Id, Numero_Fiche__c, Operazioneconfichedefinitiva__c
                FROM Operazione_Export__c
                WHERE Id = :operazione.Id
            ];
            System.assertEquals(1, operazioneAfter.Numero_Fiche__c);
            System.assertEquals(true, operazioneAfter.Operazioneconfichedefinitiva__c);
        }
    }

    @IsTest
    static void test_afterInsert_denyWhenOperazioneErogata() {
        User u = getAdminUser();
        System.runAs(u) {
            Operazione_Export__c operazione = getOperazione();
            operazione.Fase__c = FASE_EROGATA;
            operazione.BypassControlli__c = false;
            update operazione;

            Linea_Export__c linea = getLinea();
            Tranche_Export__c tranche = getTranche();
            Gestione_Fiche_Export__c fiche = buildFiche(
                operazione.Id,
                linea.Id,
                tranche.Id,
                TIPOLOGIA_PRELIMINARE
            );

            Test.startTest();
            try {
                insert fiche;
                System.assert(false, 'Insert deve fallire con operazione Erogata');
            } catch (DmlException e) {
                System.assert(
                    e.getMessage().contains('Non è possibile creare una fiche nello stato attuale'),
                    e.getMessage()
                );
            }
            Test.stopTest();
        }
    }

    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
    // onAfterUpdate — ribaltamento Linea (1 tranche)
    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――

    @IsTest
    static void test_afterUpdate_toDefinitiva_ribaltamentoSuLinea() {
        User u = getAdminUser();
        System.runAs(u) {
            Operazione_Export__c operazione = getOperazione();
            Linea_Export__c linea = getLinea();
            Tranche_Export__c tranche = getTranche();

            Gestione_Fiche_Export__c fiche = buildFiche(
                operazione.Id,
                linea.Id,
                tranche.Id,
                TIPOLOGIA_PRELIMINARE
            );
            insert fiche;

            fiche.Tipologia_fiches__c = TIPOLOGIA_DEFINITIVA;
            fiche.Parametro_di_riferimento__c = 'Euribor 3M';
            fiche.IRS__c = '1.75';
            fiche.Mid_swap__c = 2.80;
            fiche.Spread_su_Euribor_Mid_Swap_ab__c = 1.25;
            fiche.RAROC_con_rimborso_anticipato__c = 4.00;
            fiche.RAROC_senza_rimborso_anticipato__c = 3.50;
            fiche.Tipologia_di_Operazione__c = 'Term Loan A';
            fiche.Durata_complessiva_anni__c = 7;
            fiche.Note__c = 'Ribaltamento linea';

            Test.startTest();
            update fiche;
            Test.stopTest();

            Linea_Export__c lineaAfter = [
                SELECT Id,
                       Parametro_di_riferimento__c,
                       IRS__c,
                       Mid_swap__c,
                       Rem_ne_proposta_all_in_Term_Loan_A__c,
                       RAROC_con_rimborso_anticipato__c,
                       RAROC_senza_rimborso_anticipato__c,
                       Tipologia_Prodotti__c,
                       Maturity_Term_Loan_A__c,
                       Note_Finance__c
                FROM Linea_Export__c
                WHERE Id = :linea.Id
            ];

            System.assertEquals('Euribor 3M', lineaAfter.Parametro_di_riferimento__c);
            System.assertEquals('1.75', lineaAfter.IRS__c);
            System.assertEquals(2.80, lineaAfter.Mid_swap__c);
            System.assertEquals('1.25', lineaAfter.Rem_ne_proposta_all_in_Term_Loan_A__c);
            System.assertEquals(4.00, lineaAfter.RAROC_con_rimborso_anticipato__c);
            System.assertEquals(3.50, lineaAfter.RAROC_senza_rimborso_anticipato__c);
            System.assertEquals('Term Loan A', lineaAfter.Tipologia_Prodotti__c);
            System.assertEquals(7, lineaAfter.Maturity_Term_Loan_A__c);
            System.assertEquals('Ribaltamento linea', lineaAfter.Note_Finance__c);

            Operazione_Export__c operazioneAfter = [
                SELECT Operazioneconfichedefinitiva__c, Numero_Fiche__c
                FROM Operazione_Export__c
                WHERE Id = :operazione.Id
            ];
            System.assertEquals(true, operazioneAfter.Operazioneconfichedefinitiva__c);
        }
    }

    @IsTest
    static void test_afterUpdate_toDefinitiva_spreadNull_impostaRemunerazioneNull() {
        User u = getAdminUser();
        System.runAs(u) {
            Operazione_Export__c operazione = getOperazione();
            Linea_Export__c linea = getLinea();
            Tranche_Export__c tranche = getTranche();

            Gestione_Fiche_Export__c fiche = buildFiche(
                operazione.Id,
                linea.Id,
                tranche.Id,
                TIPOLOGIA_PRELIMINARE
            );
            insert fiche;

            fiche.Tipologia_fiches__c = TIPOLOGIA_DEFINITIVA;
            fiche.Spread_su_Euribor_Mid_Swap_ab__c = null;

            Test.startTest();
            update fiche;
            Test.stopTest();

            Linea_Export__c lineaAfter = [
                SELECT Rem_ne_proposta_all_in_Term_Loan_A__c
                FROM Linea_Export__c
                WHERE Id = :linea.Id
            ];
            System.assertEquals(null, lineaAfter.Rem_ne_proposta_all_in_Term_Loan_A__c);
        }
    }

    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
    // onAfterUpdate — ribaltamento Tranche (>1 tranche)
    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――

    @IsTest
    static void test_afterUpdate_toDefinitiva_ribaltamentoSuTranche() {
        User u = getAdminUser();
        System.runAs(u) {
            Operazione_Export__c operazione = getOperazione();
            Linea_Export__c linea = getLinea();
            Tranche_Export__c tranche1 = getTranche();
            Pool_Export__c pool = getPool();
            createSecondTranche(linea, operazione.Account__c, pool.Id);

            Gestione_Fiche_Export__c fiche = buildFiche(
                operazione.Id,
                linea.Id,
                tranche1.Id,
                TIPOLOGIA_PRELIMINARE
            );
            insert fiche;

            fiche.Tipologia_fiches__c = TIPOLOGIA_DEFINITIVA;
            fiche.Parametro_di_riferimento__c = 'SOFR';
            fiche.IRS__c = '0.90';
            fiche.Mid_swap__c = 1.10;
            fiche.Spread_su_Euribor_Mid_Swap_ab__c = 0.75;
            fiche.RAROC_con_rimborso_anticipato__c = 2.00;
            fiche.RAROC_senza_rimborso_anticipato__c = 1.80;
            fiche.Tipologia_di_Operazione__c = 'Revolving';
            fiche.Durata_complessiva_anni__c = 3;
            fiche.Note__c = 'Ribaltamento tranche';
            fiche.Tranche__c = tranche1.Id;

            Test.startTest();
            update fiche;
            Test.stopTest();

            Tranche_Export__c trancheAfter = [
                SELECT Id,
                       Parametro_di_riferimento__c,
                       IRS__c,
                       Mid_swap__c,
                       Rem_ne_proposta_all_in_Term_Loan_A__c,
                       RAROC_con_rimborso_anticipato__c,
                       RAROC_senza_rimborso_anticipato__c,
                       Tipologia_Prodotti__c,
                       Maturity_Term_Loan_A__c,
                       Note_Finance__c
                FROM Tranche_Export__c
                WHERE Id = :tranche1.Id
            ];

            System.assertEquals('SOFR', trancheAfter.Parametro_di_riferimento__c);
            System.assertEquals('0.90', trancheAfter.IRS__c);
            System.assertEquals(1.10, trancheAfter.Mid_swap__c);
            System.assertEquals('0.75', trancheAfter.Rem_ne_proposta_all_in_Term_Loan_A__c);
            System.assertEquals(2.00, trancheAfter.RAROC_con_rimborso_anticipato__c);
            System.assertEquals(1.80, trancheAfter.RAROC_senza_rimborso_anticipato__c);
            System.assertEquals('Revolving', trancheAfter.Tipologia_Prodotti__c);
            System.assertEquals(3, trancheAfter.Maturity_Term_Loan_A__c);
            System.assertEquals('Ribaltamento tranche', trancheAfter.Note_Finance__c);
        }
    }

    @IsTest
    static void test_afterUpdate_toDefinitiva_trancheSpreadNull() {
        User u = getAdminUser();
        System.runAs(u) {
            Operazione_Export__c operazione = getOperazione();
            Linea_Export__c linea = getLinea();
            Tranche_Export__c tranche1 = getTranche();
            Pool_Export__c pool = getPool();
            createSecondTranche(linea, operazione.Account__c, pool.Id);

            Gestione_Fiche_Export__c fiche = buildFiche(
                operazione.Id,
                linea.Id,
                tranche1.Id,
                TIPOLOGIA_PRELIMINARE
            );
            insert fiche;

            fiche.Tipologia_fiches__c = TIPOLOGIA_DEFINITIVA;
            fiche.Spread_su_Euribor_Mid_Swap_ab__c = null;
            fiche.Tranche__c = tranche1.Id;

            Test.startTest();
            update fiche;
            Test.stopTest();

            Tranche_Export__c trancheAfter = [
                SELECT Rem_ne_proposta_all_in_Term_Loan_A__c
                FROM Tranche_Export__c
                WHERE Id = :tranche1.Id
            ];
            System.assertEquals(null, trancheAfter.Rem_ne_proposta_all_in_Term_Loan_A__c);
        }
    }

    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
    // onBeforeUpdate — denyChangesOnLastStatusOnUpdate
    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――

    @IsTest
    static void test_beforeUpdate_denyWhenOperazioneErogata() {
        User u = getAdminUser();
        System.runAs(u) {
            Operazione_Export__c operazione = getOperazione();
            Linea_Export__c linea = getLinea();
            Tranche_Export__c tranche = getTranche();

            Gestione_Fiche_Export__c fiche = buildFiche(
                operazione.Id,
                linea.Id,
                tranche.Id,
                TIPOLOGIA_PRELIMINARE
            );
            insert fiche;

            operazione.Fase__c = FASE_EROGATA;
            operazione.BypassControlli__c = false;
            update operazione;

            fiche.Note__c = 'Modifica non consentita';

            Test.startTest();
            try {
                update fiche;
                System.assert(false, 'Update deve fallire con operazione Erogata');
            } catch (DmlException e) {
                System.assert(
                    e.getMessage().contains('Non è possibile modificare la fiche nello stato attuale'),
                    e.getMessage()
                );
            }
            Test.stopTest();
        }
    }

    @IsTest
    static void test_beforeUpdate_allowWhenBypassControlli() {
        User u = getAdminUser();
        System.runAs(u) {
            Operazione_Export__c operazione = getOperazione();
            Linea_Export__c linea = getLinea();
            Tranche_Export__c tranche = getTranche();

            Gestione_Fiche_Export__c fiche = buildFiche(
                operazione.Id,
                linea.Id,
                tranche.Id,
                TIPOLOGIA_PRELIMINARE
            );
            insert fiche;

            operazione.Fase__c = FASE_CHIUSA_PERSA;
            operazione.BypassControlli__c = true;
            update operazione;

            fiche.Note__c = 'Modifica consentita con bypass';

            Test.startTest();
            update fiche;
            Test.stopTest();

            Gestione_Fiche_Export__c ficheAfter = [
                SELECT Note__c FROM Gestione_Fiche_Export__c WHERE Id = :fiche.Id
            ];
            System.assertEquals('Modifica consentita con bypass', ficheAfter.Note__c);
        }
    }

    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
    // onBeforeDelete
    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――

    @IsTest
    static void test_beforeDelete_definitiva_deniedWithoutFinance() {
        User u = getAdminUser();
        removeUserFromFinanceGroup(u.Id);

        System.runAs(u) {
            Operazione_Export__c operazione = getOperazione();
            Linea_Export__c linea = getLinea();
            Tranche_Export__c tranche = getTranche();

            Gestione_Fiche_Export__c fiche = buildFiche(
                operazione.Id,
                linea.Id,
                tranche.Id,
                TIPOLOGIA_DEFINITIVA
            );
            insert fiche;

            Test.startTest();
            try {
                delete fiche;
                System.assert(false, 'Delete definitiva deve fallire senza gruppo Finance');
            } catch (DmlException e) {
                System.assert(
                    e.getMessage().contains('Non è possibile cancellare la Fiche Definitiva'),
                    e.getMessage()
                );
            }
            Test.stopTest();
        }
    }

    @IsTest
    static void test_beforeDelete_preliminare_ok() {
        User u = getAdminUser();
        System.runAs(u) {
            Operazione_Export__c operazione = getOperazione();
            Linea_Export__c linea = getLinea();
            Tranche_Export__c tranche = getTranche();

            Gestione_Fiche_Export__c fiche = buildFiche(
                operazione.Id,
                linea.Id,
                tranche.Id,
                TIPOLOGIA_PRELIMINARE
            );
            insert fiche;

            Test.startTest();
            delete fiche;
            Test.stopTest();

            Integer remaining = [
                SELECT COUNT()
                FROM Gestione_Fiche_Export__c
                WHERE Id = :fiche.Id
            ];
            System.assertEquals(0, remaining);
        }
    }

    @IsTest
    static void test_beforeDelete_definitiva_okWithFinanceMembership() {
        User u = getAdminUser();
        ensureUserInFinanceGroup(u.Id);

        System.runAs(u) {
            Operazione_Export__c operazione = getOperazione();
            Linea_Export__c linea = getLinea();
            Tranche_Export__c tranche = getTranche();

            Gestione_Fiche_Export__c fiche = buildFiche(
                operazione.Id,
                linea.Id,
                tranche.Id,
                TIPOLOGIA_DEFINITIVA
            );
            insert fiche;

            Test.startTest();
            delete fiche;
            Test.stopTest();

            Integer remaining = [
                SELECT COUNT()
                FROM Gestione_Fiche_Export__c
                WHERE Id = :fiche.Id
            ];
            System.assertEquals(0, remaining);
        }
    }

    @IsTest
    static void test_beforeDelete_denyWhenOperazioneChiusaPersa() {
        User u = getAdminUser();
        System.runAs(u) {
            Operazione_Export__c operazione = getOperazione();
            Linea_Export__c linea = getLinea();
            Tranche_Export__c tranche = getTranche();

            Gestione_Fiche_Export__c fiche = buildFiche(
                operazione.Id,
                linea.Id,
                tranche.Id,
                TIPOLOGIA_PRELIMINARE
            );
            insert fiche;

            operazione.Fase__c = FASE_CHIUSA_PERSA;
            operazione.BypassControlli__c = false;
            update operazione;

            Test.startTest();
            try {
                delete fiche;
                System.assert(false, 'Delete deve fallire con operazione Chiusa Persa');
            } catch (DmlException e) {
                System.assert(
                    e.getMessage().contains('Non è possibile eliminare la fiche nello stato attuale'),
                    e.getMessage()
                );
            }
            Test.stopTest();
        }
    }

    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
    // Bulk
    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――

    @IsTest
    static void test_afterInsert_bulk_updatesNumeroFiche() {
        User u = getAdminUser();
        System.runAs(u) {
            Operazione_Export__c operazione = getOperazione();
            Linea_Export__c linea = getLinea();
            Tranche_Export__c tranche = getTranche();

            List<Gestione_Fiche_Export__c> fiches = new List<Gestione_Fiche_Export__c>();
            for (Integer i = 0; i < 3; i++) {
                fiches.add(buildFiche(operazione.Id, linea.Id, tranche.Id, TIPOLOGIA_PRELIMINARE));
            }

            Test.startTest();
            insert fiches;
            Test.stopTest();

            Operazione_Export__c operazioneAfter = [
                SELECT Numero_Fiche__c
                FROM Operazione_Export__c
                WHERE Id = :operazione.Id
            ];
            System.assertEquals(3, operazioneAfter.Numero_Fiche__c);
        }
    }
}
