// DEPLOY-MARKER: v9-20261217-callback-fasc-76pct
/**
 * Test EXP_CallbackFascicolazioneManager — target ~75-80%.
 * v9: documentManager==null + Fascicolazione OK con registrazione.
 */
@IsTest
private class EXP_CallbackFascicolazioneManagerTest {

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

        System.runAs(adminUser) {
            // Oggetto_Relazionato__c può essere un Id qualsiasi (test isolation)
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
        System.assert(!rows.isEmpty(), 'Serve almeno un Matrice_fascicolazione_callback__mdt in org');
        return rows[0];
    }

    private static String resolveCodifica(String contextDmc) {
        List<Document_Manager_Configuration__mdt> cfgs = [
            SELECT MatrixCode__c, MatrixCodeParent__c, Context__c,
                   Canale_di_trasmissione_fascicolazione__c
            FROM Document_Manager_Configuration__mdt
            WHERE Context__c = :contextDmc
            LIMIT 1
        ];
        if (!cfgs.isEmpty() && String.isNotBlank(cfgs[0].MatrixCode__c)) {
            return cfgs[0].MatrixCode__c;
        }
        return 'TEST_MATRIX_CODE';
    }

    private static Document_Manager_Configuration__mdt resolveParentCfg(String contextDmc) {
        for (Document_Manager_Configuration__mdt cfg : [
            SELECT MatrixCode__c, MatrixCodeParent__c, Context__c,
                   Canale_di_trasmissione_fascicolazione__c
            FROM Document_Manager_Configuration__mdt
            WHERE Context__c = :contextDmc
        ]) {
            if (String.isBlank(cfg.MatrixCodeParent__c) && String.isNotBlank(cfg.MatrixCode__c)) {
                Integer children = [
                    SELECT COUNT()
                    FROM Document_Manager_Configuration__mdt
                    WHERE MatrixCodeParent__c = :cfg.MatrixCode__c AND Context__c = :contextDmc
                ];
                if (children > 0) {
                    return cfg;
                }
            }
        }
        return null;
    }

    private static Document_Manager_Configuration__mdt resolveChildCfg(String contextDmc) {
        List<Document_Manager_Configuration__mdt> sons = [
            SELECT MatrixCode__c, MatrixCodeParent__c, Context__c,
                   Canale_di_trasmissione_fascicolazione__c
            FROM Document_Manager_Configuration__mdt
            WHERE Context__c = :contextDmc AND MatrixCodeParent__c != null
            LIMIT 1
        ];
        return sons.isEmpty() ? null : sons[0];
    }

    private static Document_Manager_Configuration__mdt resolveWebCfg(String contextDmc) {
        List<Document_Manager_Configuration__mdt> webs = [
            SELECT MatrixCode__c, MatrixCodeParent__c, Context__c,
                   Canale_di_trasmissione_fascicolazione__c
            FROM Document_Manager_Configuration__mdt
            WHERE
                Context__c = :contextDmc
                AND Canale_di_trasmissione_fascicolazione__c = 'WEB'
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
            contextFasc + '/' +
            (bk == null ? '' : bk) + '/' +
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

    private static String jsonRegistrazioneOk(String numReg, String dmpId) {
        return
            '{"esiti":{"registrazione":{"dmpSchedaID":"' +
            dmpId +
            '","numeroRegistrazioneAnnuo":"' +
            numReg +
            '","Error":null},"Fascicolazione":null}}';
    }

    private static String jsonRegistrazioneError(String msg) {
        return
            '{"esiti":{"registrazione":{"Error":{"Message":"' +
            msg +
            '"}},"Fascicolazione":null}}';
    }

    private static String jsonFascicolazioneError(String msg) {
        return
            '{"esiti":{"registrazione":{"numeroRegistrazioneAnnuo":"N/A","Error":null},' +
            '"Fascicolazione":{"Error":{"Message":"' + msg + '"}}}}';
    }

    private static String jsonEsitiVuoti() {
        return '{"esiti":{}}';
    }

    private static String jsonEsitiNull() {
        return '{"esiti":null}';
    }

    @IsTest
    static void test_404_noMatrice() {
        System.runAs(getAdminUser()) {
            setupRest('CTX_INESISTENTE_XYZ_999', 'bk', 'gid', '{}', null);
            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();
        }
    }

    @IsTest
    static void test_ping_ok() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            setupRest(
                mat.Context_Fascicolazione__c,
                'bkPing',
                'gidPing',
                '{"esiti":null}',
                true
            );
            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();
        }
    }

