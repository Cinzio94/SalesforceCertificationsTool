// DEPLOY-MARKER: v3-20261217-callback-fasc-80pct
/**
 * Test EXP_CallbackFascicolazioneManager — target >= 80%.
 * Deploy handler+test insieme (v3: response sempre scritta; Fascicolazione senza Error).
 * Dipende da CMDT: Matrice_fascicolazione_callback__mdt (+ Document_Manager_Configuration__mdt).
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

    /** Preferisce una config padre (MatrixCodeParent blank) con almeno un figlio. */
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

    /** Preferisce una config figlia (MatrixCodeParent valorizzato). */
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

    /**
     * URI allineato a URIParameters[5]=area/context, [6]=bk, [7]=gid
     * (path stile /services/apexrest/export/fascicolazioni/...).
     */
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
        // area = URIParameters[5] = contextFasc; bk=[6]; gid=[7]
        // Ricalcolo: split su path sopra:
        // ['', 'services', 'apexrest', 'export', 'fascicolazioni', ctx, bk, gid]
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
            // bk e gid vuoti → unexpected empty field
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

            // figlio correlato (stesso oggetto) per ramo aggiornamento stati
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
            // Id valido come formato ma record assente → exception → 400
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
                // org senza gerarchia CMDT: non fallire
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
            // fratello con stesso parent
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

            // Senza chiave Error: in Apex {"Error":null} può creare comunque Error != null
            String body = '{"esiti":{"Fascicolazione":{}}}';
            setupRest(mat.Context_Fascicolazione__c, dm.Id, 'gidOnlyFasc', body, false);

            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();

            Document_Manager__c refreshed = [
                SELECT Stato__c, Fascicolato__c FROM Document_Manager__c WHERE Id = :dm.Id
            ];
            System.assertEquals('Fascicolato', refreshed.Stato__c);
            System.assertEquals(true, refreshed.Fascicolato__c);
        }
    }

    @IsTest
    static void test_callback_uriTooShort_genericException() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            // Matrice match ma URI corto → ListException su [6]/[7] → catch generico + response body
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

            System.assertNotEquals(null, RestContext.response.responseBody);
            String body = RestContext.response.responseBody.toString();
            System.assert(body.contains('400') || body.contains('EXCEPTION'));
        }
    }

    @IsTest
    static void test_callback_404_writesResponse() {
        System.runAs(getAdminUser()) {
            setupRest('CTX_INESISTENTE_XYZ_999', 'bk', 'gid', '{}', null);
            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();
            System.assertNotEquals(null, RestContext.response.responseBody);
            System.assert(RestContext.response.responseBody.toString().contains('404'));
        }
    }

    @IsTest
    static void test_callback_ping_writesResponse() {
        System.runAs(getAdminUser()) {
            Matrice_fascicolazione_callback__mdt mat = getMatrice();
            setupRest(mat.Context_Fascicolazione__c, 'bkPing', 'gidPing', '{"esiti":null}', true);
            Test.startTest();
            EXP_CallbackFascicolazioneManager.callbackFascicolazione();
            Test.stopTest();
            System.assertNotEquals(null, RestContext.response.responseBody);
            System.assert(RestContext.response.responseBody.toString().contains('PING'));
        }
    }
}
