// DEPLOY-MARKER: v1-20261217-ingaggio-flow-75pct
/**
 * Test EX_ExportIngaggioFlowUtility — target >= 75%.
 * Classe NON modificata. Usa Operazione_Export__c in memoria + Group EX_ in setup.
 */
@IsTest
private class EX_ExportIngaggioFlowUtility_Test {

    private static final String EX_GROUP_DEV = 'EX_IngaggioFlowTest';
    private static final String EX_GROUP_NAME = 'EX Ingaggio Flow Test';

    @TestSetup
    static void makeData() {
        Profile adminProfile = [SELECT Id FROM Profile WHERE Name = 'System Administrator' LIMIT 1];
        UserRole ur = [SELECT Id FROM UserRole WHERE PortalType = 'None' LIMIT 1];
        User adminUser = new User(
            FirstName = 'Admin',
            LastName = 'IngaggioFlow',
            ProfileId = adminProfile.Id,
            Alias = 'AdmIF',
            Email = 'adminingaggioflow@testorg.com',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'Europe/Rome',
            UserName = 'AdminIngaggioFlow' + DateTime.now().getTime() + '@test.test.cdp',
            UserRoleId = ur.Id
        );
        insert adminUser;

        // Group + member in @TestSetup (setup objects) → niente Mixed DML nei test method
        Group g;
        List<Group> existing = [
            SELECT Id, Name FROM Group WHERE DeveloperName = :EX_GROUP_DEV LIMIT 1
        ];
        if (existing.isEmpty()) {
            g = new Group(Name = EX_GROUP_NAME, DeveloperName = EX_GROUP_DEV, Type = 'Regular');
            insert g;
        } else {
            g = existing[0];
        }
        insert new GroupMember(GroupId = g.Id, UserOrGroupId = adminUser.Id);
    }

    private static Operazione_Export__c baseOp() {
        return new Operazione_Export__c();
    }

    private static EX_ExportIngaggioFlowUtility.InputWrapper wrap(
        Operazione_Export__c op,
        String useFor,
        List<String> listGroup
    ) {
        EX_ExportIngaggioFlowUtility.InputWrapper iw = new EX_ExportIngaggioFlowUtility.InputWrapper();
        iw.singOp = op;
        iw.useFor = useFor;
        iw.listGroup = listGroup;
        return iw;
    }

    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
    // execute — edge
    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――

    @IsTest
    static void test_execute_nullOrEmpty() {
        System.assertEquals(0, EX_ExportIngaggioFlowUtility.execute(null).size());
        System.assertEquals(
            0,
            EX_ExportIngaggioFlowUtility.execute(new List<EX_ExportIngaggioFlowUtility.InputWrapper>())
                .size()
        );
    }

    @IsTest
    static void test_execute_nullInput_and_nullSingOp() {
        List<EX_ExportIngaggioFlowUtility.InputWrapper> inputs =
            new List<EX_ExportIngaggioFlowUtility.InputWrapper>{ null, wrap(null, 'checkValidazioniPre', null) };

        Test.startTest();
        List<EX_ExportIngaggioFlowUtility.OutputWrapper> outs =
            EX_ExportIngaggioFlowUtility.execute(inputs);
        Test.stopTest();

        System.assertEquals(2, outs.size());
        System.assertEquals(false, outs[0].checked);
        System.assertEquals(false, outs[1].checked);
    }

    @IsTest
    static void test_execute_elseBranch() {
        EX_ExportIngaggioFlowUtility.InputWrapper iw = wrap(baseOp(), 'unknownUseFor', null);
        List<EX_ExportIngaggioFlowUtility.OutputWrapper> outs =
            EX_ExportIngaggioFlowUtility.execute(
                new List<EX_ExportIngaggioFlowUtility.InputWrapper>{ iw }
            );
        System.assertEquals(1, outs.size());
        System.assertEquals(false, outs[0].checked);
    }

    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
    // checkValidazioniPre / Post
    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――

    @IsTest
    static void test_checkValidazioniPre_emptyStrutture_false() {
        Operazione_Export__c op = baseOp();
        op.Strutture_ingaggiate_Istruttoria__c = null;

        System.assertEquals(
            false,
            EX_ExportIngaggioFlowUtility.checkValidazioniStrutture(op, false)
        );

        EX_ExportIngaggioFlowUtility.OutputWrapper out = EX_ExportIngaggioFlowUtility.execute(
            new List<EX_ExportIngaggioFlowUtility.InputWrapper>{
                wrap(op, 'checkValidazioniPre', null)
            }
        )[0];
        System.assertEquals(false, out.checked);
    }

