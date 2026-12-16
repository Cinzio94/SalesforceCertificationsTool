/**
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 * Class Name      : EX_CdpGestioneFicheTriggerHandler_Test
 * Author          : Cursor Agent
 * Created Date    : Dec 16, 2026
 * Description     : Test class for EX_CdpGestioneFicheTriggerHandler
 *                   Covers insert/update/delete, ribaltamento Linea/Tranche,
 *                   controlli stato operazione e cancellazione Fiche Definitiva.
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 */
@isTest
private class EX_CdpGestioneFicheTriggerHandler_Test {

    private static final String TIPOLOGIA_DEFINITIVA = 'Definitiva';
    private static final String TIPOLOGIA_PROVVISORIA = 'Provvisoria';
    private static final String FASE_EROGATA = 'Erogata';
    private static final String FASE_CHIUSA_PERSA = 'Chiusa Persa';
    private static final String FASE_ATTIVA = 'In Istruttoria';

    /**
     * Dati di base: Operazione con BypassControlli, Linea, 1 Tranche, Scheda Istruttoria.
     */
    @TestSetup
    static void setupData() {
        Operazione_Export__c operazione = new Operazione_Export__c(
            Fase__c = FASE_ATTIVA,
            BypassControlli__c = true,
            Numero_Fiche__c = 0,
            Operazioneconfichedefinitiva__c = false
        );
        insert operazione;

        Linea_Export__c linea = new Linea_Export__c();
        insert linea;

        Tranche_Export__c tranche = new Tranche_Export__c(
            Linea__c = linea.Id
        );
        insert tranche;

        Scheda_Istruttoria_Export__c scheda = new Scheda_Istruttoria_Export__c(
            Operazione__c = operazione.Id
        );
        insert scheda;
    }

    private static Operazione_Export__c getOperazione() {
        return [
            SELECT Id, Fase__c, BypassControlli__c, Numero_Fiche__c, Operazioneconfichedefinitiva__c
            FROM Operazione_Export__c
            LIMIT 1
        ];
    }

    private static Linea_Export__c getLinea() {
        return [SELECT Id FROM Linea_Export__c LIMIT 1];
    }

    private static Tranche_Export__c getTranche() {
        return [SELECT Id, Linea__c FROM Tranche_Export__c LIMIT 1];
    }

    private static Scheda_Istruttoria_Export__c getScheda() {
        return [SELECT Id, Operazione__c FROM Scheda_Istruttoria_Export__c LIMIT 1];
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
            Parametro_di_riferimento__c = 'Euribor 6M',
            IRS__c = 1.10,
            Allineamento_prevalenti_condiz_Mercato__c = 'Allineato',
            Mid_swap__c = 2.20,
            Spread_su_Euribor_Mid_Swap_ab__c = 1.50,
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

    private static void ensureCurrentUserInFinanceGroup() {
        Group financeGroup = getOrCreateFinanceGroup();
        List<GroupMember> members = [
            SELECT Id
            FROM GroupMember
            WHERE GroupId = :financeGroup.Id AND UserOrGroupId = :UserInfo.getUserId()
            LIMIT 1
        ];
        if (members.isEmpty()) {
            insert new GroupMember(
                GroupId = financeGroup.Id,
                UserOrGroupId = UserInfo.getUserId()
            );
        }
    }

    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
    // Static map / smoke
    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――

    @isTest
    static void test_optFicheRecordTypesMap_populated() {
        System.assertEquals('BEI', EX_CdpGestioneFicheTriggerHandler.OPT_FICHE_RECORDTYPESDEV.get('BEI'));
        System.assertEquals('MLT_Ordinario', EX_CdpGestioneFicheTriggerHandler.OPT_FICHE_RECORDTYPESDEV.get('MLT_Ordinario_Domestico'));
        System.assertEquals(6, EX_CdpGestioneFicheTriggerHandler.OPT_FICHE_RECORDTYPESDEV.size());
    }

    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
    // onAfterInsert
    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――

    @isTest
    static void test_afterInsert_provvisoria_updatesNumeroFicheAndScheda() {
        Operazione_Export__c operazione = getOperazione();
        Linea_Export__c linea = getLinea();
        Tranche_Export__c tranche = getTranche();
        Scheda_Istruttoria_Export__c scheda = getScheda();

        Gestione_Fiche_Export__c fiche = buildFiche(
            operazione.Id,
            linea.Id,
            tranche.Id,
            TIPOLOGIA_PROVVISORIA
        );

        Test.startTest();
        insert fiche;
        Test.stopTest();

        Operazione_Export__c operazioneAfter = [
            SELECT Id, Numero_Fiche__c, Operazioneconfichedefinitiva__c
            FROM Operazione_Export__c
            WHERE Id = :operazione.Id
        ];
        System.assertEquals(1, operazioneAfter.Numero_Fiche__c, 'Numero_Fiche deve essere aggiornato dopo insert');
        System.assertEquals(false, operazioneAfter.Operazioneconfichedefinitiva__c, 'Flag definitiva deve restare false');

        Gestione_Fiche_Export__c ficheAfter = [
            SELECT Id, Scheda_Istruttoria__c
            FROM Gestione_Fiche_Export__c
            WHERE Id = :fiche.Id
        ];
        System.assertEquals(
            scheda.Id,
            ficheAfter.Scheda_Istruttoria__c,
            'La fiche deve essere collegata alla Scheda Istruttoria dell\'operazione'
        );
    }

    @isTest
    static void test_afterInsert_definitiva_setsOperazioneFlag() {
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
        System.assertEquals(true, operazioneAfter.Operazioneconfichedefinitiva__c, 'Flag definitiva deve diventare true');
    }

    @isTest
    static void test_afterInsert_denyWhenOperazioneErogata() {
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
            TIPOLOGIA_PROVVISORIA
        );

        Test.startTest();
        try {
            insert fiche;
            System.assert(false, 'L\'insert deve fallire con operazione in stato Erogata');
        } catch (DmlException e) {
            System.assert(
                e.getMessage().contains('Non è possibile creare una fiche nello stato attuale'),
                'Messaggio errore atteso su insert in stato finale: ' + e.getMessage()
            );
        }
        Test.stopTest();
    }

    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
    // onAfterUpdate — ribaltamento su Linea (1 tranche)
    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――

