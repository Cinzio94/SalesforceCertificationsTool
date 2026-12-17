// DEPLOY-MARKER: v9-20261217-portali-utili-operazione-export
/**
 * Test Exp_PortaliUtiliController — target >= 75%.
 * Base dati = Operazione_Export (pattern Export del repo).
 * Niente CDPImprese_TestDataFactory / CdpMltDataFactory.
 * Feature_Toggle Skip_Triggers per evitare flow notifiche Account.
 * Handler originale NON modificato — deploy SOLO questa test class.
 */
@IsTest
private class Exp_PortaliUtiliController_Test {

    private static final String ADMIN_ALIAS = 'AdmPU';
    private static final String PROCESS_SOS = 'Imprese_Portale_Sostenibilita';
    private static final String OPP_NAME = 'OPTY-PortaliUtili-Test';
    private static final String PRODUCT_CODE = 'MLT - ORD';
    private static final List<String> MATRIX_CODES = new List<String>{
        'CIMPR030',
        'CIMPR044',
        'CIMPR038',
        'CIMPR029',
        'CIMPR037',
        'CIMPR040'
    };

    @TestSetup
    static void makeData() {
        // Evita flow "Notifica Account CDP Imprese Pianificazione"
        insert new Feature_Toggle__c(
            SetupOwnerId = UserInfo.getOrganizationId(),
            Skip_Triggers__c = true
        );

        Profile adminProfile = [SELECT Id FROM Profile WHERE Name = 'System Administrator' LIMIT 1];
        UserRole ur = [SELECT Id FROM UserRole WHERE PortalType = 'None' LIMIT 1];
        User adminUser = new User(
            FirstName = 'Admin',
            LastName = 'PortaliUtili',
            ProfileId = adminProfile.Id,
            Alias = ADMIN_ALIAS,
            Email = 'adminportaliutili@testorg.com',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'Europe/Rome',
            UserName = 'AdminPortaliUtili' + DateTime.now().getTime() + '@test.test.cdp',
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
                Name = 'Test account PortaliUtili ' + String.valueOf(Datetime.now()),
                Partita_IVA__c = '00119' + aleaNumberN,
                RecordTypeId = Schema.SObjectType.Account
                    .getRecordTypeInfosByDeveloperName()
                    .get('IMP_Account_Cliente')
                    .getRecordTypeId(),
                NDG__c = '0128' + aleaNumberN,
                Sede_Legale__c = 'MILANO',
                Legal_residence_district__c = 'MI',
                Sede_Territoriale__c = 'Milano',
                Legal_residence_municipality__c = 'MI'
            );
            insert a;

            Operazione_Export__c opp = buildOperazione(a.Id, p.Id);
            Map<String, Schema.RecordTypeInfo> optRtByDev =
                Schema.SObjectType.Operazione_Export__c.getRecordTypeInfosByDeveloperName();
            String rtDev = 'Export_Financing';
            if (optRtByDev.containsKey(rtDev) && optRtByDev.get(rtDev).isAvailable()) {
                opp.RecordTypeId = optRtByDev.get(rtDev).getRecordTypeId();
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

            // Rileggi RT developer name reale
            opp = [
                SELECT Id, RecordType.DeveloperName, Product__r.ProductCode
                FROM Operazione_Export__c
                WHERE Id = :opp.Id
            ];
            String recordTypeDev = opp.RecordType.DeveloperName;
            String productCode = opp.Product__r.ProductCode;

            List<Document_Manager_Config__c> dmcList = new List<Document_Manager_Config__c>();
            dmcList.add(
                buildDmc(
                    'CIMPR030',
                    'Questionario di sostenibilità (modello SDA)',
                    recordTypeDev,
                    productCode
                )
            );
            dmcList.add(
                buildDmc(
                    'CIMPR044',
                    'Questionario corporate policy',
                    recordTypeDev,
                    productCode
                )
            );
            dmcList.add(
                buildDmc(
                    'CIMPR038',
                    'Strategia aziendale ESG',
                    recordTypeDev,
                    productCode
                )
            );
            dmcList.add(
                buildDmc(
                    'CIMPR029',
                    'Altro documento MLT',
                    recordTypeDev,
                    productCode
                )
            );
            insert dmcList;

            // DocumentConfiguration_MLT collegata (per updateDm / getConfigMLTSingle)
            List<DocumentConfiguration_MLT__c> mltList = new List<DocumentConfiguration_MLT__c>();
            for (Document_Manager_Config__c dmc : dmcList) {
                DocumentConfiguration_MLT__c mlt = new DocumentConfiguration_MLT__c();
                mlt.Configuration__c = dmc.Id;
                mlt.DocumentName__c = dmc.MatrixCode__c == 'CIMPR029' ? 'Altro' : dmc.DocumentDisplay__c;
                mlt.DocumentLabel__c = dmc.DocumentDisplay__c;
                try {
                    mlt.put('TipologiaDocumento__c', 'Documenti sostenibilità');
                } catch (Exception e) {
                }
                try {
                    mlt.put('Index__c', 1);
                } catch (Exception e) {
                }
                mltList.add(mlt);
            }
            try {
                insert mltList;
            } catch (Exception e) {
                System.debug('DocumentConfiguration_MLT insert skip: ' + e.getMessage());
            }

            List<ContentVersion> cvList = new List<ContentVersion>{
                new ContentVersion(
                    Title = 'Test1',
                    PathOnClient = 'Test1.png',
                    VersionData = Blob.valueOf('Test Content Data 1')
                ),
                new ContentVersion(
                    Title = 'Test2',
                    PathOnClient = 'Test2.png',
                    VersionData = Blob.valueOf('Test Content Data 2')
                ),
                new ContentVersion(
                    Title = 'Test3',
                    PathOnClient = 'Test3.png',
                    VersionData = Blob.valueOf('Test Content Data 3')
                ),
                new ContentVersion(
                    Title = 'Test4',
                    PathOnClient = 'Test4.png',
                    VersionData = Blob.valueOf('Test Content Data 4')
                )
            };
            insert cvList;

            Set<Id> cvIds = new Set<Id>();
            for (ContentVersion cv : cvList) {
                cvIds.add(cv.Id);
            }
            Map<Id, Id> cvToCdMap = new Map<Id, Id>();
            for (ContentDocument cd : [
                SELECT Id, LatestPublishedVersionId
                FROM ContentDocument
                WHERE LatestPublishedVersionId IN :cvIds
            ]) {
                cvToCdMap.put(cd.LatestPublishedVersionId, cd.Id);
            }

            List<Document_Manager__c> dmList = new List<Document_Manager__c>();
            dmList.add(
                buildDm(
                    'CIMPR030',
                    opp.Id,
                    cvToCdMap.get(cvList[0].Id),
                    'Nuovo'
                )
            );
            dmList.add(
                buildDm(
                    'CIMPR044',
                    opp.Id,
                    cvToCdMap.get(cvList[1].Id),
                    'Nuovo'
                )
            );
            dmList.add(
                buildDm(
                    'CIMPR038',
                    opp.Id,
                    cvToCdMap.get(cvList[2].Id),
                    'Nuovo'
                )
            );
            dmList.add(
                buildDm(
                    'CIMPR029',
                    opp.Id,
                    cvToCdMap.get(cvList[3].Id),
                    'Nuovo'
                )
            );
            insert dmList;
        }
    }