    @IsTest
    static void test_checkValidazioniPre_allValidated_true() {
        Operazione_Export__c op = baseOp();
        op.Strutture_ingaggiate_Istruttoria__c = 'Fiscale;Credit Portfolio';
        op.Validazione_Fiscale__c = true;
        op.Validazione_Prodotto__c = true;

        Test.startTest();
        Boolean ok = EX_ExportIngaggioFlowUtility.checkValidazioniStrutture(op, false);
        EX_ExportIngaggioFlowUtility.OutputWrapper out = EX_ExportIngaggioFlowUtility.execute(
            new List<EX_ExportIngaggioFlowUtility.InputWrapper>{
                wrap(op, 'checkValidazioniPre', null)
            }
        )[0];
        Test.stopTest();

        System.assertEquals(true, ok);
        System.assertEquals(true, out.checked);
    }

    @IsTest
    static void test_checkValidazioniPre_partial_false() {
        Operazione_Export__c op = baseOp();
        op.Strutture_ingaggiate_Istruttoria__c = 'Fiscale;Business Coverage';
        op.Validazione_Fiscale__c = true;
        op.Validazione_Business_Coverage__c = false;

        System.assertEquals(
            false,
            EX_ExportIngaggioFlowUtility.checkValidazioniStrutture(op, false)
        );
    }

    @IsTest
    static void test_checkValidazioniPre_unknownStruttura_ignoredInMap() {
        // Struttura non in mappa: counter resta 0 ma size>0 → false (non matcha containsKey)
        Operazione_Export__c op = baseOp();
        op.Strutture_ingaggiate_Istruttoria__c = 'StrutturaInesistenteXYZ';

        System.assertEquals(
            false,
            EX_ExportIngaggioFlowUtility.checkValidazioniStrutture(op, false)
        );
    }

    @IsTest
    static void test_checkValidazioniPost_allValidated_true() {
        Operazione_Export__c op = baseOp();
        op.Strutture_ingaggiate_Post__c = 'Fiscale;Scheda Istruttoria';
        op.Validazione_Fiscale_post__c = true;
        op.Validata_Istruttoria_post__c = true;

        Test.startTest();
        Boolean ok = EX_ExportIngaggioFlowUtility.checkValidazioniStrutture(op, true);
        EX_ExportIngaggioFlowUtility.OutputWrapper out = EX_ExportIngaggioFlowUtility.execute(
            new List<EX_ExportIngaggioFlowUtility.InputWrapper>{
                wrap(op, 'checkValidazioniPost', null)
            }
        )[0];
        Test.stopTest();

        System.assertEquals(true, ok);
        System.assertEquals(true, out.checked);
    }

    @IsTest
    static void test_checkValidazioniPost_empty_false() {
        Operazione_Export__c op = baseOp();
        op.Strutture_ingaggiate_Post__c = '';
        System.assertEquals(
            false,
            EX_ExportIngaggioFlowUtility.checkValidazioniStrutture(op, true)
        );
    }

    @IsTest
    static void test_checkValidazioniPre_manyStrutture() {
        Operazione_Export__c op = baseOp();
        op.Strutture_ingaggiate_Istruttoria__c =
            'Business Coverage;Fiscale;Compliance e Anti-Ricic.;Scenari Eco. e Strat. Sett.;' +
            'Competence Center;Legale Finaz. e Garanzie;Valut. e Monit. Crediti;Finanza Alternativa;' +
            'Pianificazione Controllo BSN;Sostenibilità;Supporto Internaz. Business;' +
            'Valut. Sos. Impatto ex Ante;Svil Mercati Internazionali;Scheda Istruttoria;' +
            'Business Unit Execution;Credit Portfolio;Risk Management';
        op.Validazione_Business_Coverage__c = true;
        op.Validazione_Fiscale__c = true;
        op.Validazione_Compliance__c = true;
        op.Validazione_Scenari_Eco_e_Strat_Sett__c = true;
        op.Validazione_Competence_Center__c = true;
        op.Validazione_CLO__c = true;
        op.Validazione_CRO__c = true;
        op.Validazione_Finanza_Alternativa__c = true;
        op.Validazione_Pianificazione_e_Controllo_B__c = true;
        op.Validazione_Sostenibilit__c = true;
        op.Validazione_Supporto_Internaz_Business__c = true;
        op.Validazione_Sostenibilit_2__c = true;
        op.Val_Svil_Merc_Internazionali__c = true;
        op.Validata_Istruttoria__c = true;
        op.Validazione_Classificazione_Strategica__c = true;
        op.Validazione_Prodotto__c = true;
        op.Validazione_CRO_RM__c = true;

        System.assertEquals(
            true,
            EX_ExportIngaggioFlowUtility.checkValidazioniStrutture(op, false)
        );
    }

