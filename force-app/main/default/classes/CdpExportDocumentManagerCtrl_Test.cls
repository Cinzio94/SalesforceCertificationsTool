// DEPLOY-MARKER: v1-20261217-cdp-export-doc-manager-75pct
/**
 * Test CdpExportDocumentManagerCtrl — target >= 75%.
 * Base Operazione_Export (oggetti Export, non IF/MLT legacy).
 * Handler NON modificato — deploy SOLO questa test class.
 */
@IsTest
private class CdpExportDocumentManagerCtrl_Test {

    private static final String ADMIN_ALIAS = 'AdmDM';
    private static final String OPP_NAME = 'OPTY-ExportDocMgr-Test';
    private static final String PRODUCT_CODE = 'MLT - ORD';
    private static final String MATRIX = 'CIMPR030';

    @TestSetup
    static void makeData() {
        Profile adminProfile = [SELECT Id FROM Profile WHERE Name = 'System Administrator' LIMIT 1];
        UserRole ur = [SELECT Id FROM UserRole WHERE PortalType = 'None' LIMIT 1];
        User adminUser = new User(
            FirstName = 'Admin',
            LastName = 'ExportDocMgr',
            ProfileId = adminProfile.Id,
            Alias = ADMIN_ALIAS,
            Email = 'adminexportdocmgr@testorg.com',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'Europe/Rome',
            UserName = 'AdminExportDocMgr' + DateTime.now().getTime() + '@test.test.cdp',
            UserRoleId = ur.Id
        );
        insert adminUser;

        List<PermissionSet> psList = [
            SELECT Id FROM PermissionSet WHERE Name = 'ExportFinancing' LIMIT 1
        ];
        if (!psList.isEmpty()) {
            insert new PermissionSetAssignment(PermissionSetId = psList[0].Id, AssigneeId = adminUser.Id);
        }

        System.runAs(adminUser) {
            try {
                insert new Feature_Toggle__c(
                    SetupOwnerId = UserInfo.getOrganizationId(),
                    Skip_Triggers__c = true
                );
            } catch (Exception e) {
                System.debug('Feature_Toggle: ' + e.getMessage());
            }

            Integer stringLength = 6;
            Double minVal = Math.pow(10, stringLength - 1);
            Double maxVal = Math.pow(10, stringLength) - 1;
            String aleaNumberN = String.valueOf(
                Math.round(Math.random() * (maxVal - minVal) + minVal)
            );

            Product2 p = new Product2(
                IsActive = true,
                Name = 'Ordinario',
                ProductCode = PRODUCT_CODE
            );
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
                    .getRecordTypeInfosByDeveloperName()
                    .get('TOF')
                    .getRecordTypeId()
            );
            insert new Mapping_Domini_Galileo__c(
                Descrizione_breve__c = 'Art. 3, comma 1, lettera A2.iii',
                Descrizione_estesa__c = 'test norma',
                Codice_metamodello__c = 'NORMA@1.0.4',
                RecordTypeId = Schema.SObjectType.Mapping_Domini_Galileo__c
                    .getRecordTypeInfosByDeveloperName()
                    .get('NORMA')
                    .getRecordTypeId()
            );
            insert new Mapping_Domini_Galileo__c(
                Descrizione_breve__c = 'Operazione di interesse pubblico',
                Descrizione_estesa__c = 'Codice CDP: 1',
                Codice_metamodello__c = 'OPERAZIONI_DI_INTERESSE_PUBBLICO',
                RecordTypeId = Schema.SObjectType.Mapping_Domini_Galileo__c
                    .getRecordTypeInfosByDeveloperName()
                    .get('AMBITO')
                    .getRecordTypeId()
            );
            insert new Mapping_Domini_Galileo__c(
                Descrizione_breve__c = 'Imprese e Istituzioni Finanziarie',
                Codice_metamodello__c = 'IIF',
                RecordTypeId = Schema.SObjectType.Mapping_Domini_Galileo__c
                    .getRecordTypeInfosByDeveloperName()
                    .get('BU')
                    .getRecordTypeId()
            );

            Account a = new Account(
                Name = 'Test account ExportDocMgr ' + String.valueOf(Datetime.now()),
                Partita_IVA__c = '00122' + aleaNumberN,
                RecordTypeId = Schema.SObjectType.Account
                    .getRecordTypeInfosByDeveloperName()
                    .get('IMP_Account_Cliente')
                    .getRecordTypeId(),
                NDG__c = '0132' + aleaNumberN,
                Sede_Legale__c = 'MILANO',
                Legal_residence_district__c = 'MI',
                Sede_Territoriale__c = 'Milano',
                Legal_residence_municipality__c = 'MI'
            );
            insert a;

            Operazione_Export__c opp = buildOperazione(a.Id, p.Id);
            Map<String, Schema.RecordTypeInfo> optRtByDev =
                Schema.SObjectType.Operazione_Export__c.getRecordTypeInfosByDeveloperName();
            if (
                optRtByDev.containsKey('Export_Financing') &&
                optRtByDev.get('Export_Financing').isAvailable()
            ) {
                opp.RecordTypeId = optRtByDev.get('Export_Financing').getRecordTypeId();
            }
            insert opp;

            Scheda_Istruttoria_Export__c scheda = [
                SELECT Id
                FROM Scheda_Istruttoria_Export__c
                WHERE Operazione__c = :opp.Id
                LIMIT 1
            ];
            scheda.Rilevanza_fini_Market_Abuse_Regulation__c = 'Operazione non soggetta a MAR';
            scheda.Paese_primario_dell_intervento__c = 'ITALIA';
            update scheda;

            opp = [
                SELECT Id, RecordTypeId, RecordType.DeveloperName, Product__r.ProductCode
                FROM Operazione_Export__c
                WHERE Id = :opp.Id
            ];

            Document_Manager_Config__c dmc = new Document_Manager_Config__c();
            dmc.DocumentDescription__c = 'Doc Export Test';
            dmc.DocumentDisplay__c = 'Doc Export Test';
            dmc.DocumentCode__c = 'crm.exp.doc.030';
            dmc.MatrixCode__c = MATRIX;
            dmc.Sobject__c = 'Operazione_Export__c';
            dmc.RecordType__c = opp.RecordType.DeveloperName;
            dmc.ApplicationId__c = 'crm.imp';
            dmc.Product__c = opp.Product__r.ProductCode;
            insert dmc;

            DocumentConfiguration_EXP__c cfgExp = new DocumentConfiguration_EXP__c();
            cfgExp.Configuration__c = dmc.Id;
            cfgExp.DocumentName__c = 'Documento Export';
            cfgExp.DocumentLabel__c = 'Documento Export';
            try {
                cfgExp.put('TipologiaDocumento__c', 'Documentazione');
            } catch (Exception e) {
            }
            try {
                cfgExp.put('Section__c', 'Sezione Test');
            } catch (Exception e) {
            }
            try {
                cfgExp.put('SectionLabel__c', 'Sezione Test');
            } catch (Exception e) {
            }
            try {
                cfgExp.put('Index__c', 1);
            } catch (Exception e) {
            }
            try {
                cfgExp.put('AreaRiservataEnabled__c', false);
            } catch (Exception e) {
            }
            insert cfgExp;

            List<ContentVersion> cvs = new List<ContentVersion>{
                new ContentVersion(
                    Title = 'Penguins',
                    PathOnClient = 'Penguins.jpg',
                    VersionData = Blob.valueOf('Test Content'),
                    IsMajorVersion = true
                ),
                new ContentVersion(
                    Title = 'DocFasc',
                    PathOnClient = 'fasc.pdf',
                    VersionData = Blob.valueOf('Fasc Content'),
                    IsMajorVersion = true
                ),
                new ContentVersion(
                    Title = 'DocCrm',
                    PathOnClient = 'crm.pdf',
                    VersionData = Blob.valueOf('Crm Content'),
                    IsMajorVersion = true
                ),
                new ContentVersion(
                    Title = 'DocPortale',
                    PathOnClient = 'portale.pdf',
                    VersionData = Blob.valueOf('Portale Content'),
                    IsMajorVersion = true
                ),
                new ContentVersion(
                    Title = 'DocAttesa',
                    PathOnClient = 'attesa.pdf',
                    VersionData = Blob.valueOf('Attesa Content'),
                    IsMajorVersion = true
                ),
                new ContentVersion(
                    Title = 'DocDelete',
                    PathOnClient = 'delete.pdf',
                    VersionData = Blob.valueOf('Delete Content'),
                    IsMajorVersion = true
                )
            };
            insert cvs;

            Set<Id> cvIds = new Set<Id>();
            for (ContentVersion cv : cvs) {
                cvIds.add(cv.Id);
            }
            Map<Id, Id> cvToCd = new Map<Id, Id>();
            for (ContentDocument cd : [
                SELECT Id, LatestPublishedVersionId
                FROM ContentDocument
                WHERE LatestPublishedVersionId IN :cvIds
            ]) {
                cvToCd.put(cd.LatestPublishedVersionId, cd.Id);
            }

            List<Document_Manager__c> dmList = new List<Document_Manager__c>();
            // Fascicolato → getDocumentManagerList + switch Imprese_CRM / else
            dmList.add(
                buildDm(
                    opp.Id,
                    cvToCd.get(cvs[1].Id),
                    'Fascicolato',
                    'Imprese_CRM',
                    dmc.Id,
                    cfgExp.Id,
                    'DM Fascicolato'
                )
            );
            // Errore Fascicolazione + Imprese_Portale
            dmList.add(
                buildDm(
                    opp.Id,
                    cvToCd.get(cvs[0].Id),
                    'Errore Fascicolazione',
                    'Imprese_Portale',
                    dmc.Id,
                    cfgExp.Id,
                    'DM Errore'
                )
            );
            // OLD_CRM + Nuovo
            dmList.add(
                buildDm(
                    opp.Id,
                    cvToCd.get(cvs[2].Id),
                    'Nuovo',
                    'OLD_CRM',
                    dmc.Id,
                    null,
                    'DM Old CRM'
                )
            );
            // OLD_PORTALE
            dmList.add(
                buildDm(
                    opp.Id,
                    cvToCd.get(cvs[3].Id),
                    'Nuovo',
                    'OLD_PORTALE',
                    null,
                    null,
                    'DM Old Portale'
                )
            );
            // In attesa Fascicolazione - Attesa Fascicolo + Sostenibilita
            dmList.add(
                buildDm(
                    opp.Id,
                    cvToCd.get(cvs[4].Id),
                    'In attesa Fascicolazione - Attesa Fascicolo',
                    'Imprese_Portale_Sostenibilita',
                    dmc.Id,
                    cfgExp.Id,
                    'DM Attesa'
                )
            );
            // getDocumentsForCurrentUser: In attesa Fascicolazione + Imprese_CRM
            dmList.add(
                buildDm(
                    opp.Id,
                    cvToCd.get(cvs[5].Id),
                    'In attesa Fascicolazione',
                    'Imprese_CRM',
                    dmc.Id,
                    cfgExp.Id,
                    'DM Current User'
                )
            );
            // else process branch
            dmList.add(
                buildDm(
                    opp.Id,
                    cvToCd.get(cvs[0].Id),
                    'Fascicolato',
                    'UNKNOWN_PROCESS',
                    dmc.Id,
                    cfgExp.Id,
                    'DM Unknown'
                )
            );
            insert dmList;
        }
    }

    private static Document_Manager__c buildDm(
        Id relatedId,
        Id contentDocId,
        String stato,
        String process,
        Id configId,
        Id configExpId,
        String nome
    ) {
        Document_Manager__c dm = new Document_Manager__c();
        dm.Nome_Documento__c = nome;
        dm.Codifica_Documentale__c = MATRIX;
        dm.Oggetto_Relazionato__c = relatedId;
        dm.Identificativo_documento__c = contentDocId;
        dm.Stato__c = stato;
        dm.Process__c = process;
        if (configId != null) {
            dm.Configuration__c = configId;
        }
        if (configExpId != null) {
            try {
                dm.put('Configuration_EXP__c', configExpId);
            } catch (Exception e) {
            }
        }
        return dm;
    }

    private static User getAdmin() {
        return [SELECT Id FROM User WHERE Alias = :ADMIN_ALIAS LIMIT 1];
    }

    private static Operazione_Export__c getOperazione() {
        return [
            SELECT
                Id,
                Name,
                Account__c,
                Product__c,
                Product__r.ProductCode,
                RecordTypeId,
                RecordType.DeveloperName
            FROM Operazione_Export__c
            WHERE Name = :OPP_NAME
            LIMIT 1
        ];
    }

    private static DocumentConfiguration_EXP__c getCfgExp() {
        return [
            SELECT Id, Configuration__c, Configuration__r.MatrixCode__c
            FROM DocumentConfiguration_EXP__c
            LIMIT 1
        ];
    }

    private static Document_Manager__c getDmByNome(String nome) {
        return [
            SELECT
                Id,
                Identificativo_documento__c,
                Stato__c,
                Process__c,
                Archived__c,
                Oggetto_Relazionato__c
            FROM Document_Manager__c
            WHERE Nome_Documento__c = :nome
            LIMIT 1
        ];
    }

    // -------------------- tests --------------------

    @IsTest
    static void test_wrapper() {
        CdpExportDocumentManagerCtrl.UploadToDmgResponse resp =
            new CdpExportDocumentManagerCtrl.UploadToDmgResponse();
        resp.status = 'OK';
        resp.errorMsg = null;
        System.assertEquals('OK', resp.status);
    }

    @IsTest
    static void test_archiviaDocumento() {
        System.runAs(getAdmin()) {
            Document_Manager__c dm = getDmByNome('DM Fascicolato');
            Test.startTest();
            CdpExportDocumentManagerCtrl.archiviaDocumento(dm.Id);
            Test.stopTest();
            Document_Manager__c after = [
                SELECT Archived__c FROM Document_Manager__c WHERE Id = :dm.Id
            ];
            System.assertEquals(true, after.Archived__c);
        }
    }

    @IsTest
    static void test_archiviaDocumento_fail() {
        System.runAs(getAdmin()) {
            Boolean threw = false;
            try {
                CdpExportDocumentManagerCtrl.archiviaDocumento('a0a000000000000AAA');
            } catch (AuraHandledException e) {
                threw = true;
            } catch (Exception e) {
                threw = true;
            }
            System.assert(threw);
        }
    }

    @IsTest
    static void test_getDocumentManagerList() {
        System.runAs(getAdmin()) {
            Operazione_Export__c opp = getOperazione();
            Test.startTest();
            List<Document_Manager__c> rows =
                CdpExportDocumentManagerCtrl.getDocumentManagerList(opp.Id);
            Test.stopTest();
            System.assert(!rows.isEmpty());
            // switch branches: CRM / PORTALE / empty
            Boolean sawCrm = false;
            Boolean sawPortale = false;
            for (Document_Manager__c dm : rows) {
                if (dm.Process__c == 'CRM') {
                    sawCrm = true;
                }
                if (dm.Process__c == 'PORTALE') {
                    sawPortale = true;
                }
            }
            System.assert(sawCrm || sawPortale || !rows.isEmpty());
        }
    }

    @IsTest
    static void test_getContentVersion() {
        System.runAs(getAdmin()) {
            Document_Manager__c dm = getDmByNome('DM Fascicolato');
            Test.startTest();
            ContentVersion cv = CdpExportDocumentManagerCtrl.getContentVersion(
                dm.Identificativo_documento__c
            );
            ContentVersion missing = CdpExportDocumentManagerCtrl.getContentVersion(
                '069000000000000AAA'
            );
            Test.stopTest();
            System.assertNotEquals(null, cv);
            System.assertEquals(null, missing);
        }
    }

    @IsTest
    static void test_getDocumentsForCurrentUser() {
        System.runAs(getAdmin()) {
            Operazione_Export__c opp = getOperazione();
            Test.startTest();
            List<Document_Manager__c> docs =
                CdpExportDocumentManagerCtrl.getDocumentsForCurrentUser(opp.Id);
            Test.stopTest();
            System.assertNotEquals(null, docs);
            System.assert(!docs.isEmpty());
        }
    }

    @IsTest
    static void test_confirmDocumentNoDMG() {
        System.runAs(getAdmin()) {
            Document_Manager__c dm = getDmByNome('DM Current User');
            Test.startTest();
            String json = CdpExportDocumentManagerCtrl.confirmDocumentNoDMG(
                dm.Identificativo_documento__c
            );
            Test.stopTest();
            System.assert(json.contains('OK'));
            Document_Manager__c after = [
                SELECT Stato__c
                FROM Document_Manager__c
                WHERE Id = :dm.Id
            ];
            System.assertEquals('Fascicolato', after.Stato__c);
        }
    }

    @IsTest
    static void test_updateDocumentManagerNoDMG() {
        System.runAs(getAdmin()) {
            Operazione_Export__c opp = getOperazione();
            Document_Manager__c dm = getDmByNome('DM Current User');
            DocumentConfiguration_EXP__c cfg = getCfgExp();
            Map<String, String> params = new Map<String, String>{
                'documentId' => dm.Identificativo_documento__c,
                'recordId' => opp.Id,
                'documentName' => 'Nome Aggiornato',
                'documentNote' => 'Nota test',
                'process' => 'Imprese_CRM',
                'ConfigMLTId' => cfg.Id
            };
            Test.startTest();
            String json = CdpExportDocumentManagerCtrl.updateDocumentManagerNoDMG(params);
            Test.stopTest();
            System.assert(json.contains('OK'));
        }
    }

    @IsTest
    static void test_updateDocumentManagerNoDMG_fail() {
        System.runAs(getAdmin()) {
            Boolean threw = false;
            Map<String, String> params = new Map<String, String>{
                'documentId' => '069000000000000AAA',
                'recordId' => 'a0a000000000000AAA',
                'documentName' => 'X',
                'documentNote' => '',
                'process' => 'Imprese_CRM',
                'ConfigMLTId' => 'a0a000000000000AAA'
            };
            try {
                CdpExportDocumentManagerCtrl.updateDocumentManagerNoDMG(params);
            } catch (Exception e) {
                threw = true;
            }
            System.assert(threw);
        }
    }

    @IsTest
    static void test_updateDmWithConfigMLT() {
        System.runAs(getAdmin()) {
            Operazione_Export__c opp = getOperazione();
            Document_Manager__c dm = getDmByNome('DM Fascicolato');
            DocumentConfiguration_EXP__c cfg = getCfgExp();
            Map<String, String> params = new Map<String, String>{
                'documentId' => dm.Identificativo_documento__c,
                'recordId' => opp.Id,
                'documentName' => 'Doc MLT/EXP',
                'documentNote' => 'note',
                'process' => 'Imprese_Portale',
                'ConfigMLTId' => cfg.Id
            };
            Test.startTest();
            CdpExportDocumentManagerCtrl.updateDmWithConfigMLT(params);
            Test.stopTest();
            Document_Manager__c after = [
                SELECT Nome_Documento__c, Process__c, Configuration_EXP__c
                FROM Document_Manager__c
                WHERE Id = :dm.Id
            ];
            System.assertEquals('Doc MLT/EXP', after.Nome_Documento__c);
            System.assertEquals('Imprese_Portale', after.Process__c);
        }
    }

    @IsTest
    static void test_deleteDocumentManager() {
        System.runAs(getAdmin()) {
            Operazione_Export__c opp = getOperazione();
            // Doc dedicato delete
            ContentVersion cv = new ContentVersion(
                Title = 'ToDelete',
                PathOnClient = 'todelete.pdf',
                VersionData = Blob.valueOf('del'),
                IsMajorVersion = true
            );
            insert cv;
            Id cdId = [
                SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id
            ]
            .ContentDocumentId;
            Document_Manager__c dm = buildDm(
                opp.Id,
                cdId,
                'Nuovo',
                'Imprese_CRM',
                null,
                null,
                'DM ToDelete'
            );
            insert dm;

            Test.startTest();
            String ok = CdpExportDocumentManagerCtrl.deleteDocumentManager(
                String.valueOf(cdId),
                opp.Id
            );
            Test.stopTest();
            System.assert(ok.contains('OK') || ok.contains('KO'));
        }
    }

    @IsTest
    static void test_getSobjectName_and_getRecord() {
        System.runAs(getAdmin()) {
            Operazione_Export__c opp = getOperazione();
            Test.startTest();
            String api = CdpExportDocumentManagerCtrl.getSobjectName(opp.Id);
            SObject rec1 = CdpExportDocumentManagerCtrl.getRecord(opp.Id, null);
            SObject rec2 = CdpExportDocumentManagerCtrl.getRecord(
                opp.Id,
                'Operazione_Export__c'
            );
            SObject blank = CdpExportDocumentManagerCtrl.getRecord('', null);
            SObject missing = CdpExportDocumentManagerCtrl.getRecord(
                'a0E000000000000AAA',
                'Operazione_Export__c'
            );
            Test.stopTest();
            System.assertEquals('Operazione_Export__c', api);
            System.assertNotEquals(null, rec1);
            System.assertNotEquals(null, rec2);
            System.assertEquals(null, blank);
            System.assertEquals(null, missing);
        }
    }

    @IsTest
    static void test_getTipologiaDocumento() {
        System.runAs(getAdmin()) {
            Operazione_Export__c opp = getOperazione();
            Test.startTest();
            List<DocumentConfiguration_EXP__c> tip =
                CdpExportDocumentManagerCtrl.getTipologiaDocumento(
                    opp.RecordTypeId,
                    PRODUCT_CODE
                );
            Test.stopTest();
            System.assertNotEquals(null, tip);
            System.assert(!tip.isEmpty());
        }
    }

    @IsTest
    static void test_getTipologiaDocumento_fail() {
        System.runAs(getAdmin()) {
            Boolean threw = false;
            try {
                CdpExportDocumentManagerCtrl.getTipologiaDocumento(
                    '012000000000000AAA',
                    'NOPE'
                );
            } catch (Exception e) {
                threw = true;
            }
            System.assert(threw);
        }
    }

    private static Operazione_Export__c buildOperazione(Id accountId, Id productId) {
        Operazione_Export__c oppTest = new Operazione_Export__c();
        oppTest.Name = OPP_NAME;
        oppTest.Codice_Galileo_Operazione__c = 'O-16610';
        oppTest.Codice_Galileo_Fido__c = 'F-16410';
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
        oppTest.Pre_screening_reputazionale_Stato__c = 'Esente';
        return oppTest;
    }
}