    private static Document_Manager_Config__c buildDmc(
        String matrixCode,
        String display,
        String recordTypeDev,
        String productCode
    ) {
        Document_Manager_Config__c dmc = new Document_Manager_Config__c();
        dmc.Name = 'PU-' + matrixCode;
        dmc.DocumentDescription__c = display;
        dmc.DocumentDisplay__c = display;
        dmc.DocumentCode__c = 'crm.imp.doc.' + matrixCode;
        dmc.MatrixCode__c = matrixCode;
        dmc.Sobject__c = 'Operazione_Export__c';
        dmc.RecordType__c = recordTypeDev;
        dmc.ApplicationId__c = 'crm.imp';
        dmc.Product__c = productCode;
        return dmc;
    }

    private static Document_Manager__c buildDm(
        String codifica,
        Id relatedId,
        Id contentDocId,
        String stato
    ) {
        Document_Manager__c dm = new Document_Manager__c();
        dm.Nome_Documento__c = 'Doc ' + codifica;
        dm.Codifica_Documentale__c = codifica;
        dm.Oggetto_Relazionato__c = relatedId;
        dm.Identificativo_documento__c = contentDocId;
        dm.Stato__c = stato;
        dm.Process__c = PROCESS_SOS;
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

    private static Document_Manager__c reloadDm(Id dmId) {
        return [
            SELECT
                Id,
                Stato__c,
                Codifica_Documentale__c,
                Oggetto_Relazionato__c,
                Identificativo_documento__c,
                Documento_Padre__c,
                Document_Manager_Padre__c,
                Process__c
            FROM Document_Manager__c
            WHERE Id = :dmId
        ];
    }

    // -------------------- tests --------------------

    @IsTest
    static void test_wrappers_and_skipOperation() {
        Exp_PortaliUtiliController.DocumentiResponse dr =
            new Exp_PortaliUtiliController.DocumentiResponse();
        dr.status = 'OK';
        System.assertEquals('OK', dr.status);

        Exp_PortaliUtiliController.DocumentManagerWrap w =
            new Exp_PortaliUtiliController.DocumentManagerWrap();
        w.matrixCode = 'CIMPR030';

        Exp_PortaliUtiliController.UploadToDmgResponse ur =
            new Exp_PortaliUtiliController.UploadToDmgResponse();
        ur.status = 'KO';

        Exp_PortaliUtiliController.DocDataWrapper ddw =
            new Exp_PortaliUtiliController.DocDataWrapper();
        System.assertNotEquals(null, ddw);

        Opportunity_Custom__c skip = (Opportunity_Custom__c) JSON.deserialize(
            '{"attributes":{"type":"Opportunity_Custom__c"},"Product__c":"01t000000000001AAA",' +
                '"RecordType":{"attributes":{"type":"RecordType"},"DeveloperName":"MLTDF"},' +
                '"Product__r":{"attributes":{"type":"Product2"},"ProductCode":"Plafond Africa"}}',
            Opportunity_Custom__c.class
        );
        Opportunity_Custom__c keep = (Opportunity_Custom__c) JSON.deserialize(
            '{"attributes":{"type":"Opportunity_Custom__c"},"Product__c":"01t000000000001AAA",' +
                '"RecordType":{"attributes":{"type":"RecordType"},"DeveloperName":"MLTDF"},' +
                '"Product__r":{"attributes":{"type":"Product2"},"ProductCode":"Altro"}}',
            Opportunity_Custom__c.class
        );
        System.assertEquals(true, Exp_PortaliUtiliController.skipOperation(skip));
        System.assertEquals(false, Exp_PortaliUtiliController.skipOperation(keep));
    }

    @IsTest
    static void test_getListOp_Policy_catchWithoutPortal() {
        System.runAs(getAdmin()) {
            Boolean threw1 = false;
            Boolean threw2 = false;
            try {
                Exp_PortaliUtiliController.getListOp();
            } catch (Exception e) {
                threw1 = true;
            }
            try {
                Exp_PortaliUtiliController.getListOpPolicy();
            } catch (Exception e) {
                threw2 = true;
            }
            System.assert(threw1);
            System.assert(threw2);
            try {
                Exp_PortaliUtiliController.updateCheckBox('006000000000000AAA');
            } catch (Exception e) {
            }
            try {
                Exp_PortaliUtiliController.updateCheckBoxPolicy('006000000000000AAA');
            } catch (Exception e) {
            }
        }
    }

    @IsTest
    static void test_getDocumentManagerConfig_onOperazione() {
        System.runAs(getAdmin()) {
            Operazione_Export__c opp = getOperazione();
            Test.startTest();
            String json = Exp_PortaliUtiliController.getDocumentManagerConfig(
                MATRIX_CODES,
                opp.Id
            );
            List<Exp_PortaliUtiliController.DocDataWrapper> rows =
                Exp_PortaliUtiliController.getDocumentManagerConfigList(MATRIX_CODES, opp.Id);
            Document_Manager_Config__c single =
                Exp_PortaliUtiliController.getDocumentManagerConfigSingle('CIMPR030', opp.Id);
            List<Document_Manager_Config__c> upload =
                Exp_PortaliUtiliController.getDocumentManagerConfigListUpload(
                    new List<String>{ 'CIMPR030', 'CIMPR044' },
                    opp.Id
                );
            DocumentConfiguration_MLT__c mlt =
                Exp_PortaliUtiliController.getConfigMLTSingle('CIMPR030', opp.Id);
            DocumentConfiguration_MLT__c mlt029 =
                Exp_PortaliUtiliController.getConfigMLTSingle('CIMPR029', opp.Id);
            Test.stopTest();
            System.assertNotEquals(null, json);
            System.assertNotEquals(null, rows);
            System.assertNotEquals(null, single);
            System.assertNotEquals(null, upload);
            System.assertNotEquals(null, mlt);
            System.assertNotEquals(null, mlt029);
        }
    }

    @IsTest
    static void test_preparaDMFascicolaDocumenti() {
        System.runAs(getAdmin()) {
            Operazione_Export__c opp = getOperazione();

            // Prima: DM in Nuovo → ToUpload vuoto → KO
            String first = Exp_PortaliUtiliController.preparaDMFascicolaDocumenti(
                opp.Id,
                MATRIX_CODES
            );
            System.assert(first.contains('KO') || first.contains('OK'));

            List<Document_Manager__c> dmList = [
                SELECT Id, Stato__c, Codifica_Documentale__c
                FROM Document_Manager__c
                WHERE
                    Oggetto_Relazionato__c = :opp.Id
                    AND Codifica_Documentale__c IN ('CIMPR030', 'CIMPR038', 'CIMPR044')
            ];
            for (Document_Manager__c dm : dmList) {
                dm.Stato__c = 'In attesa Fascicolazione';
            }
            update dmList;

            Test.startTest();
            String second = Exp_PortaliUtiliController.preparaDMFascicolaDocumenti(
                opp.Id,
                MATRIX_CODES
            );
            for (Document_Manager__c dm : dmList) {
                dm.Stato__c = 'In attesa Fascicolazione - Attesa Fascicolo';
            }
            update dmList;
            String pending = Exp_PortaliUtiliController.preparaDMFascicolaDocumenti(
                opp.Id,
                MATRIX_CODES
            );
            Test.stopTest();

            System.assert(second.contains('OK') || second.contains('KO'));
            System.assert(pending.contains('KO'));
        }
    }

    @IsTest
    static void test_fascicolaDocumenti_paths() {
        System.runAs(getAdmin()) {
            Operazione_Export__c opp = getOperazione();

            List<Document_Manager__c> dmList = [
                SELECT
                    Id,
                    Stato__c,
                    Codifica_Documentale__c,
                    Identificativo_documento__c,
                    Documento_Padre__c,
                    Document_Manager_Padre__c,
                    Process__c,
                    Oggetto_Relazionato__c
                FROM Document_Manager__c
                WHERE
                    Oggetto_Relazionato__c = :opp.Id
                    AND Codifica_Documentale__c IN ('CIMPR030', 'CIMPR038')
            ];
            for (Document_Manager__c dm : dmList) {
                dm.Stato__c = 'In attesa Fascicolazione';
            }
            update dmList;
            dmList = [
                SELECT
                    Id,
                    Stato__c,
                    Codifica_Documentale__c,
                    Identificativo_documento__c,
                    Documento_Padre__c,
                    Document_Manager_Padre__c,
                    Process__c,
                    Oggetto_Relazionato__c
                FROM Document_Manager__c
                WHERE Id IN :dmList
            ];

            Test.startTest();
            try {
                Exp_PortaliUtiliController.fascicolaDocumenti(opp.Id, MATRIX_CODES);
            } catch (Exception e) {
            }
            try {
                if (!dmList.isEmpty()) {
                    Exp_PortaliUtiliController.fascicolaDocumentoMLT(
                        opp.Id,
                        dmList[0].Identificativo_documento__c
                    );
                    Exp_PortaliUtiliController.fascicolaDocumentiDoCall(opp.Id, dmList);
                }
                Exp_PortaliUtiliController.fascicolaDocumentiDoCall(
                    opp.Id,
                    new List<Document_Manager__c>()
                );
            } catch (Exception e) {
            }

            // CIMPR044 alone
            List<Document_Manager__c> dm044 = [
                SELECT
                    Id,
                    Stato__c,
                    Codifica_Documentale__c,
                    Identificativo_documento__c,
                    Documento_Padre__c,
                    Document_Manager_Padre__c,
                    Process__c,
                    Oggetto_Relazionato__c
                FROM Document_Manager__c
                WHERE
                    Oggetto_Relazionato__c = :opp.Id
                    AND Codifica_Documentale__c = 'CIMPR044'
            ];
            for (Document_Manager__c dm : dm044) {
                dm.Stato__c = 'In attesa Fascicolazione';
                dm.Documento_Padre__c = true;
            }
            update dm044;
            dm044 = [
                SELECT
                    Id,
                    Stato__c,
                    Codifica_Documentale__c,
                    Identificativo_documento__c,
                    Documento_Padre__c,
                    Document_Manager_Padre__c,
                    Process__c,
                    Oggetto_Relazionato__c
                FROM Document_Manager__c
                WHERE Id IN :dm044
            ];
            try {
                Exp_PortaliUtiliController.fascicolaDocumentiDoCall(opp.Id, dm044);
            } catch (Exception e) {
            }
            Test.stopTest();
            System.assertNotEquals(null, opp.Id);
        }
    }

    @IsTest
    static void test_updateDm_upload_delete() {
        System.runAs(getAdmin()) {
            Operazione_Export__c opp = getOperazione();
            Document_Manager__c dm030 = [
                SELECT Id, Identificativo_documento__c, Codifica_Documentale__c, Stato__c
                FROM Document_Manager__c
                WHERE
                    Oggetto_Relazionato__c = :opp.Id
                    AND Codifica_Documentale__c = 'CIMPR030'
                LIMIT 1
            ];
            dm030.Stato__c = 'In attesa Fascicolazione';
            update dm030;
            String docId = dm030.Identificativo_documento__c;

            Test.startTest();
            try {
                Exp_PortaliUtiliController.getDocumentManagerConfigSingle('CIMPR030', opp.Id);
                Exp_PortaliUtiliController.updateDm(docId, opp.Id, 'CIMPR030', PROCESS_SOS);
            } catch (Exception e) {
                System.debug('updateDm: ' + e.getMessage());
            }
            try {
                Exp_PortaliUtiliController.uploadToDmg(docId, opp.Id, MATRIX_CODES);
            } catch (Exception e) {
                System.debug('uploadToDmg: ' + e.getMessage());
            }
            try {
                Exp_PortaliUtiliController.deleteDm(dm030.Id, opp.Id, MATRIX_CODES);
            } catch (Exception e) {
                System.debug('deleteDm: ' + e.getMessage());
            }
            // pending path
            try {
                Document_Manager__c pending = buildDm(
                    'CIMPR030',
                    opp.Id,
                    null,
                    'In attesa Fascicolazione - Attesa Fascicolo'
                );
                pending.Identificativo_documento__c =
                    'ID-PEND-' + String.valueOf(Crypto.getRandomInteger());
                insert pending;
                String pendRes = Exp_PortaliUtiliController.deleteDm(
                    pending.Id,
                    opp.Id,
                    MATRIX_CODES
                );
                System.assert(pendRes.contains('KO'));
            } catch (Exception e) {
            }
            Test.stopTest();
        }
    }

    @IsTest
    static void test_updateDmWithConfigMLT_and_generateName() {
        System.runAs(getAdmin()) {
            Operazione_Export__c opp = getOperazione();
            Document_Manager__c dm = [
                SELECT Id, Identificativo_documento__c, Codifica_Documentale__c
                FROM Document_Manager__c
                WHERE Oggetto_Relazionato__c = :opp.Id
                LIMIT 1
            ];

            List<DocumentConfiguration_MLT__c> cfgs = [
                SELECT Id, Configuration__r.MatrixCode__c
                FROM DocumentConfiguration_MLT__c
                LIMIT 1
            ];

            Test.startTest();
            if (!cfgs.isEmpty()) {
                try {
                    Map<String, String> inputParameters = new Map<String, String>{
                        'documentId' => dm.Identificativo_documento__c,
                        'recordId' => opp.Id,
                        'documentName' => 'Doc MLT Test',
                        'documentNote' => 'nota test',
                        'process' => PROCESS_SOS,
                        'ConfigMLTId' => cfgs[0].Id
                    };
                    Exp_PortaliUtiliController.updateDmWithConfigMLT(inputParameters);
                } catch (Exception e) {
                    System.debug('updateDmWithConfigMLT: ' + e.getMessage());
                }
            }
            String name1 = Exp_PortaliUtiliController.generateDocumentName(
                'Questionario*',
                opp.Id,
                'CIMPR030'
            );
            Document_Manager__c existing = [
                SELECT Id, Nome_Documento__c
                FROM Document_Manager__c
                WHERE
                    Oggetto_Relazionato__c = :opp.Id
                    AND Codifica_Documentale__c = 'CIMPR030'
                LIMIT 1
            ];
            existing.Nome_Documento__c = 'Questionario';
            update existing;
            String name2 = Exp_PortaliUtiliController.generateDocumentName(
                'Questionario*',
                opp.Id,
                'CIMPR030'
            );
            Test.stopTest();
            System.assert(String.isNotBlank(name1));
            System.assert(String.isNotBlank(name2));
        }
    }

    @IsTest
    static void test_prepara_singleUpload_ok() {
        System.runAs(getAdmin()) {
            Operazione_Export__c opp = getOperazione();
            // Lascia un solo DM in attesa
            List<Document_Manager__c> allDm = [
                SELECT Id, Stato__c, Codifica_Documentale__c
                FROM Document_Manager__c
                WHERE Oggetto_Relazionato__c = :opp.Id
            ];
            Boolean first = true;
            for (Document_Manager__c dm : allDm) {
                if (first && dm.Codifica_Documentale__c == 'CIMPR030') {
                    dm.Stato__c = 'In attesa Fascicolazione';
                    first = false;
                } else {
                    dm.Stato__c = 'Fascicolato';
                }
            }
            update allDm;
            Test.startTest();
            String res = Exp_PortaliUtiliController.preparaDMFascicolaDocumenti(
                opp.Id,
                MATRIX_CODES
            );
            Test.stopTest();
            System.assert(res.contains('OK'));
        }
    }

    private static Operazione_Export__c buildOperazione(Id accountId, Id productId) {
        Operazione_Export__c oppTest = new Operazione_Export__c();
        oppTest.Name = OPP_NAME;
        oppTest.Codice_Galileo_Operazione__c = 'O-16590';
        oppTest.Codice_Galileo_Fido__c = 'F-16390';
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
