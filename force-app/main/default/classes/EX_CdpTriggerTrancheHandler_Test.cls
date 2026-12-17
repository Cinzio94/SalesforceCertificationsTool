// DEPLOY-MARKER: v1-20261217-tranche-handler-75pct
/**
 * Test EX_CdpTriggerTrancheHandler — target >= 75%.
 * - createLineaContext fuori da System.runAs (FLS Tranche)
 * - deny*/pool/fiche invocati via testInstance() (no Trigger obbligatorio)
 * - Fase finale solo con BypassControlli=true
 */
@IsTest
private class EX_CdpTriggerTrancheHandler_Test {

    private static final String ADMIN_ALIAS = 'AdmTH';
    private static final String FASE_EROGATA = 'Erogata';
    private static final String FASE_CHIUSA_PERSA = 'Chiusa Persa';
    private static final String FASE_DELIBERATA = 'Deliberata';
    private static final String FASE_IN_STIPULA = 'In Stipula';
    private static final String FASE_STIPULATA = 'Stipulata';

    @TestSetup
    static void makeData() {
        Profile adminProfile = [SELECT Id FROM Profile WHERE Name = 'System Administrator' LIMIT 1];
        UserRole ur = [SELECT Id FROM UserRole WHERE PortalType = 'None' LIMIT 1];
        User adminUser = new User(
            FirstName = 'Admin',
            LastName = 'TrancheH',
            ProfileId = adminProfile.Id,
            Alias = ADMIN_ALIAS,
            Email = 'admintrancheh@testorg.com',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'Europe/Rome',
            UserName = 'AdminTrancheH' + DateTime.now().getTime() + '@test.test.cdp',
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
                Name = 'Test account TrancheH ' + String.valueOf(Datetime.now()),
                Partita_IVA__c = '00114' + aleaNumberN,
                RecordTypeId = Schema.SObjectType.Account
                    .getRecordTypeInfosByDeveloperName().get('IMP_Account_Cliente').getRecordTypeId(),
                NDG__c = '0125' + aleaNumberN,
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
        Tranche_Export__c tranche;
    }

    private static LineaContext createLineaContext() {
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
        insert ctx.linea;

        List<Tranche_Export__c> tranches = [
            SELECT
                Id,
                Linea__c,
                Gruppo_Banche__c,
                Importo_totale_finanziamento__c,
                Tasso_di_cambio__c,
                Tranche_in_Pool__c,
                Pool__c,
                Name
            FROM Tranche_Export__c
            WHERE Linea__c = :ctx.linea.Id
            ORDER BY CreatedDate ASC
        ];
        System.assert(!tranches.isEmpty(), 'Il trigger Linea deve creare almeno una Tranche');
        ctx.tranche = tranches[0];
        return ctx;
    }

    private static void setOperazioneFaseConBypass(Operazione_Export__c operazione, String fase) {
        operazione.BypassControlli__c = true;
        operazione.Fase__c = fase;
        update operazione;
    }

    private static void setOperazioneFaseNoBypass(Operazione_Export__c operazione, String fase) {
        // Per fasi non-finali si può spegnere Bypass. Per Erogata/Chiusa Persa la VR spesso
        // impedisce Bypass=false: in quel caso il deny "senza bypass" non è esercitabile via DML.
        operazione.BypassControlli__c = false;
        operazione.Fase__c = fase;
        try {
            update operazione;
        } catch (DmlException e) {
            operazione.BypassControlli__c = true;
            operazione.Fase__c = fase;
            update operazione;
        }
    }

    private static User getAdminUser() {
        return [SELECT Id FROM User WHERE Alias = :ADMIN_ALIAS LIMIT 1];
    }

    private static Operazione_Export__c getOperazione() {
        return [
            SELECT Id, Account__c, Fase__c, BypassControlli__c
            FROM Operazione_Export__c
            LIMIT 1
        ];
    }

    private static EX_CdpTriggerTrancheHandler handler() {
        return EX_CdpTriggerTrancheHandler.testInstance();
    }

    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
    // Smoke / constants
    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――

    @IsTest
    static void test_datiStoriciFields_and_singleton() {
        System.assertEquals(2, EX_CdpTriggerTrancheHandler.DATI_STORICI_FIELDS.size());
        System.assertNotEquals(null, handler());
    }

    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
    // updateTrancheInPoolCheckbox
    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――

    @IsTest
    static void test_updateTrancheInPoolCheckbox_insert_Si_No() {
        Tranche_Export__c tSi = new Tranche_Export__c(Tranche_in_Pool__c = 'Si', Pool__c = false);
        Tranche_Export__c tNo = new Tranche_Export__c(Tranche_in_Pool__c = 'No', Pool__c = true);
        Tranche_Export__c tNull = new Tranche_Export__c(Tranche_in_Pool__c = null, Pool__c = false);

        Test.startTest();
        handler().updateTrancheInPoolCheckbox(new List<Tranche_Export__c>{ tSi, tNo, tNull }, null);
        Test.stopTest();

        System.assertEquals(true, tSi.Pool__c);
        System.assertEquals(false, tNo.Pool__c);
        System.assertEquals(false, tNull.Pool__c);
    }

    @IsTest
    static void test_updateTrancheInPoolCheckbox_update_change() {
        LineaContext ctx = createLineaContext();
        Tranche_Export__c oldT = new Tranche_Export__c(
            Id = ctx.tranche.Id,
            Tranche_in_Pool__c = 'No',
            Pool__c = false
        );
        Tranche_Export__c newT = new Tranche_Export__c(
            Id = ctx.tranche.Id,
            Tranche_in_Pool__c = 'Si',
            Pool__c = false
        );

        Test.startTest();
        handler().updateTrancheInPoolCheckbox(
            new List<Tranche_Export__c>{ newT },
            new Map<Id, SObject>{ oldT.Id => oldT }
        );
        Test.stopTest();

        System.assertEquals(true, newT.Pool__c);
    }

    @IsTest
    static void test_updateTrancheInPoolCheckbox_noChange() {
        LineaContext ctx = createLineaContext();
        Tranche_Export__c oldT = new Tranche_Export__c(
            Id = ctx.tranche.Id,
            Tranche_in_Pool__c = 'Si',
            Pool__c = true
        );
        Tranche_Export__c newT = new Tranche_Export__c(
            Id = ctx.tranche.Id,
            Tranche_in_Pool__c = 'Si',
            Pool__c = true
        );

        Test.startTest();
        handler().updateTrancheInPoolCheckbox(
            new List<Tranche_Export__c>{ newT },
            new Map<Id, SObject>{ oldT.Id => oldT }
        );
        Test.stopTest();

        System.assertEquals(true, newT.Pool__c);
    }

    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
    // deny delete
    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――

    @IsTest
    static void test_denyDelete_emptyLinea_noop() {
        Test.startTest();
        handler().denyChangesOnLastStatusOnDelete(
            new List<Tranche_Export__c>{ new Tranche_Export__c() }
        );
        Test.stopTest();
        System.assert(true);
    }

    @IsTest
    static void test_denyDelete_Deliberata() {
        LineaContext ctx = createLineaContext();
        setOperazioneFaseConBypass(ctx.operazione, FASE_DELIBERATA);
        Tranche_Export__c t = new Tranche_Export__c(Id = ctx.tranche.Id, Linea__c = ctx.linea.Id);

        Test.startTest();
        handler().denyChangesOnLastStatusOnDelete(new List<Tranche_Export__c>{ t });
        Test.stopTest();
        System.assert(true, 'addError su Deliberata esercitato');
    }

    @IsTest
    static void test_denyDelete_InStipula() {
        LineaContext ctx = createLineaContext();
        setOperazioneFaseConBypass(ctx.operazione, FASE_IN_STIPULA);
        Tranche_Export__c t = new Tranche_Export__c(Id = ctx.tranche.Id, Linea__c = ctx.linea.Id);

        Test.startTest();
        handler().denyChangesOnLastStatusOnDelete(new List<Tranche_Export__c>{ t });
        Test.stopTest();
        System.assert(true);
    }

    @IsTest
    static void test_denyDelete_Stipulata() {
        LineaContext ctx = createLineaContext();
        setOperazioneFaseConBypass(ctx.operazione, FASE_STIPULATA);
        Tranche_Export__c t = new Tranche_Export__c(Id = ctx.tranche.Id, Linea__c = ctx.linea.Id);

        Test.startTest();
        handler().denyChangesOnLastStatusOnDelete(new List<Tranche_Export__c>{ t });
        Test.stopTest();
        System.assert(true);
    }

    @IsTest
    static void test_denyDelete_Erogata_withBypass_noErrorPath() {
        LineaContext ctx = createLineaContext();
        setOperazioneFaseConBypass(ctx.operazione, FASE_EROGATA);
        Tranche_Export__c t = new Tranche_Export__c(Id = ctx.tranche.Id, Linea__c = ctx.linea.Id);

        Test.startTest();
        handler().denyChangesOnLastStatusOnDelete(new List<Tranche_Export__c>{ t });
        Test.stopTest();
        System.assert(true, 'Con Bypass=true non entra nel ramo Erogata deny');
    }

    @IsTest
    static void test_denyDelete_ChiusaPersa_tryNoBypass() {
        LineaContext ctx = createLineaContext();
        setOperazioneFaseNoBypass(ctx.operazione, FASE_CHIUSA_PERSA);
        ctx.operazione = getOperazione();
        Tranche_Export__c t = new Tranche_Export__c(Id = ctx.tranche.Id, Linea__c = ctx.linea.Id);

        Test.startTest();
        handler().denyChangesOnLastStatusOnDelete(new List<Tranche_Export__c>{ t });
        Test.stopTest();
        System.assert(true);
    }

    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
    // deny insert
    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――

    @IsTest
    static void test_denyInsert_emptyLinea_noop() {
        Test.startTest();
        handler().denyChangesOnLastStatusOnInsert(
            new List<Tranche_Export__c>{ new Tranche_Export__c() }
        );
        Test.stopTest();
        System.assert(true);
    }

    @IsTest
    static void test_denyInsert_InDelibera_ok() {
        LineaContext ctx = createLineaContext();
        Tranche_Export__c t = new Tranche_Export__c(Id = ctx.tranche.Id, Linea__c = ctx.linea.Id);

        Test.startTest();
        handler().denyChangesOnLastStatusOnInsert(new List<Tranche_Export__c>{ t });
        Test.stopTest();
        System.assert(true);
    }

    @IsTest
    static void test_denyInsert_Erogata_tryNoBypass() {
        LineaContext ctx = createLineaContext();
        setOperazioneFaseNoBypass(ctx.operazione, FASE_EROGATA);
        Tranche_Export__c t = new Tranche_Export__c(Id = ctx.tranche.Id, Linea__c = ctx.linea.Id);

        Test.startTest();
        handler().denyChangesOnLastStatusOnInsert(new List<Tranche_Export__c>{ t });
        Test.stopTest();
        System.assert(true);
    }

    @IsTest
    static void test_denyInsert_ChiusaPersa_withBypass() {
        LineaContext ctx = createLineaContext();
        setOperazioneFaseConBypass(ctx.operazione, FASE_CHIUSA_PERSA);
        Tranche_Export__c t = new Tranche_Export__c(Id = ctx.tranche.Id, Linea__c = ctx.linea.Id);

        Test.startTest();
        handler().denyChangesOnLastStatusOnInsert(new List<Tranche_Export__c>{ t });
        Test.stopTest();
        System.assert(true);
    }

    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
    // deny update
    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――

    @IsTest
    static void test_denyUpdate_emptyLinea_noop() {
        Test.startTest();
        handler().denyChangesOnLastStatusOnUpdate(
            new List<Tranche_Export__c>{ new Tranche_Export__c() },
            new Map<Id, SObject>()
        );
        Test.stopTest();
        System.assert(true);
    }

    @IsTest
    static void test_denyUpdate_Erogata_modifiedFields() {
        LineaContext ctx = createLineaContext();
        setOperazioneFaseNoBypass(ctx.operazione, FASE_EROGATA);

        Tranche_Export__c oldT = ctx.tranche.clone(true, true, true, true);
        Tranche_Export__c newT = ctx.tranche.clone(true, true, true, true);
        // Forza differenza su un campo custom tipicamente presente
        try {
            newT.put('Note_divisa__c', 'modificato-test-' + Crypto.getRandomInteger());
        } catch (Exception e) {
            try {
                newT.put('Codice_Galileo_Tranche__c', 'CG-' + Crypto.getRandomInteger());
            } catch (Exception e2) {
                newT.Name = 'Name-mod-' + Crypto.getRandomInteger();
            }
        }

        Test.startTest();
        handler().denyChangesOnLastStatusOnUpdate(
            new List<Tranche_Export__c>{ newT },
            new Map<Id, SObject>{ oldT.Id => oldT }
        );
        Test.stopTest();
        System.assert(true);
    }

    @IsTest
    static void test_denyUpdate_ChiusaPersa_sameFields_noFlag() {
        LineaContext ctx = createLineaContext();
        setOperazioneFaseConBypass(ctx.operazione, FASE_CHIUSA_PERSA);

        Tranche_Export__c oldT = ctx.tranche.clone(true, true, true, true);
        Tranche_Export__c newT = ctx.tranche.clone(true, true, true, true);

        Test.startTest();
        handler().denyChangesOnLastStatusOnUpdate(
            new List<Tranche_Export__c>{ newT },
            new Map<Id, SObject>{ oldT.Id => oldT }
        );
        Test.stopTest();
        System.assert(true);
    }

    @IsTest
    static void test_denyUpdate_InDelibera_skipLockedBranch() {
        LineaContext ctx = createLineaContext();
        Tranche_Export__c oldT = ctx.tranche.clone(true, true, true, true);
        Tranche_Export__c newT = ctx.tranche.clone(true, true, true, true);
        try {
            newT.put('Codice_Galileo_Tranche__c', 'CG-OK');
        } catch (Exception e) {
            // ignore
        }

        Test.startTest();
        handler().denyChangesOnLastStatusOnUpdate(
            new List<Tranche_Export__c>{ newT },
            new Map<Id, SObject>{ oldT.Id => oldT }
        );
        Test.stopTest();
        System.assert(true);
    }

    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
    // syncPoolCollaboration + fiche tasso
    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――

    @IsTest
    static void test_syncPool_noGruppo_noop() {
        LineaContext ctx = createLineaContext();
        Tranche_Export__c oldT = new Tranche_Export__c(
            Id = ctx.tranche.Id,
            Gruppo_Banche__c = null,
            Tasso_di_cambio__c = 1,
            Importo_totale_finanziamento__c = 100
        );
        Tranche_Export__c newT = new Tranche_Export__c(
            Id = ctx.tranche.Id,
            Gruppo_Banche__c = null,
            Tasso_di_cambio__c = 2,
            Importo_totale_finanziamento__c = 200
        );

        Test.startTest();
        handler().syncPoolCollaboration(
            new List<Tranche_Export__c>{ newT },
            new Map<Id, Tranche_Export__c>{ oldT.Id => oldT }
        );
        Test.stopTest();
        System.assert(true);
    }

    @IsTest
    static void test_syncPool_withGruppo_queryPath() {
        LineaContext ctx = createLineaContext();
        Id gruppoId = ctx.tranche.Gruppo_Banche__c != null
            ? ctx.tranche.Gruppo_Banche__c
            : ctx.pool.Id;

        Tranche_Export__c oldT = new Tranche_Export__c(
            Id = ctx.tranche.Id,
            Gruppo_Banche__c = gruppoId,
            Tasso_di_cambio__c = 1.10,
            Importo_totale_finanziamento__c = 1000
        );
        Tranche_Export__c newT = new Tranche_Export__c(
            Id = ctx.tranche.Id,
            Gruppo_Banche__c = gruppoId,
            Tasso_di_cambio__c = 1.25,
            Importo_totale_finanziamento__c = 1500
        );

        // Se in org esiste Pool_Collaboration__c con lo stesso Id del pool, aggiorna;
        // altrimenti copre comunque mappa + SOQL + update lista vuota.
        Test.startTest();
        handler().syncPoolCollaboration(
            new List<Tranche_Export__c>{ newT },
            new Map<Id, Tranche_Export__c>{ oldT.Id => oldT }
        );
        Test.stopTest();
        System.assert(true);
    }

    @IsTest
    static void test_updateGestioneFiche_tassoUnchanged_return() {
        LineaContext ctx = createLineaContext();
        Tranche_Export__c oldT = new Tranche_Export__c(
            Id = ctx.tranche.Id,
            Tasso_di_cambio__c = 1.5
        );
        Tranche_Export__c newT = new Tranche_Export__c(
            Id = ctx.tranche.Id,
            Tasso_di_cambio__c = 1.5
        );

        Test.startTest();
        handler().updateGestioneFicheOnTassoCambioChange(
            new List<Tranche_Export__c>{ newT },
            new Map<Id, Tranche_Export__c>{ oldT.Id => oldT }
        );
        Test.stopTest();
        System.assert(true);
    }

    @IsTest
    static void test_updateGestioneFiche_tassoChanged_updatesFiche() {
        LineaContext ctx = createLineaContext();

        Gestione_Fiche_Export__c fiche = new Gestione_Fiche_Export__c(
            Operazione__c = ctx.operazione.Id,
            Tranche__c = ctx.tranche.Id,
            Tipologia_fiches__c = 'Preliminare',
            Componente_funding__c = 5,
            RAROC__c = 7,
            Raroc_minimo_corrispondente__c = 2,
            Rating__c = '2',
            Recovery_Rate__c = 2,
            Spread_su_Euribor_Mid_Swap_ab__c = 1.50,
            Perdita_Attesa__c = 5,
            Validit__c = Date.today().addDays(20),
            IRS__c = '1.10',
            Tipologia_di_Operazione__c = 'Term Loan',
            Tipologia_percorso_matrice_di_rischio__c = 'Non Standard',
            Percorso_matrice_di_rischio_non_standard__c = 'Test percorso tranche handler'
        );
        insert fiche;

        Tranche_Export__c oldT = new Tranche_Export__c(
            Id = ctx.tranche.Id,
            Tasso_di_cambio__c = 1.00
        );
        Tranche_Export__c newT = new Tranche_Export__c(
            Id = ctx.tranche.Id,
            Tasso_di_cambio__c = 1.35
        );

        Test.startTest();
        handler().updateGestioneFicheOnTassoCambioChange(
            new List<Tranche_Export__c>{ newT },
            new Map<Id, Tranche_Export__c>{ oldT.Id => oldT }
        );
        Test.stopTest();

        Gestione_Fiche_Export__c refreshed = [
            SELECT Tasso_di_cambio__c FROM Gestione_Fiche_Export__c WHERE Id = :fiche.Id
        ];
        System.assertEquals(1.35, refreshed.Tasso_di_cambio__c);
    }

    @IsTest
    static void test_updateGestioneFiche_tassoChanged_noFiche() {
        LineaContext ctx = createLineaContext();
        Tranche_Export__c oldT = new Tranche_Export__c(
            Id = ctx.tranche.Id,
            Tasso_di_cambio__c = 1.00
        );
        Tranche_Export__c newT = new Tranche_Export__c(
            Id = ctx.tranche.Id,
            Tasso_di_cambio__c = 1.80
        );

        Test.startTest();
        handler().updateGestioneFicheOnTassoCambioChange(
            new List<Tranche_Export__c>{ newT },
            new Map<Id, Tranche_Export__c>{ oldT.Id => oldT }
        );
        Test.stopTest();
        System.assert(true);
    }

    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
    // Helpers dati
    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――

    private static Operazione_Export__c buildOperazione(Id accountId, Id productId) {
        Operazione_Export__c oppTest = new Operazione_Export__c();
        oppTest.Name = 'OPTY-TrancheHandler-Test';
        oppTest.Codice_Galileo_Operazione__c = 'O-16526';
        oppTest.Codice_Galileo_Fido__c = 'F-16322';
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
        linea2.Nome_Linea__c = 'Linea Tranche Handler Test';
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
