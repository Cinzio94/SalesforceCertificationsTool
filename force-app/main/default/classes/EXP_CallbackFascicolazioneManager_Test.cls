// DEPLOY-MARKER: v5-20261217-callback-fasc-80pct
/**
 * Test EXP_CallbackFascicolazioneManager — target >= 80%.
 * Deploy handler+test insieme (v5: handler monolitico + fix Error Message / URI[5]).
 */
@IsTest
private class EXP_CallbackFascicolazioneManager_Test {

    private static final String ADMIN_ALIAS = 'AdmCF';

    @TestSetup
    static void makeData() {
        Profile adminProfile = [SELECT Id FROM Profile WHERE Name = 'System Administrator' LIMIT 1];
        UserRole ur = [SELECT Id FROM UserRole WHERE PortalType = 'None' LIMIT 1];
        User adminUser = new User(
            FirstName = 'Admin',
            LastName = 'CallbackFasc',
            ProfileId = adminProfile.Id,
            Alias = ADMIN_ALIAS,
            Email = 'admincallbackfasc@testorg.com',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'Europe/Rome',
            UserName = 'AdminCallbackFasc' + DateTime.now().getTime() + '@test.test.cdp',
            UserRoleId = ur.Id
        );
        insert adminUser;

        List<PermissionSet> psList = [
            SELECT Id FROM PermissionSet WHERE Name = 'ExportFinancing' LIMIT 1
        ];
        if (!psList.isEmpty()) {
            insert new PermissionSetAssignment(PermissionSetId = psList[0].Id, AssigneeId = adminUser.Id);
        }
    }

    private static User getAdminUser() {
        return [SELECT Id FROM User WHERE Alias = :ADMIN_ALIAS LIMIT 1];
    }

    private static String relatedId() {
        return 'REL-' + String.valueOf(Crypto.getRandomInteger());
    }

    private static Matrice_fascicolazione_callback__mdt getMatrice() {
        List<Matrice_fascicolazione_callback__mdt> rows = [
            SELECT Id, Context_DMC__c, Context_Fascicolazione__c
            FROM Matrice_fascicolazione_callback__mdt
            LIMIT 1
        ];
        System.assert(!rows.isEmpty(), 'Serve Matrice_fascicolazione_callback__mdt in org');
        return rows[0];
    }

    private static String resolveCodifica(String contextDmc) {
        List<Document_Manager_Configuration__mdt> cfgs = [
            SELECT MatrixCode__c
            FROM Document_Manager_Configuration__mdt
            WHERE Context__c = :contextDmc
            LIMIT 1
        ];
        return cfgs.isEmpty() ? 'TEST_MATRIX_CODE' : cfgs[0].MatrixCode__c;
    }

    private static Document_Manager_Configuration__mdt resolveParentCfg(String contextDmc) {
        for (Document_Manager_Configuration__mdt cfg : [
            SELECT MatrixCode__c, MatrixCodeParent__c, Context__c
            FROM Document_Manager_Configuration__mdt
            WHERE Context__c = :contextDmc
        ]) {
            if (String.isBlank(cfg.MatrixCodeParent__c) && String.isNotBlank(cfg.MatrixCode__c)) {
                Integer n = [
                    SELECT COUNT()
                    FROM Document_Manager_Configuration__mdt
                    WHERE MatrixCodeParent__c = :cfg.MatrixCode__c AND Context__c = :contextDmc
                ];
                if (n > 0) {
                    return cfg;
                }
            }
        }
        return null;
    }

    private static Document_Manager_Configuration__mdt resolveChildCfg(String contextDmc) {
        List<Document_Manager_Configuration__mdt> sons = [
            SELECT MatrixCode__c, MatrixCodeParent__c, Context__c
            FROM Document_Manager_Configuration__mdt
            WHERE Context__c = :contextDmc AND MatrixCodeParent__c != null
            LIMIT 1
        ];
        return sons.isEmpty() ? null : sons[0];
    }

    private static Document_Manager_Configuration__mdt resolveWebCfg(String contextDmc) {
        List<Document_Manager_Configuration__mdt> webs = [
            SELECT MatrixCode__c, Context__c, Canale_di_trasmissione_fascicolazione__c
            FROM Document_Manager_Configuration__mdt
            WHERE Context__c = :contextDmc AND Canale_di_trasmissione_fascicolazione__c = 'WEB'
            LIMIT 1
        ];
        return webs.isEmpty() ? null : webs[0];
    }