    @IsTest
    static void test_checkValidazioniPost_manyStrutture() {
        Operazione_Export__c op = baseOp();
        op.Strutture_ingaggiate_Post__c =
            'Business Coverage;Fiscale;Compliance e Anti-Ricic.;Scenari Eco. e Strat. Sett.;' +
            'Competence Center;Legale Finaz. e Garanzie;Valut. e Monit. Crediti;Finanza Alternativa;' +
            'Pianificazione Controllo BSN;Sostenibilità;Supporto Internaz. Business;' +
            'Valut. Sos. Impatto ex Ante;Svil Mercati Internazionali;Scheda Istruttoria;' +
            'Credit Portfolio;Risk Management';
        op.Validazione_Business_Coverage_Post__c = true;
        op.Validazione_Fiscale_post__c = true;
        op.Validazione_Compliance_post__c = true;
        op.Validazione_Scenari_Eco_Strat_Sett_post__c = true;
        op.Validazione_Competence_Center_Post__c = true;
        op.Validazione_CLO_post__c = true;
        op.Validazione_CRO_post__c = true;
        op.Validazione_Finanza_Alternativa_post__c = true;
        op.Validazione_Pian_Controllo_BSN_Post__c = true;
        op.Validazione_Sostenibilit_post__c = true;
        op.Validazione_Sup_Internaz_Business_post__c = true;
        op.Validazione_Sostenibilit_2_Post__c = true;
        op.Val_Svil_Merc_Internazionali_post__c = true;
        op.Validata_Istruttoria_post__c = true;
        op.Validazione_Prodotto_post__c = true;
        op.Validazione_CRO_RM_post__c = true;

        System.assertEquals(
            true,
            EX_ExportIngaggioFlowUtility.checkValidazioniStrutture(op, true)
        );
    }

    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
    // reminder / getMailFromGroup
    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――

    @IsTest
    static void test_checkForReminder_pre_and_post() {
        Operazione_Export__c op = baseOp();
        op.Strutture_ingaggiate_Istruttoria__c = 'Fiscale;Business Coverage';
        op.Validazione_Fiscale__c = true;
        op.Validazione_Business_Coverage__c = false;

        List<String> remPre = EX_ExportIngaggioFlowUtility.checkForReminder(op, false);
        System.assertEquals(1, remPre.size());
        System.assertEquals('Business Coverage', remPre[0]);

        op.Strutture_ingaggiate_Post__c = 'Fiscale;Credit Portfolio';
        op.Validazione_Fiscale_post__c = false;
        op.Validazione_Prodotto_post__c = true;
        List<String> remPost = EX_ExportIngaggioFlowUtility.checkForReminder(op, true);
        System.assertEquals(1, remPost.size());
        System.assertEquals('Fiscale', remPost[0]);
    }

    @IsTest
    static void test_execute_reminderPost_withEmails() {
        Operazione_Export__c op = baseOp();
        // reminderPost usa checkForReminder(..., true) → Strutture_ingaggiate_Post__c
        // Poi getEmailsByGroupName sulle strutture non validate (nomi gruppo = label struttura)
        op.Strutture_ingaggiate_Post__c = 'Fiscale';
        op.Validazione_Fiscale_post__c = false;

        Test.startTest();
        EX_ExportIngaggioFlowUtility.OutputWrapper out = EX_ExportIngaggioFlowUtility.execute(
            new List<EX_ExportIngaggioFlowUtility.InputWrapper>{
                wrap(op, 'reminderPost', null)
            }
        )[0];
        Test.stopTest();

        // mail può essere vuota se non esiste Group Name='Fiscale' con DevName EX_%
        System.assertNotEquals(null, out);
        System.assertEquals(false, out.checked);
    }