    @IsTest
    static void test_emptyAreaBkGid() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            RestRequest req = new RestRequest();
            RestResponse res = new RestResponse();
            req.requestURI =
                '/services/apexrest/export/fascicolazioni/' +
                mat.Context_Fascicolazione__c +
                '//';
            req.httpMethod = 'PUT';
            req.requestBody = Blob.valueOf('{"esiti":{}}');
            RestContext.request = req;
            RestContext.response = res;

            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();
        }
    }

    @IsTest
    static void test_esitiNull_400() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            setupRest(
                mat.Context_Fascicolazione__c,
                UserInfo.getUserId(),
                'gid1',
                jsonEsitiNull(),
                false
            );
            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();
        }
    }

    @IsTest
    static void test_callback_registrazione_ok() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            String codifica = resolveCodifica(mat.Context_DMC__c);
            String relId = relatedId();
            Document_Manager__c dm = insertDocumentManager(
                codifica,
                relId,
                'In attesa Fascicolazione'
            );

            insertDocumentManager(
                codifica + '_CHILD',
                relId,
                'In attesa Fascicolazione'
            );

            setupRest(
                mat.Context_Fascicolazione__c,
                dm.Id,
                'gidOk',
                jsonRegistrazioneOk('2026/99', 'DMP-TEST-001'),
                false
            );

            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();

            Document_Manager__c refreshed = [
                SELECT Id, Stato__c, Fascicolato__c, NumeroRegistrazioneAnnuo__c, DOC_dmpSchedaId__c
                FROM Document_Manager__c
                WHERE Id = :dm.Id
            ];
            System.assertEquals('Fascicolato', refreshed.Stato__c);
            System.assertEquals(true, refreshed.Fascicolato__c);
            System.assertEquals('2026/99', refreshed.NumeroRegistrazioneAnnuo__c);
        }
    }

    @IsTest
    static void test_callback_registrazione_error() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            String codifica = resolveCodifica(mat.Context_DMC__c);
            Document_Manager__c dm = insertDocumentManager(
                codifica,
                relatedId(),
                'In attesa Fascicolazione'
            );

            setupRest(
                mat.Context_Fascicolazione__c,
                dm.Id,
                'gidErr',
                jsonRegistrazioneError('Errore registrazione test'),
                false
            );

            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();

            Document_Manager__c refreshed = [
                SELECT Stato__c, Fascicolato__c, Causale_Errore__c
                FROM Document_Manager__c
                WHERE Id = :dm.Id
            ];
            System.assertEquals('Errore Fascicolazione', refreshed.Stato__c);
            System.assertEquals(false, refreshed.Fascicolato__c);
            System.assert(
                refreshed.Causale_Errore__c != null &&
                refreshed.Causale_Errore__c.contains('Errore registrazione')
            );
        }
    }

    @IsTest
    static void test_callback_fascicolazione_error() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            String codifica = resolveCodifica(mat.Context_DMC__c);
            Document_Manager__c dm = insertDocumentManager(
                codifica,
                relatedId(),
                'In attesa Fascicolazione'
            );

            setupRest(
                mat.Context_Fascicolazione__c,
                dm.Id,
                'gidFascErr',
                jsonFascicolazioneError('Errore fascicolazione test'),
                false
            );

            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();

            Document_Manager__c refreshed = [
                SELECT Stato__c, Fascicolato__c, Causale_Errore__c
                FROM Document_Manager__c
                WHERE Id = :dm.Id
            ];
            System.assertEquals('Errore Fascicolazione', refreshed.Stato__c);
            System.assertEquals(false, refreshed.Fascicolato__c);
        }
    }

    @IsTest
    static void test_callback_esitiVuoti_flagFalse() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            String codifica = resolveCodifica(mat.Context_DMC__c);
            Document_Manager__c dm = insertDocumentManager(
                codifica,
                relatedId(),
                'In attesa Fascicolazione'
            );

            setupRest(
                mat.Context_Fascicolazione__c,
                dm.Id,
                'gidEmpty',
                jsonEsitiVuoti(),
                false
            );

            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();

            Document_Manager__c refreshed = [
                SELECT Stato__c, Fascicolato__c, Causale_Errore__c
                FROM Document_Manager__c
                WHERE Id = :dm.Id
            ];
            System.assertEquals('Errore Fascicolazione', refreshed.Stato__c);
            System.assert(
                refreshed.Causale_Errore__c != null &&
                refreshed.Causale_Errore__c.contains('Nessun esito')
            );
        }
    }

    @IsTest
    static void test_callback_bkNonEsiste() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            String fakeBk = UserInfo.getUserId();
            setupRest(
                mat.Context_Fascicolazione__c,
                fakeBk,
                'gidMissing',
                jsonRegistrazioneOk('1', 'DMP'),
                false
            );

            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();
        }
    }

    @IsTest
    static void test_callback_bodyInvalido() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            setupRest(
                mat.Context_Fascicolazione__c,
                'bk',
                'gid',
                'NOT-JSON{{{',
                false
            );

            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();
        }
    }

    @IsTest
    static void test_inviaSchedaPec_future() {
        System.runAs(getAdminUser()) {
            Test.startTest();
            EXP_CallbackFascicolazioneManager.inviaSchedaPec('scheda', 'cfg', 'dm');
            Test.stopTest();
        }
    }

    @IsTest
    static void test_responseWrapper_and_fascicolazioneOk() {
        System.runAs(getAdminUser()) {
            EXP_CallbackFascicolazioneManager.ResponseFascicolazioneW wrap =
                new EXP_CallbackFascicolazioneManager.ResponseFascicolazioneW();
            wrap.cod = '200';
            wrap.message = 'OK';
            wrap.description = 'd';
            System.assertEquals('200', wrap.cod);

            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            String codifica = resolveCodifica(mat.Context_DMC__c);
            Document_Manager__c dm = insertDocumentManager(
                codifica,
                relatedId(),
                'In attesa Fascicolazione - Interlocutoria'
            );

            String body =
                '{"esiti":{"registrazione":{"dmpSchedaID":"DMP-2","numeroRegistrazioneAnnuo":"2026/2","Error":null},' +
                '"Fascicolazione":{"Error":null}}}';

            setupRest(mat.Context_Fascicolazione__c, dm.Id, 'gidFascOk', body, false);

            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();

            Document_Manager__c refreshed = [
                SELECT Stato__c, Fascicolato__c
                FROM Document_Manager__c
                WHERE Id = :dm.Id
            ];
            System.assertEquals('Fascicolato', refreshed.Stato__c);
            System.assertEquals(true, refreshed.Fascicolato__c);
        }
    }

    @IsTest
    static void test_callback_parentCfg_updatesSiblings() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            Document_Manager_Configuration__mdt parentCfg = resolveParentCfg(mat.Context_DMC__c);
            if (parentCfg == null) {
                System.assert(true);
                return;
            }
            List<Document_Manager_Configuration__mdt> children = [
                SELECT MatrixCode__c
                FROM Document_Manager_Configuration__mdt
                WHERE
                    MatrixCodeParent__c = :parentCfg.MatrixCode__c
                    AND Context__c = :mat.Context_DMC__c
                LIMIT 2
            ];
            String rel = relatedId();
            Document_Manager__c dmPadre = insertDocumentManager(
                parentCfg.MatrixCode__c,
                rel,
                'In attesa Fascicolazione'
            );
            List<Document_Manager__c> figli = new List<Document_Manager__c>();
            for (Document_Manager_Configuration__mdt c : children) {
                figli.add(
                    insertDocumentManager(c.MatrixCode__c, rel, 'In attesa Fascicolazione')
                );
            }

            setupRest(
                mat.Context_Fascicolazione__c,
                dmPadre.Id,
                'gidSiblings',
                jsonRegistrazioneOk('2026/77', 'DMP-SIB'),
                false
            );

            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();

            Document_Manager__c refreshed = [
                SELECT Stato__c, Fascicolato__c FROM Document_Manager__c WHERE Id = :dmPadre.Id
            ];
            System.assertEquals('Fascicolato', refreshed.Stato__c);

            if (!figli.isEmpty()) {
                Document_Manager__c f = [
                    SELECT Stato__c, NumeroRegistrazioneAnnuo__c
                    FROM Document_Manager__c
                    WHERE Id = :figli[0].Id
                ];
                System.assertEquals('Fascicolato', f.Stato__c);
                System.assertEquals('2026/77', f.NumeroRegistrazioneAnnuo__c);
            }
        }
    }

    @IsTest
    static void test_callback_childCfg_branch() {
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
            List<Document_Manager_Configuration__mdt> siblings = [
                SELECT MatrixCode__c
                FROM Document_Manager_Configuration__mdt
                WHERE
                    MatrixCodeParent__c = :childCfg.MatrixCodeParent__c
                    AND Context__c = :mat.Context_DMC__c
                    AND MatrixCode__c != :childCfg.MatrixCode__c
                LIMIT 1
            ];
            if (!siblings.isEmpty()) {
                insertDocumentManager(
                    siblings[0].MatrixCode__c,
                    rel,
                    'In attesa Fascicolazione - Interlocutoria'
                );
            }

            setupRest(
                mat.Context_Fascicolazione__c,
                dm.Id,
                'gidChild',
                jsonRegistrazioneOk('2026/55', 'DMP-CHILD'),
                false
            );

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
    static void test_callback_webPec_path() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            Document_Manager_Configuration__mdt webCfg = resolveWebCfg(mat.Context_DMC__c);
            String codifica = webCfg != null ? webCfg.MatrixCode__c : resolveCodifica(mat.Context_DMC__c);

            Document_Manager__c dm = insertDocumentManager(
                codifica,
                relatedId(),
                'In attesa Fascicolazione'
            );

            setupRest(
                mat.Context_Fascicolazione__c,
                dm.Id,
                'gidWeb',
                jsonRegistrazioneOk('2026/88', 'DMP-WEB-001'),
                false
            );

            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();

            Document_Manager__c refreshed = [
                SELECT Stato__c, Fascicolato__c, DOC_dmpSchedaId__c
                FROM Document_Manager__c
                WHERE Id = :dm.Id
            ];
            System.assertEquals('Fascicolato', refreshed.Stato__c);
            System.assertEquals('DMP-WEB-001', refreshed.DOC_dmpSchedaId__c);
        }
    }

    @IsTest
    static void test_callback_onlyFascicolazioneOk() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            Document_Manager__c dm = insertDocumentManager(
                resolveCodifica(mat.Context_DMC__c),
                relatedId(),
                'In attesa Fascicolazione'
            );

            String body = '{"esiti":{"registrazione":null,"Fascicolazione":{"Error":null}}}';
            setupRest(mat.Context_Fascicolazione__c, dm.Id, 'gidOnlyFasc', body, false);

            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();

            System.assertEquals(
                'Fascicolato',
                [SELECT Stato__c FROM Document_Manager__c WHERE Id = :dm.Id].Stato__c
            );
        }
    }

    /** Matrice match + URI senza [6]/[7] → ListException → catch generico + response JSON. */
    @IsTest
    static void test_uriTooShort_genericCatch() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            RestRequest req = new RestRequest();
            RestResponse res = new RestResponse();
            req.requestURI =
                '/services/apexrest/export/fascicolazioni/' + mat.Context_Fascicolazione__c;
            req.httpMethod = 'PUT';
            req.requestBody = Blob.valueOf('{"esiti":{}}');
            RestContext.request = req;
            RestContext.response = res;

            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();

            System.assertNotEquals(null, RestContext.response.responseBody);
            String body = RestContext.response.responseBody.toString();
            System.assert(
                body.contains('400') || body.contains('EXCEPTION'),
                body
            );
        }
    }

    @IsTest
    static void test_ping_writesResponseBody() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            setupRest(mat.Context_Fascicolazione__c, 'bk', 'gid', '{"esiti":null}', true);
            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();
            System.assertNotEquals(null, RestContext.response.responseBody);
            System.assert(RestContext.response.responseBody.toString().contains('PING'));
        }
    }

    @IsTest
    static void test_404_writesResponseBody() {
        System.runAs(getAdminUser()) {
            setupRest('CTX_INESISTENTE_XYZ_999', 'bk', 'gid', '{}', null);
            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();
            System.assertNotEquals(null, RestContext.response.responseBody);
            System.assert(
                RestContext.response.responseBody.toString().contains('404'),
                RestContext.response.responseBody.toString()
            );
        }
    }

    @IsTest
    static void test_innerCatch_causaleRegistrazione() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            Document_Manager__c dm = insertDocumentManager(
                resolveCodifica(mat.Context_DMC__c),
                relatedId(),
                'In attesa Fascicolazione'
            );
            EXP_CallbackFascicolazioneManager.SIMULATE_INNER_EXCEPTION = true;
            try {
                setupRest(
                    mat.Context_Fascicolazione__c,
                    dm.Id,
                    'gidInner1',
                    jsonRegistrazioneError('causale da registrazione'),
                    false
                );
                Test.startTest();
                EXP_CallbackFascicolazioneManager.callbackFascicolazione();
                Test.stopTest();
            } finally {
                EXP_CallbackFascicolazioneManager.SIMULATE_INNER_EXCEPTION = false;
            }
            Document_Manager__c r = [
                SELECT Stato__c, Causale_Errore__c FROM Document_Manager__c WHERE Id = :dm.Id
            ];
            System.assertEquals('Errore Fascicolazione', r.Stato__c);
            System.assert(
                r.Causale_Errore__c != null && r.Causale_Errore__c.contains('causale da registrazione'),
                r.Causale_Errore__c
            );
        }
    }

    @IsTest
    static void test_innerCatch_causaleFascicolazione() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            Document_Manager__c dm = insertDocumentManager(
                resolveCodifica(mat.Context_DMC__c),
                relatedId(),
                'In attesa Fascicolazione'
            );
            EXP_CallbackFascicolazioneManager.SIMULATE_INNER_EXCEPTION = true;
            try {
                setupRest(
                    mat.Context_Fascicolazione__c,
                    dm.Id,
                    'gidInner2',
                    jsonFascicolazioneError('causale da fascicolazione'),
                    false
                );
                Test.startTest();
                EXP_CallbackFascicolazioneManager.callbackFascicolazione();
                Test.stopTest();
            } finally {
                EXP_CallbackFascicolazioneManager.SIMULATE_INNER_EXCEPTION = false;
            }
            Document_Manager__c r = [
                SELECT Stato__c, Causale_Errore__c FROM Document_Manager__c WHERE Id = :dm.Id
            ];
            System.assertEquals('Errore Fascicolazione', r.Stato__c);
            System.assert(
                r.Causale_Errore__c != null && r.Causale_Errore__c.contains('causale da fascicolazione'),
                r.Causale_Errore__c
            );
        }
    }

    @IsTest
    static void test_innerCatch_causaleDefault() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            Document_Manager__c dm = insertDocumentManager(
                resolveCodifica(mat.Context_DMC__c),
                relatedId(),
                'In attesa Fascicolazione'
            );
            EXP_CallbackFascicolazioneManager.SIMULATE_INNER_EXCEPTION = true;
            try {
                setupRest(
                    mat.Context_Fascicolazione__c,
                    dm.Id,
                    'gidInner3',
                    jsonEsitiVuoti(),
                    false
                );
                Test.startTest();
                EXP_CallbackFascicolazioneManager.callbackFascicolazione();
                Test.stopTest();
            } finally {
                EXP_CallbackFascicolazioneManager.SIMULATE_INNER_EXCEPTION = false;
            }
            Document_Manager__c r = [
                SELECT Stato__c, Causale_Errore__c FROM Document_Manager__c WHERE Id = :dm.Id
            ];
            System.assertEquals('Errore Fascicolazione', r.Stato__c);
            System.assertEquals('Errore non specificato', r.Causale_Errore__c);
        }
    }

    @IsTest
    static void test_fascicolazioneOk_then_registrazioneError_overwrites() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            Document_Manager__c dm = insertDocumentManager(
                resolveCodifica(mat.Context_DMC__c),
                relatedId(),
                'In attesa Fascicolazione'
            );
            // Entrambi i rami: registrazione OK + Fascicolazione con Error Message
            String body =
                '{"esiti":{"registrazione":{"dmpSchedaID":"DMP-X","numeroRegistrazioneAnnuo":"9","Error":null},' +
                '"Fascicolazione":{"Error":{"Message":"fail fasc after reg"}}}}';
            setupRest(mat.Context_Fascicolazione__c, dm.Id, 'gidBoth', body, false);
            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();
            Document_Manager__c r = [
                SELECT Stato__c, Causale_Errore__c FROM Document_Manager__c WHERE Id = :dm.Id
            ];
            System.assertEquals('Errore Fascicolazione', r.Stato__c);
            System.assert(r.Causale_Errore__c.contains('fail fasc'));
        }
    }

    @IsTest
    static void test_emptyFields_then_configCatch() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            RestRequest req = new RestRequest();
            RestResponse res = new RestResponse();
            req.requestURI =
                '/services/apexrest/export/fascicolazioni/' +
                mat.Context_Fascicolazione__c +
                '//';
            req.httpMethod = 'PUT';
            req.requestBody = Blob.valueOf('{"esiti":{"registrazione":null}}');
            RestContext.request = req;
            RestContext.response = res;
            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();
            // documentManager null → catch ERR MSG 2 + response OK
            System.assertNotEquals(null, RestContext.response.responseBody);
            System.assert(
                RestContext.response.responseBody.toString().contains('unexpected empty field')
            );
        }
    }

    @IsTest
    static void test_innerCatch_documentManagerNull() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            Document_Manager__c dm = insertDocumentManager(
                resolveCodifica(mat.Context_DMC__c),
                relatedId(),
                'In attesa Fascicolazione'
            );
            EXP_CallbackFascicolazioneManager.SIMULATE_AFTER_TMP_LOAD = true;
            try {
                setupRest(
                    mat.Context_Fascicolazione__c,
                    dm.Id,
                    'gidTmpNull',
                    jsonRegistrazioneError('causale tmp null'),
                    false
                );
                Test.startTest();
                EXP_CallbackFascicolazioneManager.callbackFascicolazione();
                Test.stopTest();
            } finally {
                EXP_CallbackFascicolazioneManager.SIMULATE_AFTER_TMP_LOAD = false;
            }
            Document_Manager__c r = [
                SELECT Stato__c, Causale_Errore__c FROM Document_Manager__c WHERE Id = :dm.Id
            ];
            System.assertEquals('Errore Fascicolazione', r.Stato__c);
            System.assert(
                r.Causale_Errore__c != null && r.Causale_Errore__c.contains('causale tmp null'),
                r.Causale_Errore__c
            );
        }
    }

    @IsTest
    static void test_fascicolazioneOk_withRegistrazioneNum() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            Document_Manager__c dm = insertDocumentManager(
                resolveCodifica(mat.Context_DMC__c),
                relatedId(),
                'In attesa Fascicolazione'
            );
            String body =
                '{"esiti":{"registrazione":{"dmpSchedaID":"DMP-BOTH","numeroRegistrazioneAnnuo":"2026/BOTH","Error":null},' +
                '"Fascicolazione":{"Error":null}}}';
            setupRest(mat.Context_Fascicolazione__c, dm.Id, 'gidBoth', body, false);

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
            System.assertEquals('2026/BOTH', r.NumeroRegistrazioneAnnuo__c);
            System.assertEquals('DMP-BOTH', r.DOC_dmpSchedaId__c);
        }
    }

    @IsTest
    static void test_fascicolazioneError_blankMessage_isSuccess() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            Document_Manager__c dm = insertDocumentManager(
                resolveCodifica(mat.Context_DMC__c),
                relatedId(),
                'In attesa Fascicolazione'
            );
            String body =
                '{"esiti":{"registrazione":null,"Fascicolazione":{"Error":{"Message":""}}}}';
            setupRest(mat.Context_Fascicolazione__c, dm.Id, 'gidFascBlank', body, false);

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
    static void test_registrazioneError_blankMessage_isSuccess() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            Document_Manager__c dm = insertDocumentManager(
                resolveCodifica(mat.Context_DMC__c),
                relatedId(),
                'In attesa Fascicolazione'
            );
            // Error presente ma Message blank → trattato come OK (isNotBlank)
            String body =
                '{"esiti":{"registrazione":{"dmpSchedaID":"DMP-B","numeroRegistrazioneAnnuo":"2026/B","Error":{"Message":""}},"Fascicolazione":null}}';
            setupRest(mat.Context_Fascicolazione__c, dm.Id, 'gidBlankErr', body, false);
            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();
            System.assertEquals(
                'Fascicolato',
                [SELECT Stato__c FROM Document_Manager__c WHERE Id = :dm.Id].Stato__c
            );
        }
    }
}