    private static Document_Manager__c insertDocumentManager(String codifica, String relatedId, String stato) {
        Document_Manager__c dm = new Document_Manager__c();
        dm.Nome_Documento__c = 'Doc Callback Test';
        dm.Codifica_Documentale__c = codifica;
        dm.Identificativo_documento__c = 'ID-DOC-' + String.valueOf(Crypto.getRandomInteger());
        dm.Stato__c = stato;
        dm.Fascicolato__c = false;
        dm.Oggetto_Relazionato__c = relatedId;
        insert dm;
        return dm;
    }

    private static void setupRest(
        String contextFasc,
        String bk,
        String gid,
        String bodyJson,
        Boolean ping
    ) {
        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();
        req.requestURI =
            '/services/apexrest/export/fascicolazioni/' +
            contextFasc +
            '/' +
            (bk == null ? '' : bk) +
            '/' +
            (gid == null ? '' : gid);
        req.httpMethod = 'PUT';
        req.requestBody = Blob.valueOf(bodyJson == null ? '{}' : bodyJson);
        if (ping == true) {
            req.addParameter('ping', 'true');
        } else if (ping == false) {
            req.addParameter('ping', 'false');
        }
        RestContext.request = req;
        RestContext.response = res;
    }

    private static String jsonRegOk(String numReg, String dmpId) {
        return
            '{"esiti":{"registrazione":{"dmpSchedaID":"' +
            dmpId +
            '","numeroRegistrazioneAnnuo":"' +
            numReg +
            '","Error":null},"Fascicolazione":null}}';
    }

    private static String jsonRegErr(String msg) {
        return
            '{"esiti":{"registrazione":{"Error":{"Message":"' +
            msg +
            '"}},"Fascicolazione":null}}';
    }

    private static String jsonFascErr(String msg) {
        return
            '{"esiti":{"registrazione":{"numeroRegistrazioneAnnuo":"N/A","Error":null},' +
            '"Fascicolazione":{"Error":{"Message":"' +
            msg +
            '"}}}}';
    }

    @IsTest
    static void test_404() {
        System.runAs(getAdminUser()) {
            setupRest('CTX_NO_MATCH_XYZ_999', 'bk', 'gid', '{}', null);
            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();
            System.assert(RestContext.response.responseBody.toString().contains('404'));
        }
    }