    @IsTest
    static void test_execute_getMailFromGroup_nullEmpty() {
        Operazione_Export__c op = baseOp();

        EX_ExportIngaggioFlowUtility.OutputWrapper outNull = EX_ExportIngaggioFlowUtility.execute(
            new List<EX_ExportIngaggioFlowUtility.InputWrapper>{
                wrap(op, 'getMailFromGroup', null)
            }
        )[0];
        System.assertEquals(null, outNull.mailToSendReminder);

        EX_ExportIngaggioFlowUtility.OutputWrapper outEmpty = EX_ExportIngaggioFlowUtility.execute(
            new List<EX_ExportIngaggioFlowUtility.InputWrapper>{
                wrap(op, 'getMailFromGroup', new List<String>())
            }
        )[0];
        // listGroup empty → getEmailsByGroupName ritorna lista vuota assegnata
        System.assertNotEquals(null, outEmpty.mailToSendReminder);
        System.assertEquals(0, outEmpty.mailToSendReminder.size());
    }

    @IsTest
    static void test_execute_getMailFromGroup_withExGroup() {
        Operazione_Export__c op = baseOp();
        List<Group> groups = [
            SELECT Id, Name, DeveloperName FROM Group WHERE DeveloperName = :EX_GROUP_DEV LIMIT 1
        ];
        System.assert(!groups.isEmpty(), 'Group EX_ creato in @TestSetup');

        Test.startTest();
        EX_ExportIngaggioFlowUtility.OutputWrapper out = EX_ExportIngaggioFlowUtility.execute(
            new List<EX_ExportIngaggioFlowUtility.InputWrapper>{
                wrap(op, 'getMailFromGroup', new List<String>{ groups[0].Name })
            }
        )[0];
        Test.stopTest();

        System.assertNotEquals(null, out.mailToSendReminder);
        System.assert(
            out.mailToSendReminder.size() >= 1,
            'Attesa almeno email del GroupMember admin: ' + out.mailToSendReminder
        );
        System.assert(
            out.mailToSendReminder[0].contains('@'),
            out.mailToSendReminder[0]
        );
    }

    @IsTest
    static void test_execute_getMailFromGroup_unknownGroup() {
        Operazione_Export__c op = baseOp();
        EX_ExportIngaggioFlowUtility.OutputWrapper out = EX_ExportIngaggioFlowUtility.execute(
            new List<EX_ExportIngaggioFlowUtility.InputWrapper>{
                wrap(op, 'getMailFromGroup', new List<String>{ 'GruppoCheNonEsisteXYZ' })
            }
        )[0];
        System.assertNotEquals(null, out.mailToSendReminder);
        System.assertEquals(0, out.mailToSendReminder.size());
    }

    @IsTest
    static void test_checkForReminder_emptyStrutture() {
        Operazione_Export__c op = baseOp();
        op.Strutture_ingaggiate_Istruttoria__c = null;
        List<String> rem = EX_ExportIngaggioFlowUtility.checkForReminder(op, false);
        System.assertEquals(0, rem.size());
    }

    @IsTest
    static void test_execute_batchMultipleInputs() {
        Operazione_Export__c opOk = baseOp();
        opOk.Strutture_ingaggiate_Istruttoria__c = 'Fiscale';
        opOk.Validazione_Fiscale__c = true;

        Operazione_Export__c opKo = baseOp();
        opKo.Strutture_ingaggiate_Istruttoria__c = 'Fiscale';
        opKo.Validazione_Fiscale__c = false;

        Test.startTest();
        List<EX_ExportIngaggioFlowUtility.OutputWrapper> outs =
            EX_ExportIngaggioFlowUtility.execute(
                new List<EX_ExportIngaggioFlowUtility.InputWrapper>{
                    wrap(opOk, 'checkValidazioniPre', null),
                    wrap(opKo, 'checkValidazioniPre', null),
                    wrap(opOk, 'else-path', null)
                }
            );
        Test.stopTest();

        System.assertEquals(3, outs.size());
        System.assertEquals(true, outs[0].checked);
        System.assertEquals(false, outs[1].checked);
        System.assertEquals(false, outs[2].checked);
    }
}