    @isTest
    static void test_afterUpdate_toDefinitiva_ribaltamentoSuLinea() {
        Operazione_Export__c operazione = getOperazione();
        Linea_Export__c linea = getLinea();
        Tranche_Export__c tranche = getTranche();

        Gestione_Fiche_Export__c fiche = buildFiche(
            operazione.Id,
            linea.Id,
            tranche.Id,
            TIPOLOGIA_PROVVISORIA
        );
        insert fiche;

        fiche.Tipologia_fiches__c = TIPOLOGIA_DEFINITIVA;
        fiche.Parametro_di_riferimento__c = 'Euribor 3M';
        fiche.IRS__c = 1.75;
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
        System.assertEquals(1.75, lineaAfter.IRS__c);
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
        System.assertEquals(1, operazioneAfter.Numero_Fiche__c);
    }

    @isTest
    static void test_afterUpdate_toDefinitiva_spreadNull_impostaRemunerazioneNull() {
        Operazione_Export__c operazione = getOperazione();
        Linea_Export__c linea = getLinea();
        Tranche_Export__c tranche = getTranche();

        Gestione_Fiche_Export__c fiche = buildFiche(
            operazione.Id,
            linea.Id,
            tranche.Id,
            TIPOLOGIA_PROVVISORIA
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

    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
    // onAfterUpdate — ribaltamento su Tranche (>1 tranche)
    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――

    @isTest
    static void test_afterUpdate_toDefinitiva_ribaltamentoSuTranche() {
        Operazione_Export__c operazione = getOperazione();
        Linea_Export__c linea = getLinea();
        Tranche_Export__c tranche1 = getTranche();

        Tranche_Export__c tranche2 = new Tranche_Export__c(Linea__c = linea.Id);
        insert tranche2;

        Gestione_Fiche_Export__c fiche = buildFiche(
            operazione.Id,
            linea.Id,
            tranche1.Id,
            TIPOLOGIA_PROVVISORIA
        );
        insert fiche;

        fiche.Tipologia_fiches__c = TIPOLOGIA_DEFINITIVA;
        fiche.Parametro_di_riferimento__c = 'SOFR';
        fiche.IRS__c = 0.90;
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
        System.assertEquals(0.90, trancheAfter.IRS__c);
        System.assertEquals(1.10, trancheAfter.Mid_swap__c);
        System.assertEquals('0.75', trancheAfter.Rem_ne_proposta_all_in_Term_Loan_A__c);
        System.assertEquals(2.00, trancheAfter.RAROC_con_rimborso_anticipato__c);
        System.assertEquals(1.80, trancheAfter.RAROC_senza_rimborso_anticipato__c);
        System.assertEquals('Revolving', trancheAfter.Tipologia_Prodotti__c);
        System.assertEquals(3, trancheAfter.Maturity_Term_Loan_A__c);
        System.assertEquals('Ribaltamento tranche', trancheAfter.Note_Finance__c);
    }

    @isTest
    static void test_afterUpdate_toDefinitiva_trancheSpreadNull() {
        Operazione_Export__c operazione = getOperazione();
        Linea_Export__c linea = getLinea();
        Tranche_Export__c tranche1 = getTranche();
        insert new Tranche_Export__c(Linea__c = linea.Id);

        Gestione_Fiche_Export__c fiche = buildFiche(
            operazione.Id,
            linea.Id,
            tranche1.Id,
            TIPOLOGIA_PROVVISORIA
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

    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
    // onBeforeUpdate — denyChangesOnLastStatusOnUpdate
    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――

    @isTest
    static void test_beforeUpdate_denyWhenOperazioneErogata() {
        Operazione_Export__c operazione = getOperazione();
        Linea_Export__c linea = getLinea();
        Tranche_Export__c tranche = getTranche();

        Gestione_Fiche_Export__c fiche = buildFiche(
            operazione.Id,
            linea.Id,
            tranche.Id,
            TIPOLOGIA_PROVVISORIA
        );
        insert fiche;

        operazione.Fase__c = FASE_EROGATA;
        operazione.BypassControlli__c = false;
        update operazione;

        fiche.Note__c = 'Modifica non consentita';

        Test.startTest();
        try {
            update fiche;
            System.assert(false, 'L\'update deve fallire con operazione in stato Erogata');
        } catch (DmlException e) {
            System.assert(
                e.getMessage().contains('Non è possibile modificare la fiche nello stato attuale'),
                'Messaggio errore atteso su update in stato finale: ' + e.getMessage()
            );
        }
        Test.stopTest();
    }

    @isTest
    static void test_beforeUpdate_allowWhenBypassControlli() {
        Operazione_Export__c operazione = getOperazione();
        Linea_Export__c linea = getLinea();
        Tranche_Export__c tranche = getTranche();

        Gestione_Fiche_Export__c fiche = buildFiche(
            operazione.Id,
            linea.Id,
            tranche.Id,
            TIPOLOGIA_PROVVISORIA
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

    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
    // onBeforeDelete
    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――

    @isTest
    static void test_beforeDelete_definitiva_deniedWithoutFinance() {
        Operazione_Export__c operazione = getOperazione();
        Linea_Export__c linea = getLinea();
        Tranche_Export__c tranche = getTranche();

        // Assicura che il gruppo esista ma l'utente corrente NON sia membro
        Group financeGroup = getOrCreateFinanceGroup();
        List<GroupMember> myMembership = [
            SELECT Id
            FROM GroupMember
            WHERE GroupId = :financeGroup.Id AND UserOrGroupId = :UserInfo.getUserId()
        ];
        if (!myMembership.isEmpty()) {
            delete myMembership;
        }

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
            System.assert(false, 'La delete di una Fiche Definitiva deve fallire senza gruppo Finance');
        } catch (DmlException e) {
            System.assert(
                e.getMessage().contains('Non è possibile cancellare la Fiche Definitiva'),
                'Messaggio errore atteso su delete definitiva: ' + e.getMessage()
            );
        }
        Test.stopTest();
    }

    @isTest
    static void test_beforeDelete_provvisoria_ok() {
        Operazione_Export__c operazione = getOperazione();
        Linea_Export__c linea = getLinea();
        Tranche_Export__c tranche = getTranche();

        Gestione_Fiche_Export__c fiche = buildFiche(
            operazione.Id,
            linea.Id,
            tranche.Id,
            TIPOLOGIA_PROVVISORIA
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
        System.assertEquals(0, remaining, 'La fiche provvisoria deve essere eliminata');
    }

    @isTest
    static void test_beforeDelete_definitiva_okWithFinanceMembership() {
        ensureCurrentUserInFinanceGroup();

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
        System.assertEquals(0, remaining, 'Con membership Finance la definitiva può essere eliminata');
    }

    @isTest
    static void test_beforeDelete_denyWhenOperazioneChiusaPersa() {
        Operazione_Export__c operazione = getOperazione();
        Linea_Export__c linea = getLinea();
        Tranche_Export__c tranche = getTranche();

        Gestione_Fiche_Export__c fiche = buildFiche(
            operazione.Id,
            linea.Id,
            tranche.Id,
            TIPOLOGIA_PROVVISORIA
        );
        insert fiche;

        operazione.Fase__c = FASE_CHIUSA_PERSA;
        operazione.BypassControlli__c = false;
        update operazione;

        Test.startTest();
        try {
            delete fiche;
            System.assert(false, 'La delete deve fallire con operazione Chiusa Persa');
        } catch (DmlException e) {
            System.assert(
                e.getMessage().contains('Non è possibile eliminare la fiche nello stato attuale'),
                'Messaggio errore atteso su delete in stato finale: ' + e.getMessage()
            );
        }
        Test.stopTest();
    }

    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
    // Bulk / regressione Numero_Fiche
    // ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――

    @isTest
    static void test_afterInsert_bulk_updatesNumeroFiche() {
        Operazione_Export__c operazione = getOperazione();
        Linea_Export__c linea = getLinea();
        Tranche_Export__c tranche = getTranche();

        List<Gestione_Fiche_Export__c> fiches = new List<Gestione_Fiche_Export__c>();
        for (Integer i = 0; i < 3; i++) {
            fiches.add(
                buildFiche(operazione.Id, linea.Id, tranche.Id, TIPOLOGIA_PROVVISORIA)
            );
        }

        Test.startTest();
        insert fiches;
        Test.stopTest();

        Operazione_Export__c operazioneAfter = [
            SELECT Numero_Fiche__c
            FROM Operazione_Export__c
            WHERE Id = :operazione.Id
        ];
        System.assertEquals(3, operazioneAfter.Numero_Fiche__c, 'Bulk insert deve aggiornare Numero_Fiche');
    }
}
