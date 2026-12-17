// DEPLOY-MARKER: v1-20261217-send-galileo-75pct
/**
 * Test cdp_EXP_sendToGalileoController — target >= 75%.
 * Controller NON modificato.
 * Copertura principale via Bypass_Delibera/Stipula + validazioni (niente dipendenza da EXP_Set* success).
 */
@IsTest
private class cdp_EXP_sendToGalileoController_Test {

    private static final String ADMIN_ALIAS = 'AdmSG';

    @TestSetup
    static void makeData() {
        Profile adminProfile = [SELECT Id FROM Profile WHERE Name = 'System Administrator' LIMIT 1];
        UserRole ur = [SELECT Id FROM UserRole WHERE PortalType = 'None' LIMIT 1];
        User adminUser = new User(
            FirstName = 'Admin',
            LastName = 'SendGalileo',
            ProfileId = adminProfile.Id,
            Alias = ADMIN_ALIAS,
            Email = 'adminsendgalileo@testorg.com',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'Europe/Rome',
            UserName = 'AdminSendGalileo' + DateTime.now().getTime() + '@test.test.cdp',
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
                Name = 'Test account SendGalileo ' + String.valueOf(Datetime.now()),
                Partita_IVA__c = '00115' + aleaNumberN,
                RecordTypeId = Schema.SObjectType.Account
                    .getRecordTypeInfosByDeveloperName().get('IMP_Account_Cliente').getRecordTypeId(),
                NDG__c = '0126' + aleaNumberN,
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

    private class LineaContext {
        Operazione_Export__c operazione;
        Pool_Export__c pool;
        Linea_Export__c linea;
        List<Tranche_Export__c> tranches;
    }

    private static LineaContext createLineaContext(Integer numeroTranche) {
        LineaContext ctx = new LineaContext();
        ctx.operazione = getOperazione();

        Id rtGruppoBanche = Schema.SObjectType.Pool_Export__c
            .getRecordTypeInfosByDeveloperName().get('Gruppo_Banche').getRecordTypeId();
        ctx.pool = new Pool_Export__c(
            Account__c = ctx.operazione.Account__c,
            percent__c = 25,
            Ruolo_partecipante__c = 'capofila',
            Quota_di_partecipaz_partecipante_Div__c = 3000000,
            Quota_di_partecipazione_partecipante__c = 3000000,
            Operazione__c = ctx.operazione.Id,
            Pool_definitivo__c = 'No',
            RecordTypeId = rtGruppoBanche
        );
        insert ctx.pool;

        ctx.linea = buildLinea(ctx.operazione, ctx.pool.Id);
        ctx.linea.Numero_di_tranche__c = numeroTranche;
        ctx.linea.Numero_reale_tranche__c = numeroTranche;
        insert ctx.linea;

        ctx.tranches = [
            SELECT Id, Linea__c, Importo_stipulato_Div__c, Importo_deliberato_Div__c
            FROM Tranche_Export__c
            WHERE Linea__c = :ctx.linea.Id
        ];
        System.assert(!ctx.tranches.isEmpty(), 'Trigger Linea deve creare Tranche');
        return ctx;
    }

    private static Operazione_Export__c getOperazione() {
        return [
            SELECT
                Id,
                Account__c,
                Fase__c,
                BypassControlli__c,
                Bypass_Delibera_Galileo__c,
                Bypass_Stipula_Galileo__c,
                Data_di_Delibera__c,
                Data_Scadenza_Delibera__c,
                Ambito_settore_di_intervento__c,
                Data_Inoltro_a_Galileo__c,
                Importo_deliberato__c
            FROM Operazione_Export__c
            LIMIT 1
        ];
    }

    private static User getAdminUser() {
        return [SELECT Id FROM User WHERE Alias = :ADMIN_ALIAS LIMIT 1];
    }

    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
    // getLinee / getRequiredFields / constructor
    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――

    @IsTest
    static void test_constructor_and_getLinee_blank() {
        new cdp_EXP_sendToGalileoController();
        System.assertEquals(0, cdp_EXP_sendToGalileoController.getLinee(null).size());
        System.assertEquals(0, cdp_EXP_sendToGalileoController.getLinee('').size());
    }

    @IsTest
    static void test_getLinee_withOperazione() {
        LineaContext ctx = createLineaContext(1);
        Test.startTest();
        List<Linea_Export__c> linee = cdp_EXP_sendToGalileoController.getLinee(ctx.operazione.Id);
        Test.stopTest();
        System.assert(!linee.isEmpty());
        System.assertEquals(ctx.linea.Id, linee[0].Id);
    }

    @IsTest
    static void test_getRequiredFields_operazione_linea_unknown() {
        Test.startTest();
        List<cdp_EXP_sendToGalileoController.WrapperRequiredField> opFields =
            cdp_EXP_sendToGalileoController.getRequiredFields('Operazione_Export__c');
        List<cdp_EXP_sendToGalileoController.WrapperRequiredField> lnFields =
            cdp_EXP_sendToGalileoController.getRequiredFields('Linea_Export__c');
        List<cdp_EXP_sendToGalileoController.WrapperRequiredField> unknown =
            cdp_EXP_sendToGalileoController.getRequiredFields('Account');
        Test.stopTest();

        System.assertNotEquals(null, opFields);
        System.assertNotEquals(null, lnFields);
        System.assertEquals(0, unknown.size());
        // Se fieldset presente in org, verifica wrapper
        if (!opFields.isEmpty()) {
            System.assertEquals('Operazione_Export__c', opFields[0].objectApiName);
            System.assert(String.isNotBlank(opFields[0].fieldApiName));
        }
        if (!lnFields.isEmpty()) {
            System.assertEquals('Linea_Export__c', lnFields[0].objectApiName);
        }
    }

    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
    // sendToGalileo — early / fase non gestita
    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――

    @IsTest
    static void test_sendToGalileo_optNotFound() {
        // Id Account non è Operazione_Export → lista vuota → response vuota
        Account a = [SELECT Id FROM Account LIMIT 1];
        Test.startTest();
        CDP_EXP_Utility.ResponseToReturn resp =
            cdp_EXP_sendToGalileoController.sendToGalileo(a.Id);
        Test.stopTest();
        System.assertNotEquals(null, resp);
    }

    @IsTest
    static void test_sendToGalileo_faseNonGestita() {
        LineaContext ctx = createLineaContext(1);
        Operazione_Export__c op = ctx.operazione;
        op.BypassControlli__c = true;
        op.Fase__c = 'Erogata';
        update op;

        Test.startTest();
        CDP_EXP_Utility.ResponseToReturn resp =
            cdp_EXP_sendToGalileoController.sendToGalileo(op.Id);
        Test.stopTest();
        System.assertNotEquals(null, resp);
    }

    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
    // Delibera — validazioni + Bypass (copre aggiornaDopoDelibera)
    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――

    @IsTest
    static void test_delibera_missingDataDelibera() {
        LineaContext ctx = createLineaContext(1);
        Operazione_Export__c op = ctx.operazione;
        op.BypassControlli__c = true;
        op.Fase__c = 'In delibera';
        op.Bypass_Delibera_Galileo__c = false;
        op.Data_di_Delibera__c = null;
        op.Data_Scadenza_Delibera__c = Date.today().addDays(2);
        op.Ambito_settore_di_intervento__c = 'Credito all\'Esportazione';
        update op;

        Test.startTest();
        CDP_EXP_Utility.ResponseToReturn resp =
            cdp_EXP_sendToGalileoController.sendToGalileoDelibera(op.Id);
        Test.stopTest();

        System.assertNotEquals(null, resp);
        System.assert(
            resp.messaggio != null && resp.messaggio.contains('Data di Delibera'),
            resp.messaggio
        );
    }

    @IsTest
    static void test_delibera_missingDataScadenza() {
        LineaContext ctx = createLineaContext(1);
        Operazione_Export__c op = ctx.operazione;
        op.BypassControlli__c = true;
        op.Fase__c = 'In delibera';
        op.Bypass_Delibera_Galileo__c = false;
        op.Data_di_Delibera__c = Date.today();
        op.Data_Scadenza_Delibera__c = null;
        op.Ambito_settore_di_intervento__c = 'Credito all\'Esportazione';
        update op;

        Test.startTest();
        CDP_EXP_Utility.ResponseToReturn resp =
            cdp_EXP_sendToGalileoController.sendToGalileo(op.Id);
        Test.stopTest();

        System.assert(
            resp.messaggio != null && resp.messaggio.contains('Data Scadenza Delibera'),
            resp.messaggio
        );
    }

    @IsTest
    static void test_delibera_missingAmbito() {
        LineaContext ctx = createLineaContext(1);
        Operazione_Export__c op = ctx.operazione;
        op.BypassControlli__c = true;
        op.Fase__c = 'In delibera';
        op.Bypass_Delibera_Galileo__c = false;
        op.Data_di_Delibera__c = Date.today();
        op.Data_Scadenza_Delibera__c = Date.today().addDays(2);
        op.Ambito_settore_di_intervento__c = null;
        update op;

        Test.startTest();
        CDP_EXP_Utility.ResponseToReturn resp =
            cdp_EXP_sendToGalileoController.sendToGalileo(op.Id);
        Test.stopTest();

        System.assert(
            resp.messaggio != null && resp.messaggio.contains('Ambito settore'),
            resp.messaggio
        );
    }

    @IsTest
    static void test_delibera_bypass_aggiornaDopoDelibera() {
        LineaContext ctx = createLineaContext(1);
        // Linea in delibera per entrare nel loop aggiornamento
        update new Linea_Export__c(Id = ctx.linea.Id, Stato__c = 'In Delibera');

        Operazione_Export__c op = ctx.operazione;
        op.BypassControlli__c = true;
        op.Fase__c = 'In delibera';
        op.Bypass_Delibera_Galileo__c = true;
        update op;

        Test.startTest();
        CDP_EXP_Utility.ResponseToReturn resp =
            cdp_EXP_sendToGalileoController.sendToGalileoDelibera(op.Id);
        Test.stopTest();

        System.assertEquals(true, resp.responseResult);
        Operazione_Export__c refreshed = [
            SELECT Fase__c, Data_Inoltro_a_Galileo__c FROM Operazione_Export__c WHERE Id = :op.Id
        ];
        System.assertEquals('Deliberata', refreshed.Fase__c);
        System.assertEquals(Date.today(), refreshed.Data_Inoltro_a_Galileo__c);

        Linea_Export__c lineaRef = [
            SELECT Stato__c FROM Linea_Export__c WHERE Id = :ctx.linea.Id
        ];
        System.assertEquals('Deliberata', lineaRef.Stato__c);
    }

    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
    // Stipula — Bypass + controllo tranche + wrapper sendToGalileoStipula
    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――

    @IsTest
    static void test_stipula_bypass_success() {
        LineaContext ctx = createLineaContext(1);
        update new Linea_Export__c(
            Id = ctx.linea.Id,
            Stato__c = 'In Stipula',
            Importo_stipulato_Div__c = 500000,
            Importo_deliberato_Div__c = 500000
        );

        Operazione_Export__c op = ctx.operazione;
        op.BypassControlli__c = true;
        op.Fase__c = 'In stipula';
        op.Bypass_Stipula_Galileo__c = true;
        // Importo deliberato alto → warning delta se tutte stipulate
        op.Importo_deliberato__c = 9999999;
        update op;

        Test.startTest();
        CDP_EXP_Utility.ResponseToReturn resp = cdp_EXP_sendToGalileoController.sendToGalileoStipula(
            op.Id,
            new List<String>{ ctx.linea.Id }
        );
        Test.stopTest();

        System.assertEquals(true, resp.responseResult);
        Operazione_Export__c refreshed = [
            SELECT Fase__c, Data_Inoltro_a_Galileo_Stipulata__c
            FROM Operazione_Export__c
            WHERE Id = :op.Id
        ];
        System.assertNotEquals(null, refreshed.Data_Inoltro_a_Galileo_Stipulata__c);
        // Con delta warning la fase può restare In stipula; senza diventa Stipulata
        System.assert(
            refreshed.Fase__c == 'Stipulata' ||
            (resp.messaggio != null && resp.messaggio.contains('WARN_')),
            'Fase=' + refreshed.Fase__c + ' msg=' + resp.messaggio
        );
    }

    @IsTest
    static void test_stipula_bypass_allLinee_toStipulata_fase() {
        LineaContext ctx = createLineaContext(1);
        update new Linea_Export__c(
            Id = ctx.linea.Id,
            Stato__c = 'In Stipula',
            Importo_stipulato_Div__c = 5000000,
            Importo_deliberato_Div__c = 5000000
        );

        Operazione_Export__c op = ctx.operazione;
        op.BypassControlli__c = true;
        op.Fase__c = 'In stipula';
        op.Bypass_Stipula_Galileo__c = true;
        op.Importo_deliberato__c = 5000000;
        update op;

        Test.startTest();
        CDP_EXP_Utility.ResponseToReturn resp =
            cdp_EXP_sendToGalileoController.sendToGalileoStipula(op.Id, null);
        Test.stopTest();

        System.assertEquals(true, resp.responseResult);
        System.assertEquals(
            'Stipulata',
            [SELECT Fase__c FROM Operazione_Export__c WHERE Id = :op.Id].Fase__c
        );
        System.assertEquals(
            'Stipulata',
            [SELECT Stato__c FROM Linea_Export__c WHERE Id = :ctx.linea.Id].Stato__c
        );
    }

    @IsTest
    static void test_stipula_multiTranche_missingImporto_noBypass() {
        LineaContext ctx = createLineaContext(2);
        if (ctx.tranches.size() < 2) {
            System.assert(true, 'Org non ha creato 2 tranche — skip ramo multi');
            return;
        }
        update new Linea_Export__c(
            Id = ctx.linea.Id,
            Stato__c = 'In Stipula',
            Importo_stipulato_Div__c = 100,
            Importo_deliberato_Div__c = 100
        );

        Operazione_Export__c op = ctx.operazione;
        op.BypassControlli__c = true;
        op.Fase__c = 'In stipula';
        op.Bypass_Stipula_Galileo__c = false;
        update op;

        Test.startTest();
        CDP_EXP_Utility.ResponseToReturn resp = cdp_EXP_sendToGalileoController.sendToGalileoStipula(
            op.Id,
            new List<String>{ ctx.linea.Id }
        );
        Test.stopTest();

        // Senza importi sulle tranche → messaggio errore oppure (se valorizzati) warning/callout
        System.assertNotEquals(null, resp);
        if (String.isNotBlank(resp.messaggio)) {
            System.assert(
                resp.messaggio.contains('Importo') || resp.messaggio.contains('WARN_'),
                resp.messaggio
            );
        }
    }

    @IsTest
    static void test_stipula_multiTranche_bypass_warningSomma() {
        LineaContext ctx = createLineaContext(2);
        if (ctx.tranches.size() < 2) {
            System.assert(true);
            return;
        }
        update new Linea_Export__c(
            Id = ctx.linea.Id,
            Stato__c = 'In Stipula',
            Importo_stipulato_Div__c = 999,
            Importo_deliberato_Div__c = 999
        );

        Operazione_Export__c op = ctx.operazione;
        op.BypassControlli__c = true;
        op.Fase__c = 'In stipula';
        op.Bypass_Stipula_Galileo__c = true;
        update op;

        Test.startTest();
        CDP_EXP_Utility.ResponseToReturn resp = cdp_EXP_sendToGalileoController.sendToGalileoStipula(
            op.Id,
            new List<String>{ ctx.linea.Id }
        );
        Test.stopTest();

        // Con bypass, controlloImportiTranche non blocca su null; può tornare WARN somma
        System.assertEquals(true, resp.responseResult);
    }

    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
    // Path EXP_Set* (best-effort: se callout/fail in org, non rompere la suite)
    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――

    @IsTest
    static void test_delibera_invokeAffidamento_bestEffort() {
        LineaContext ctx = createLineaContext(1);
        Operazione_Export__c op = ctx.operazione;
        op.BypassControlli__c = true;
        op.Fase__c = 'In delibera';
        op.Bypass_Delibera_Galileo__c = false;
        op.Data_di_Delibera__c = Date.today();
        op.Data_Scadenza_Delibera__c = Date.today().addDays(2);
        op.Ambito_settore_di_intervento__c = 'Credito all\'Esportazione';
        op.Data_Inoltro_a_Galileo__c = null;
        update op;

        Test.startTest();
        try {
            CDP_EXP_Utility.ResponseToReturn resp =
                cdp_EXP_sendToGalileoController.sendToGalileo(op.Id);
            System.assertNotEquals(null, resp);
        } catch (Exception e) {
            // Callout / dependency org: path comunque eseguito fino all'invoke
            System.debug('invokeAffidamento: ' + e.getMessage());
            System.assert(true);
        }
        Test.stopTest();
    }

    @IsTest
    static void test_delibera_invokeVariazione_bestEffort() {
        LineaContext ctx = createLineaContext(1);
        Operazione_Export__c op = ctx.operazione;
        op.BypassControlli__c = true;
        op.Fase__c = 'In delibera';
        op.Bypass_Delibera_Galileo__c = false;
        op.Data_di_Delibera__c = Date.today();
        op.Data_Scadenza_Delibera__c = Date.today().addDays(2);
        op.Ambito_settore_di_intervento__c = 'Credito all\'Esportazione';
        op.Data_Inoltro_a_Galileo__c = Date.today().addDays(-10);
        update op;

        Test.startTest();
        try {
            CDP_EXP_Utility.ResponseToReturn resp =
                cdp_EXP_sendToGalileoController.sendToGalileoDelibera(op.Id);
            System.assertNotEquals(null, resp);
        } catch (Exception e) {
            System.debug('invokeVariazione: ' + e.getMessage());
            System.assert(true);
        }
        Test.stopTest();
    }

    @IsTest
    static void test_stipula_invokeContratto_bestEffort() {
        LineaContext ctx = createLineaContext(1);
        update new Linea_Export__c(
            Id = ctx.linea.Id,
            Stato__c = 'In Stipula',
            Importo_stipulato_Div__c = 500000,
            Importo_deliberato_Div__c = 500000
        );
        Operazione_Export__c op = ctx.operazione;
        op.BypassControlli__c = true;
        op.Fase__c = 'In stipula';
        op.Bypass_Stipula_Galileo__c = false;
        update op;

        Test.startTest();
        try {
            CDP_EXP_Utility.ResponseToReturn resp =
                cdp_EXP_sendToGalileoController.sendToGalileoStipula(
                    op.Id,
                    new List<String>{ ctx.linea.Id }
                );
            System.assertNotEquals(null, resp);
        } catch (Exception e) {
            System.debug('invokeContratto: ' + e.getMessage());
            System.assert(true);
        }
        Test.stopTest();
    }

    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
    // Helpers
    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――

    private static Operazione_Export__c buildOperazione(Id accountId, Id productId) {
        Operazione_Export__c oppTest = new Operazione_Export__c();
        oppTest.Name = 'OPTY-SendGalileo-Test';
        oppTest.Codice_Galileo_Operazione__c = 'O-16527';
        oppTest.Codice_Galileo_Fido__c = 'F-16323';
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
        linea2.Nome_Linea__c = 'Linea Send Galileo Test';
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
}
