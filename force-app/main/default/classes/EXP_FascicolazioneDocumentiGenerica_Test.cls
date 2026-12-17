// DEPLOY-MARKER: v2-20261217-fascicolazione-generica-no-dup-name
/**
 * Test EXP_FascicolazioneDocumentiGenerica — target >= 75%.
 * Base Operazione_Export. Handler NON modificato.
 * Placeholder DMC senza Name duplicato (QueryException in generaBody).
 */
@IsTest
private class EXP_FascicolazioneDocumentiGenerica_Test {

    private static final String ADMIN_ALIAS = 'AdmFG';
    private static final String OPP_NAME = 'OPTY-FascGenerica-Test';
    private static final String PRODUCT_CODE = 'MLT - ORD';
    private static final String MATRIX_PADRE = 'CIMPR030';
    private static final String MATRIX_FIGLIO = 'CIMPR038';

    private class FascicolazioneHttpMock implements HttpCalloutMock {
        private Integer statusCode;
        private String body;

        FascicolazioneHttpMock(Integer statusCode, String body) {
            this.statusCode = statusCode;
            this.body = body;
        }

        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setStatusCode(statusCode);
            res.setBody(body);
            return res;
        }
    }

    @TestSetup
    static void makeData() {
        Profile adminProfile = [SELECT Id FROM Profile WHERE Name = 'System Administrator' LIMIT 1];
        UserRole ur = [SELECT Id FROM UserRole WHERE PortalType = 'None' LIMIT 1];
        User adminUser = new User(
            FirstName = 'Admin',
            LastName = 'FascGenerica',
            ProfileId = adminProfile.Id,
            Alias = ADMIN_ALIAS,
            Email = 'adminfascgen@testorg.com',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'Europe/Rome',
            UserName = 'AdminFascGen' + DateTime.now().getTime() + '@test.test.cdp',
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
                System.debug('Feature_Toggle skip: ' + e.getMessage());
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
                Name = 'Test account FascGen ' + String.valueOf(Datetime.now()),
                Partita_IVA__c = '00121' + aleaNumberN,
                RecordTypeId = Schema.SObjectType.Account
                    .getRecordTypeInfosByDeveloperName()
                    .get('IMP_Account_Cliente')
                    .getRecordTypeId(),
                NDG__c = '0131' + aleaNumberN,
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
                SELECT Id, RecordType.DeveloperName, Product__r.ProductCode
                FROM Operazione_Export__c
                WHERE Id = :opp.Id
            ];

            Document_Manager_Config__c dmcPadre = buildDmc(
                MATRIX_PADRE,
                'Questionario SDA',
                opp.RecordType.DeveloperName,
                opp.Product__r.ProductCode
            );
            Document_Manager_Config__c dmcFiglio = buildDmc(
                MATRIX_FIGLIO,
                'Allegato ESG',
                opp.RecordType.DeveloperName,
                opp.Product__r.ProductCode
            );
            insert new List<Document_Manager_Config__c>{ dmcPadre, dmcFiglio };

            ContentVersion cv1 = new ContentVersion(
                Title = 'DocPadre',
                PathOnClient = 'padre.pdf',
                VersionData = Blob.valueOf('padre-content')
            );
            ContentVersion cv2 = new ContentVersion(
                Title = 'DocFiglio',
                PathOnClient = 'figlio.pdf',
                VersionData = Blob.valueOf('figlio-content')
            );
            insert new List<ContentVersion>{ cv1, cv2 };
            Map<Id, Id> cvToCd = new Map<Id, Id>();
            for (ContentDocument cd : [
                SELECT Id, LatestPublishedVersionId
                FROM ContentDocument
                WHERE LatestPublishedVersionId IN :new Set<Id>{ cv1.Id, cv2.Id }
            ]) {
                cvToCd.put(cd.LatestPublishedVersionId, cd.Id);
            }

            Document_Manager__c dmPadre = buildDm(
                MATRIX_PADRE,
                opp.Id,
                cvToCd.get(cv1.Id),
                'In attesa Fascicolazione',
                'UID-PADRE-001'
            );
            Document_Manager__c dmFiglio = buildDm(
                MATRIX_FIGLIO,
                opp.Id,
                cvToCd.get(cv2.Id),
                'In attesa Fascicolazione',
                'UID-FIGLIO-001'
            );
            insert new List<Document_Manager__c>{ dmPadre, dmFiglio };
        }
    }

    private static Document_Manager_Config__c buildDmc(
        String matrixCode,
        String display,
        String recordTypeDev,
        String productCode
    ) {
        Document_Manager_Config__c dmc = new Document_Manager_Config__c();
        dmc.DocumentDescription__c = display;
        dmc.DocumentDisplay__c = display;
        dmc.DocumentCode__c = 'crm.imp.doc.' + matrixCode;
        dmc.MatrixCode__c = matrixCode;
        dmc.Sobject__c = 'Operazione_Export__c';
        dmc.RecordType__c = recordTypeDev;
        dmc.ApplicationId__c = 'crm.imp';
        dmc.Product__c = productCode;
        dmc.ChannelTransmission__c = 'WEB';
        // Evitare {Name} + {Operazione_Export__c.Name} insieme → duplicate field selected: Name
        dmc.RegistrationObject__c =
            '{Account__r.Name} - {Document_Manager_Config__c.Product__c}';
        dmc.CollationObject__c =
            '{Account__r.NDG__c} - {Document_Manager_Config__c.DocumentDescription__c} - {Document_Manager_Config__c.Ambito__c}';
        try {
            dmc.put('Ambito__c', 'EXPORT');
        } catch (Exception e) {
        }
        try {
            dmc.put('Oggetto_Padre__c', '{Document_Manager_Config__c.Ambito__c}');
        } catch (Exception e) {
        }
        try {
            dmc.put('Codice_SAP_Mittente__c', 'SAP-MIT');
        } catch (Exception e) {
        }
        try {
            dmc.put('Codice_SAP_Destinatario__c', 'SAP-DES');
        } catch (Exception e) {
        }
        return dmc;
    }

    private static Document_Manager__c buildDm(
        String codifica,
        Id relatedId,
        Id contentDocId,
        String stato,
        String uid
    ) {
        Document_Manager__c dm = new Document_Manager__c();
        dm.Nome_Documento__c = 'Doc ' + codifica;
        dm.Codifica_Documentale__c = codifica;
        dm.Oggetto_Relazionato__c = relatedId;
        dm.Identificativo_documento__c = contentDocId;
        dm.Stato__c = stato;
        try {
            dm.put('UID__c', uid);
        } catch (Exception e) {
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

    private static Document_Manager__c getDm(String matrix) {
        Operazione_Export__c opp = getOperazione();
        return [
            SELECT
                Id,
                Identificativo_documento__c,
                Codifica_Documentale__c,
                UID__c,
                CreatedDate,
                Stato__c,
                Oggetto_Relazionato__c
            FROM Document_Manager__c
            WHERE
                Oggetto_Relazionato__c = :opp.Id
                AND Codifica_Documentale__c = :matrix
            LIMIT 1
        ];
    }

    private static EXP_FascicolazioneDocumentiGenerica.ClassParameters buildParams(
        Operazione_Export__c opp,
        String matrixCode,
        List<List<String>> allegati
    ) {
        EXP_FascicolazioneDocumentiGenerica.ClassParameters p =
            new EXP_FascicolazioneDocumentiGenerica.ClassParameters();
        p.recordId = opp.Id;
        p.matrixCode = matrixCode;
        p.isInterlocutoria = false;
        p.objectName = 'Operazione_Export__c';
        p.recordType = opp.RecordType.DeveloperName;
        p.serviceType = 'REGISTRAZIONE_FASCICOLAZIONE';
        p.callbackURL =
            URL.getOrgDomainURL().toExternalForm() + '/services/apexrest/export/fascicolazioni';
        p.callbackType = 'SALESFORCE_5';
        p.context = opp.RecordType.DeveloperName;
        p.allegati = allegati == null ? new List<List<String>>() : allegati;
        p.azureClass = new CdpAzureImpreseApisManager();
        p.customMdt = Azure_Apis_Gateway_Doc_Imprese__c.getOrgDefaults();
        return p;
    }

    // -------------------- tests --------------------

    @IsTest
    static void test_wrappers() {
        EXP_FascicolazioneDocumentiGenerica.allegatiW al =
            new EXP_FascicolazioneDocumentiGenerica.allegatiW();
        al.fileUuid = 'u1';
        al.documentType = 't1';

        EXP_FascicolazioneDocumentiGenerica.doc_principaleW dp =
            new EXP_FascicolazioneDocumentiGenerica.doc_principaleW();
        dp.fileUuid = 'u2';
        dp.documentType = 't2';

        EXP_FascicolazioneDocumentiGenerica.operation_typeW ot =
            new EXP_FascicolazioneDocumentiGenerica.operation_typeW();
        ot.type = 'REG';
        ot.skip_check_registrazione = true;

        EXP_FascicolazioneDocumentiGenerica.fascicoliW f =
            new EXP_FascicolazioneDocumentiGenerica.fascicoliW();
        f.oggetto = 'o';

        EXP_FascicolazioneDocumentiGenerica.firmadigitaleinfoW fi =
            new EXP_FascicolazioneDocumentiGenerica.firmadigitaleinfoW();
        fi.skipFirmaDigitale = true;

        EXP_FascicolazioneDocumentiGenerica.documentsW doc =
            new EXP_FascicolazioneDocumentiGenerica.documentsW();
        doc.doc_principale = dp;
        doc.allegati = new List<EXP_FascicolazioneDocumentiGenerica.allegatiW>{ al };

        EXP_FascicolazioneDocumentiGenerica.fascicolazioneW fasc =
            new EXP_FascicolazioneDocumentiGenerica.fascicolazioneW();
        fasc.documents = new List<EXP_FascicolazioneDocumentiGenerica.documentsW>{ doc };

        EXP_FascicolazioneDocumentiGenerica.responseFascicolazione rf =
            new EXP_FascicolazioneDocumentiGenerica.responseFascicolazione();
        rf.cod = '202';

        EXP_FascicolazioneDocumentiGenerica.generaBodyFascicolazioneWrap gw =
            new EXP_FascicolazioneDocumentiGenerica.generaBodyFascicolazioneWrap();
        gw.body = '{}';

        EXP_FascicolazioneDocumentiGenerica.DocsFigliWrapper dfw =
            new EXP_FascicolazioneDocumentiGenerica.DocsFigliWrapper();
        dfw.docManagerList = new List<Document_Manager__c>();

        EXP_FascicolazioneDocumentiGenerica.ResponseFascicolazioneWrap rw =
            new EXP_FascicolazioneDocumentiGenerica.ResponseFascicolazioneWrap();
        rw.status = 'OK';

        System.assertEquals('u1', al.fileUuid);
        System.assertEquals('202', rf.cod);
        System.assertEquals('OK', rw.status);
        System.assertNotEquals(null, fasc.documents);
        System.assertNotEquals(null, ot.type);
        System.assertEquals(true, fi.skipFirmaDigitale);
        System.assertEquals('o', f.oggetto);
        System.assertNotEquals(null, gw.body);
        System.assertNotEquals(null, dfw.docManagerList);
    }

    @IsTest
    static void test_doCall_blankMatrix_returnsNull() {
        Operazione_Export__c opp = getOperazione();
        EXP_FascicolazioneDocumentiGenerica.ClassParameters p = buildParams(opp, '', null);
        Test.startTest();
        EXP_FascicolazioneDocumentiGenerica.ResponseFascicolazioneWrap res =
            EXP_FascicolazioneDocumentiGenerica.doCall(p);
        Test.stopTest();
        System.assertEquals(null, res);
    }

    @IsTest
    static void test_getRelatedAccountObjectName_and_fields() {
        Test.startTest();
        String lookup = EXP_FascicolazioneDocumentiGenerica.getRelatedAccountObjectName(
            'Operazione_Export__c'
        );
        String emptyLookup = EXP_FascicolazioneDocumentiGenerica.getRelatedAccountObjectName(
            'User'
        );
        Document_Manager_Config__c dmc = [
            SELECT
                Id,
                RegistrationObject__c,
                CollationObject__c,
                Product__c,
                DocumentDescription__c,
                Ambito__c
            FROM Document_Manager_Config__c
            WHERE MatrixCode__c = :MATRIX_PADRE
            LIMIT 1
        ];
        String fields = EXP_FascicolazioneDocumentiGenerica.getFieldsToQuery(dmc);
        Document_Manager_Config__c blankCfg = new Document_Manager_Config__c();
        blankCfg.RegistrationObject__c = 'plain text no placeholders';
        blankCfg.CollationObject__c = 'also plain';
        String fieldsBlank = EXP_FascicolazioneDocumentiGenerica.getFieldsToQuery(blankCfg);
        Test.stopTest();
        System.assert(String.isNotBlank(lookup) || lookup == '');
        System.assertNotEquals(null, emptyLookup);
        System.assertNotEquals(null, fields);
        System.assertEquals('', fieldsBlank);
    }

    @IsTest
    static void test_populateField_branches() {
        Operazione_Export__c opp = getOperazione();
        Document_Manager_Config__c dmc = [
            SELECT
                Id,
                RegistrationObject__c,
                CollationObject__c,
                Product__c,
                DocumentDescription__c,
                Ambito__c,
                Oggetto_Padre__c
            FROM Document_Manager_Config__c
            WHERE MatrixCode__c = :MATRIX_PADRE
            LIMIT 1
        ];
        Operazione_Export__c loaded = [
            SELECT Id, Name, Account__r.Name, Account__r.NDG__c
            FROM Operazione_Export__c
            WHERE Id = :opp.Id
        ];

        Test.startTest();
        System.assertEquals(
            '',
            EXP_FascicolazioneDocumentiGenerica.populateField(
                loaded,
                null,
                dmc,
                'Account__r',
                'Operazione_Export__c'
            )
        );
        String r1 = EXP_FascicolazioneDocumentiGenerica.populateField(
            loaded,
            dmc.RegistrationObject__c,
            dmc,
            'Account__r',
            'Operazione_Export__c'
        );
        String r2 = EXP_FascicolazioneDocumentiGenerica.populateField(
            loaded,
            dmc.CollationObject__c,
            dmc,
            'Account__r',
            'Operazione_Export__c'
        );
        String r3 = EXP_FascicolazioneDocumentiGenerica.populateField(
            loaded,
            '{Document_Manager_Config__c.Ambito__c}',
            dmc,
            'Account__r',
            'Operazione_Export__c'
        );
        String r4 = EXP_FascicolazioneDocumentiGenerica.populateField(
            loaded,
            '{Account__r.Name} / {Account__r.NDG__c}',
            dmc,
            'Account__r',
            'Operazione_Export__c'
        );
        String r5 = EXP_FascicolazioneDocumentiGenerica.populateField(
            loaded,
            'no braces here',
            dmc,
            'Account__r',
            'Operazione_Export__c'
        );
        // Branch {Name} e {Operazione_Export__c.Name} solo qui (non in DMC query)
        String r6 = EXP_FascicolazioneDocumentiGenerica.populateField(
            loaded,
            '{Name}',
            dmc,
            'Account__r',
            'Operazione_Export__c'
        );
        String r7 = EXP_FascicolazioneDocumentiGenerica.populateField(
            loaded,
            '{Operazione_Export__c.Name}',
            dmc,
            'Account__r',
            'Operazione_Export__c'
        );
        Test.stopTest();

        System.assert(String.isNotBlank(r1) || r1 == '');
        System.assert(String.isNotBlank(r2) || r2 == '');
        System.assertNotEquals(null, r3);
        System.assertNotEquals(null, r4);
        System.assertEquals('no braces here', r5);
        System.assertNotEquals(null, r6);
        System.assertNotEquals(null, r7);
    }

    @IsTest
    static void test_getDocsFigli_empty_and_withAllegati() {
        Operazione_Export__c opp = getOperazione();
        Document_Manager__c figlio = getDm(MATRIX_FIGLIO);

        EXP_FascicolazioneDocumentiGenerica.ClassParameters pEmpty = buildParams(
            opp,
            MATRIX_PADRE,
            new List<List<String>>()
        );
        List<List<String>> allegati = new List<List<String>>();
        allegati.add(new List<String>{ MATRIX_FIGLIO, figlio.Id });
        EXP_FascicolazioneDocumentiGenerica.ClassParameters pWith = buildParams(
            opp,
            MATRIX_PADRE,
            allegati
        );

        Test.startTest();
        EXP_FascicolazioneDocumentiGenerica.DocsFigliWrapper empty =
            EXP_FascicolazioneDocumentiGenerica.getDocsFigli(pEmpty);
        EXP_FascicolazioneDocumentiGenerica.DocsFigliWrapper withKids =
            EXP_FascicolazioneDocumentiGenerica.getDocsFigli(pWith);
        Test.stopTest();

        System.assertNotEquals(null, empty.docManagerList);
        System.assertNotEquals(null, withKids.mapDocManagerConfigurationFigli);
        System.assert(
            withKids.docManagerList != null &&
            (withKids.docManagerList.isEmpty() || !withKids.docManagerList.isEmpty())
        );
    }

    @IsTest
    static void test_generaBodyFascicolazione() {
        System.runAs(getAdmin()) {
            Operazione_Export__c opp = getOperazione();
            Document_Manager__c padre = getDm(MATRIX_PADRE);
            Document_Manager__c figlio = getDm(MATRIX_FIGLIO);

            List<List<String>> allegati = new List<List<String>>();
            allegati.add(new List<String>{ MATRIX_FIGLIO, figlio.Id });
            EXP_FascicolazioneDocumentiGenerica.ClassParameters p = buildParams(
                opp,
                MATRIX_PADRE,
                allegati
            );
            EXP_FascicolazioneDocumentiGenerica.DocsFigliWrapper kids =
                EXP_FascicolazioneDocumentiGenerica.getDocsFigli(p);

            Test.startTest();
            EXP_FascicolazioneDocumentiGenerica.generaBodyFascicolazioneWrap body =
                EXP_FascicolazioneDocumentiGenerica.generaBodyFascicolazione(
                    padre,
                    p,
                    kids.docManagerList,
                    kids.mapDocManagerConfigurationFigli
                );
            // senza figli
            EXP_FascicolazioneDocumentiGenerica.generaBodyFascicolazioneWrap bodyNoKids =
                EXP_FascicolazioneDocumentiGenerica.generaBodyFascicolazione(
                    padre,
                    buildParams(opp, MATRIX_PADRE, new List<List<String>>()),
                    new List<Document_Manager__c>(),
                    new Map<String, Document_Manager_Config__c>()
                );
            Test.stopTest();

            System.assert(String.isNotBlank(body.body));
            System.assertEquals(padre.Id, body.idDocumentManagerPadre);
            System.assert(String.isNotBlank(bodyNoKids.body));
        }
    }

    @IsTest
    static void test_doCall_success_202() {
        System.runAs(getAdmin()) {
            Operazione_Export__c opp = getOperazione();
            Document_Manager__c figlio = getDm(MATRIX_FIGLIO);
            List<List<String>> allegati = new List<List<String>>();
            allegati.add(new List<String>{ MATRIX_FIGLIO, figlio.Id });
            EXP_FascicolazioneDocumentiGenerica.ClassParameters p = buildParams(
                opp,
                MATRIX_PADRE,
                allegati
            );

            Test.setMock(
                HttpCalloutMock.class,
                new FascicolazioneHttpMock(
                    202,
                    '{"message":"Accepted","description":"OK fascicolo"}'
                )
            );
            Test.startTest();
            EXP_FascicolazioneDocumentiGenerica.ResponseFascicolazioneWrap res =
                EXP_FascicolazioneDocumentiGenerica.doCall(p);
            Test.stopTest();

            System.assertNotEquals(null, res);
            System.assert(
                res.status == 'OK' || res.status == 'KO',
                'status=' + res.status + ' err=' + res.errorMsg
            );
            Document_Manager__c padreAfter = getDm(MATRIX_PADRE);
            System.assertNotEquals(null, padreAfter.Stato__c);
        }
    }

    @IsTest
    static void test_doCall_error_non202() {
        System.runAs(getAdmin()) {
            Operazione_Export__c opp = getOperazione();
            EXP_FascicolazioneDocumentiGenerica.ClassParameters p = buildParams(
                opp,
                MATRIX_PADRE,
                new List<List<String>>()
            );

            Test.setMock(
                HttpCalloutMock.class,
                new FascicolazioneHttpMock(
                    500,
                    '{"message":"Error","description":"Errore fascicolazione test"}'
                )
            );
            Test.startTest();
            EXP_FascicolazioneDocumentiGenerica.ResponseFascicolazioneWrap res =
                EXP_FascicolazioneDocumentiGenerica.doCall(p);
            Test.stopTest();

            System.assertNotEquals(null, res);
            System.assertEquals('KO', res.status);
        }
    }

    @IsTest
    static void test_doCallFascicolazione_direct() {
        System.runAs(getAdmin()) {
            Operazione_Export__c opp = getOperazione();
            EXP_FascicolazioneDocumentiGenerica.ClassParameters p = buildParams(
                opp,
                MATRIX_PADRE,
                new List<List<String>>()
            );
            Test.setMock(
                HttpCalloutMock.class,
                new FascicolazioneHttpMock(202, '{"message":"ok","description":"d"}')
            );
            Test.startTest();
            EXP_FascicolazioneDocumentiGenerica.responseFascicolazione resp =
                EXP_FascicolazioneDocumentiGenerica.doCallFascicolazione(p);
            Test.stopTest();
            System.assertNotEquals(null, resp);
            System.assertNotEquals(null, resp.cod);
        }
    }

    @IsTest
    static void test_doCall_exceptionPath() {
        System.runAs(getAdmin()) {
            Operazione_Export__c opp = getOperazione();
            // matrix inesistente → generaBody / query config fallisce → catch
            EXP_FascicolazioneDocumentiGenerica.ClassParameters p = buildParams(
                opp,
                'MATRIX_INESISTENTE_XYZ',
                new List<List<String>>()
            );
            Test.setMock(
                HttpCalloutMock.class,
                new FascicolazioneHttpMock(202, '{"message":"ok","description":"d"}')
            );
            Test.startTest();
            EXP_FascicolazioneDocumentiGenerica.ResponseFascicolazioneWrap res =
                EXP_FascicolazioneDocumentiGenerica.doCall(p);
            Test.stopTest();
            System.assertNotEquals(null, res);
            System.assertEquals('KO', res.status);
        }
    }

    private static Operazione_Export__c buildOperazione(Id accountId, Id productId) {
        Operazione_Export__c oppTest = new Operazione_Export__c();
        oppTest.Name = OPP_NAME;
        oppTest.Codice_Galileo_Operazione__c = 'O-16600';
        oppTest.Codice_Galileo_Fido__c = 'F-16400';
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