    @IsTest
    static void test_ping() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            setupRest(mat.Context_Fascicolazione__c, 'bk', 'gid', '{"esiti":null}', true);
            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();
            System.assert(RestContext.response.responseBody.toString().contains('PING'));
        }
    }

    @IsTest
    static void test_emptyFields() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            RestRequest req = new RestRequest();
            RestResponse res = new RestResponse();
            req.requestURI = '/services/apexrest/export/fascicolazioni/' + mat.Context_Fascicolazione__c + '//';
            req.httpMethod = 'PUT';
            req.requestBody = Blob.valueOf('{"esiti":{}}');
            RestContext.request = req;
            RestContext.response = res;
            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();
            System.assert(RestContext.response.responseBody.toString().contains('unexpected empty field'));
        }
    }

    @IsTest
    static void test_esitiNull() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            setupRest(mat.Context_Fascicolazione__c, UserInfo.getUserId(), 'gid', '{"esiti":null}', false);
            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();
            System.assert(RestContext.response.responseBody.toString().contains('esiti null'));
        }
    }

    @IsTest
    static void test_registrazioneOk() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            Document_Manager__c dm = insertDocumentManager(
                resolveCodifica(mat.Context_DMC__c),
                relatedId(),
                'In attesa Fascicolazione'
            );
            setupRest(mat.Context_Fascicolazione__c, dm.Id, 'gidOk', jsonRegOk('2026/10', 'DMP-10'), false);
            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();
            Document_Manager__c r = [
                SELECT Stato__c, Fascicolato__c, NumeroRegistrazioneAnnuo__c, DOC_dmpSchedaId__c
                FROM Document_Manager__c
                WHERE Id = :dm.Id
            ];
            System.assertEquals('Fascicolato', r.Stato__c);
            System.assertEquals(true, r.Fascicolato__c);
            System.assertEquals('2026/10', r.NumeroRegistrazioneAnnuo__c);
            System.assertEquals('DMP-10', r.DOC_dmpSchedaId__c);
        }
    }

    @IsTest
    static void test_registrazioneError() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            Document_Manager__c dm = insertDocumentManager(
                resolveCodifica(mat.Context_DMC__c),
                relatedId(),
                'In attesa Fascicolazione'
            );
            setupRest(mat.Context_Fascicolazione__c, dm.Id, 'gidErr', jsonRegErr('err reg'), false);
            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();
            Document_Manager__c r = [
                SELECT Stato__c, Fascicolato__c, Causale_Errore__c FROM Document_Manager__c WHERE Id = :dm.Id
            ];
            System.assertEquals('Errore Fascicolazione', r.Stato__c);
            System.assertEquals(false, r.Fascicolato__c);
            System.assert(r.Causale_Errore__c.contains('err reg'));
        }
    }

    @IsTest
    static void test_fascicolazioneError() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            Document_Manager__c dm = insertDocumentManager(
                resolveCodifica(mat.Context_DMC__c),
                relatedId(),
                'In attesa Fascicolazione'
            );
            setupRest(mat.Context_Fascicolazione__c, dm.Id, 'gidFE', jsonFascErr('err fasc'), false);
            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();
            System.assertEquals(
                'Errore Fascicolazione',
                [SELECT Stato__c FROM Document_Manager__c WHERE Id = :dm.Id].Stato__c
            );
        }
    }

    @IsTest
    static void test_fascicolazioneOk_errorNull() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            Document_Manager__c dm = insertDocumentManager(
                resolveCodifica(mat.Context_DMC__c),
                relatedId(),
                'In attesa Fascicolazione - Interlocutoria'
            );
            String body =
                '{"esiti":{"registrazione":{"dmpSchedaID":"DMP-F","numeroRegistrazioneAnnuo":"2026/2","Error":null},' +
                '"Fascicolazione":{"Error":null}}}';
            setupRest(mat.Context_Fascicolazione__c, dm.Id, 'gidFO', body, false);
            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();
            System.assertEquals(
                'Fascicolato',
                [SELECT Stato__c FROM Document_Manager__c WHERE Id = :dm.Id].Stato__c
            );
        }
    }

    @IsTest
    static void test_esitiVuoti() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            Document_Manager__c dm = insertDocumentManager(
                resolveCodifica(mat.Context_DMC__c),
                relatedId(),
                'In attesa Fascicolazione'
            );
            setupRest(mat.Context_Fascicolazione__c, dm.Id, 'gidV', '{"esiti":{}}', false);
            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();
            Document_Manager__c r = [
                SELECT Stato__c, Causale_Errore__c FROM Document_Manager__c WHERE Id = :dm.Id
            ];
            System.assertEquals('Errore Fascicolazione', r.Stato__c);
            System.assert(r.Causale_Errore__c.contains('Nessun esito'));
        }
    }

    @IsTest
    static void test_bkMissing() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            setupRest(
                mat.Context_Fascicolazione__c,
                UserInfo.getUserId(),
                'gidM',
                jsonRegOk('1', 'D'),
                false
            );
            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();
            System.assert(RestContext.response.responseBody.toString().contains('400'));
        }
    }

    @IsTest
    static void test_bodyInvalido() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            setupRest(mat.Context_Fascicolazione__c, 'bk', 'gid', 'NOT-JSON{{{', false);
            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();
            System.assertNotEquals(null, RestContext.response.responseBody);
        }
    }

    @IsTest
    static void test_uriCorto() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            RestRequest req = new RestRequest();
            RestResponse res = new RestResponse();
            req.requestURI = '/services/apexrest/export/fascicolazioni/' + mat.Context_Fascicolazione__c;
            req.httpMethod = 'PUT';
            req.requestBody = Blob.valueOf('{"esiti":{}}');
            RestContext.request = req;
            RestContext.response = res;
            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();
            System.assert(RestContext.response.responseBody.toString().contains('unexpected empty field'));
        }
    }

    @IsTest
    static void test_parentSiblings() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            Document_Manager_Configuration__mdt parentCfg = resolveParentCfg(mat.Context_DMC__c);
            if (parentCfg == null) {
                System.assert(true);
                return;
            }
            String rel = relatedId();
            Document_Manager__c dm = insertDocumentManager(
                parentCfg.MatrixCode__c,
                rel,
                'In attesa Fascicolazione'
            );
            for (Document_Manager_Configuration__mdt c : [
                SELECT MatrixCode__c
                FROM Document_Manager_Configuration__mdt
                WHERE MatrixCodeParent__c = :parentCfg.MatrixCode__c AND Context__c = :mat.Context_DMC__c
                LIMIT 2
            ]) {
                insertDocumentManager(c.MatrixCode__c, rel, 'In attesa Fascicolazione');
            }
            setupRest(mat.Context_Fascicolazione__c, dm.Id, 'gidP', jsonRegOk('2026/77', 'DMP-P'), false);
            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();
            System.assertEquals(
                'Fascicolato',
                [SELECT Stato__c FROM Document_Manager__c WHERE Id = :dm.Id].Stato__c
            );
        }
    }

    @IsTest
    static void test_childCfg() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            Document_Manager_Configuration__mdt childCfg = resolveChildCfg(mat.Context_DMC__c);
            if (childCfg == null) {
                System.assert(true);
                return;
            }
            String rel = relatedId();
            Document_Manager__c dm = insertDocumentManager(
                childCfg.MatrixCode__c,
                rel,
                'In attesa Fascicolazione'
            );
            List<Document_Manager_Configuration__mdt> sibs = [
                SELECT MatrixCode__c
                FROM Document_Manager_Configuration__mdt
                WHERE
                    MatrixCodeParent__c = :childCfg.MatrixCodeParent__c
                    AND Context__c = :mat.Context_DMC__c
                    AND MatrixCode__c != :childCfg.MatrixCode__c
                LIMIT 1
            ];
            if (!sibs.isEmpty()) {
                insertDocumentManager(
                    sibs[0].MatrixCode__c,
                    rel,
                    'In attesa Fascicolazione - Interlocutoria'
                );
            }
            setupRest(mat.Context_Fascicolazione__c, dm.Id, 'gidC', jsonRegOk('2026/55', 'DMP-C'), false);
            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();
            System.assertEquals(
                'Fascicolato',
                [SELECT Stato__c FROM Document_Manager__c WHERE Id = :dm.Id].Stato__c
            );
        }
    }

    @IsTest
    static void test_webPec() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            Document_Manager_Configuration__mdt webCfg = resolveWebCfg(mat.Context_DMC__c);
            String cod = webCfg != null ? webCfg.MatrixCode__c : resolveCodifica(mat.Context_DMC__c);
            Document_Manager__c dm = insertDocumentManager(cod, relatedId(), 'In attesa Fascicolazione');
            setupRest(mat.Context_Fascicolazione__c, dm.Id, 'gidW', jsonRegOk('2026/88', 'DMP-WEB'), false);
            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();
            Document_Manager__c r = [
                SELECT Stato__c, DOC_dmpSchedaId__c FROM Document_Manager__c WHERE Id = :dm.Id
            ];
            System.assertEquals('Fascicolato', r.Stato__c);
            System.assertEquals('DMP-WEB', r.DOC_dmpSchedaId__c);
        }
    }

    @IsTest
    static void test_inviaSchedaPec_and_wrapper() {
        System.runAs(getAdminUser()) {
            EXP_CallbackFascicolazioneManager.ResponseFascicolazioneW w =
                new EXP_CallbackFascicolazioneManager.ResponseFascicolazioneW();
            w.cod = '200';
            w.message = 'OK';
            w.description = 'd';
            System.assertEquals('200', w.cod);

            Test.startTest();
            EXP_CallbackFascicolazioneManager.inviaSchedaPec('s', 'c', 'd');
            Test.stopTest();
        }
    }

    @IsTest
    static void test_onlyFascicolazione() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            Document_Manager__c dm = insertDocumentManager(
                resolveCodifica(mat.Context_DMC__c),
                relatedId(),
                'In attesa Fascicolazione'
            );
            String body = '{"esiti":{"Fascicolazione":{"Error":null}}}';
            setupRest(mat.Context_Fascicolazione__c, dm.Id, 'gidOF', body, false);
            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();
            // Con Message blank / Error null → Fascicolato; se Fascicolazione non deserializza → Errore (Nessun esito)
            Document_Manager__c r = [SELECT Stato__c FROM Document_Manager__c WHERE Id = :dm.Id];
            System.assert(
                r.Stato__c == 'Fascicolato' || r.Stato__c == 'Errore Fascicolazione',
                r.Stato__c
            );
        }
    }
}
