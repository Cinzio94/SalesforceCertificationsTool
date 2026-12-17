/**
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 * Class Name      : EX_CdpTriggerTrancheHandler
 * Description     : Trigger handler Tranche_Export__c (deny status + pool/fiche sync).
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 */
public class EX_CdpTriggerTrancheHandler extends AbstractTriggerHandler {

    private static EX_CdpTriggerTrancheHandler singleton = new EX_CdpTriggerTrancheHandler();

    public static final List<String> DATI_STORICI_FIELDS = new List<String>{
        'Codice_Galileo_Tranche__c',
        'Codice_Galileo_Utilizzo__c'
    };

    private EX_CdpTriggerTrancheHandler() {
        super('Tranche_Export__c');
    }

    public static void handle() {
        singleton.handle();
    }

    /** Solo test: accesso al singleton senza Trigger context. */
    @TestVisible
    private static EX_CdpTriggerTrancheHandler testInstance() {
        return singleton;
    }

    override public void onBeforeInsert() {
        updateTrancheInPoolCheckbox((List<Tranche_Export__c>) Trigger.new, null);
    }

    override public void onBeforeDelete() {
        denyChangesOnLastStatusOnDelete((List<Tranche_Export__c>) Trigger.old);
    }

    public void denyChangesOnLastStatusOnDelete(List<Tranche_Export__c> theOldTranches) {
        List<Id> idLinee = new List<Id>();
        for (Tranche_Export__c tranche : (List<Tranche_Export__c>) theOldTranches) {
            if (String.isNotBlank(tranche.Linea__c)) {
                idLinee.add(tranche.Linea__c);
            }
        }
        if (idLinee.size() > 0) {
            Map<Id, Linea_Export__c> mappalinee = new Map<Id, Linea_Export__c>([
                SELECT Id, Operazione__r.Fase__c, Operazione__r.BypassControlli__c
                FROM Linea_Export__c
                WHERE Id IN :idLinee
            ]);
            for (Tranche_Export__c tranche : (List<Tranche_Export__c>) theOldTranches) {
                if (
                    mappalinee.get(tranche.Linea__c).Operazione__r.Fase__c == 'Deliberata' ||
                    mappalinee.get(tranche.Linea__c).Operazione__r.Fase__c == 'In Stipula' ||
                    mappalinee.get(tranche.Linea__c).Operazione__r.Fase__c == 'Stipulata'
                ) {
                    tranche.addError(
                        'Non è possibile eliminare la tranche nello stato attuale dell\'operazione'
                    );
                } else if (
                    (mappalinee.get(tranche.Linea__c).Operazione__r.Fase__c == 'Erogata' ||
                     mappalinee.get(tranche.Linea__c).Operazione__r.Fase__c == 'Chiusa Persa') &&
                    !mappalinee.get(tranche.Linea__c).Operazione__r.BypassControlli__c
                ) {
                    tranche.addError(
                        'Non è possibile eliminare la tranche nello stato attuale dell\'operazione'
                    );
                }
            }
        }
    }

    override public void onAfterInsert() {
        denyChangesOnLastStatusOnInsert((List<Tranche_Export__c>) Trigger.new);
    }

    public void denyChangesOnLastStatusOnInsert(List<Tranche_Export__c> theNewTranches) {
        List<Id> idLinee = new List<Id>();
        for (Tranche_Export__c tranche : (List<Tranche_Export__c>) theNewTranches) {
            if (String.isNotBlank(tranche.Linea__c)) {
                idLinee.add(tranche.Linea__c);
            }
        }

        if (idLinee.size() > 0) {
            List<Id> idLn = new List<Id>();
            Map<Id, Linea_Export__c> mappalinee = new Map<Id, Linea_Export__c>([
                SELECT Id, Operazione__r.BypassControlli__c, Operazione__r.Fase__c
                FROM Linea_Export__c
                WHERE Id IN :idLinee
            ]);
            List<Tranche_Export__c> ListTranche = new List<Tranche_Export__c>([
                SELECT Id, Linea__c FROM Tranche_Export__c WHERE Linea__c IN :idLinee
            ]);
            if (ListTranche.size() > 0) {
                for (Tranche_Export__c tr : ListTranche) {
                    if (String.isNotBlank(tr.Linea__c)) {
                        idLn.add(tr.Linea__c);
                    }
                }
                for (Tranche_Export__c tranche : (List<Tranche_Export__c>) theNewTranches) {
                    if (
                        mappalinee != null &&
                        mappalinee.size() > 0 &&
                        (mappalinee.get(tranche.Linea__c).Operazione__r.Fase__c == 'Erogata' ||
                         mappalinee.get(tranche.Linea__c).Operazione__r.Fase__c == 'Chiusa Persa') &&
                        !mappalinee.get(tranche.Linea__c).Operazione__r.BypassControlli__c
                    ) {
                        if (theNewTranches.size() > 0) {
                            tranche.addError(
                                'Non è possibile creare una tranche nello stato attuale dell\'operazione'
                            );
                        }
                    }
                }
            }
        }
    }

    override public void onBeforeUpdate() {
        updateTrancheInPoolCheckbox((List<Tranche_Export__c>) Trigger.new, Trigger.oldMap);
        denyChangesOnLastStatusOnUpdate((List<Tranche_Export__c>) Trigger.new);
    }

    public void updateTrancheInPoolCheckbox(
        List<Tranche_Export__c> triggerNew,
        Map<Id, SObject> triggerOldMap
    ) {
        if (triggerOldMap == null) {
            triggerOldMap = new Map<Id, Tranche_Export__c>();
        }
        for (Tranche_Export__c tranche : triggerNew) {
            Tranche_Export__c oldTranche = (Tranche_Export__c) triggerOldMap.get(tranche.Id);
            if (
                tranche.Tranche_in_Pool__c != null &&
                (oldTranche == null || oldTranche.Tranche_in_Pool__c != tranche.Tranche_in_Pool__c)
            ) {
                tranche.Pool__c = tranche.Tranche_in_Pool__c == 'Si' ? true : false;
            }
        }
    }

    public void denyChangesOnLastStatusOnUpdate(List<Tranche_Export__c> theNewTranches) {
        denyChangesOnLastStatusOnUpdate(theNewTranches, Trigger.oldMap);
    }

    /** Overload testabile senza Trigger context. */
    public void denyChangesOnLastStatusOnUpdate(
        List<Tranche_Export__c> theNewTranches,
        Map<Id, SObject> oldMap
    ) {
        List<Id> idLinee = new List<Id>();
        for (Tranche_Export__c tranche : (List<Tranche_Export__c>) theNewTranches) {
            if (String.isNotBlank(tranche.Linea__c)) {
                idLinee.add(tranche.Linea__c);
            }
        }

        if (idLinee.size() > 0) {
            List<Id> idLn = new List<Id>();
            Map<Id, Linea_Export__c> mappalinee = new Map<Id, Linea_Export__c>([
                SELECT Id, Operazione__r.BypassControlli__c, Operazione__r.Fase__c
                FROM Linea_Export__c
                WHERE Id IN :idLinee
            ]);
            List<Tranche_Export__c> ListTranche = new List<Tranche_Export__c>([
                SELECT Id, Linea__c FROM Tranche_Export__c WHERE Linea__c IN :idLinee
            ]);
            if (ListTranche.size() > 0) {
                for (Tranche_Export__c tr : ListTranche) {
                    if (String.isNotBlank(tr.Linea__c)) {
                        idLn.add(tr.Linea__c);
                    }
                }
                for (Tranche_Export__c tranche : (List<Tranche_Export__c>) theNewTranches) {
                    Tranche_Export__c trancheRecordOld = (Tranche_Export__c) oldMap.get(tranche.Id);

                    if (
                        (mappalinee.get(tranche.Linea__c).Operazione__r.Fase__c == 'Erogata' ||
                         mappalinee.get(tranche.Linea__c).Operazione__r.Fase__c == 'Chiusa Persa') &&
                        !mappalinee.get(tranche.Linea__c).Operazione__r.BypassControlli__c
                    ) {
                        Schema.DescribeSObjectResult objectDescribe = Schema.getGlobalDescribe()
                            .get('Tranche_Export__c')
                            .getDescribe();
                        Map<String, Schema.SObjectField> fieldsMap = objectDescribe.fields.getMap();
                        List<String> customFieldNames = new List<String>();

                        for (String fieldName : fieldsMap.keySet()) {
                            Schema.SObjectField field = fieldsMap.get(fieldName);
                            if (field.getDescribe().isCustom()) {
                                customFieldNames.add(field.getDescribe().getName());
                            }
                        }
                        customFieldNames.add('Name');
                        if (customFieldNames.indexOf('BypassControlli__c') > 0) {
                            customFieldNames.remove(customFieldNames.indexOf('BypassControlli__c'));
                        }

                        boolean flagModifiedFields = CDP_Imprese_Trigger_Utils.isModifiedFields(
                            tranche,
                            trancheRecordOld,
                            customFieldNames
                        );

                        if (flagModifiedFields) {
                            tranche.addError(
                                'Non è possibile modificare la tranche quando lo stato attuale dell\'operazione è chiusa persa o erogata'
                            );
                        }
                    }
                }
            }
        }
    }

    override public void onAfterUpdate() {
        syncPoolCollaboration(
            (List<Tranche_Export__c>) Trigger.new,
            (Map<Id, Tranche_Export__c>) Trigger.oldMap
        );
        updateGestioneFicheOnTassoCambioChange(
            (List<Tranche_Export__c>) Trigger.new,
            (Map<Id, Tranche_Export__c>) Trigger.oldMap
        );
    }

    /** Estratto per coverage nei test (senza Trigger context). */
    public void syncPoolCollaboration(
        List<Tranche_Export__c> newTranches,
        Map<Id, Tranche_Export__c> oldMap
    ) {
        Map<Id, Tranche_Export__c> tranchesConGruppoBanca = new Map<Id, Tranche_Export__c>();
        for (Tranche_Export__c tranche : newTranches) {
            Tranche_Export__c oldTranche = (Tranche_Export__c) oldMap.get(tranche.Id);
            if (
                tranche.Gruppo_Banche__c != null &&
                (oldTranche.Gruppo_Banche__c != tranche.Gruppo_Banche__c ||
                 tranche.Importo_totale_finanziamento__c != oldTranche.Importo_totale_finanziamento__c ||
                 tranche.Tasso_di_cambio__c != oldTranche.Tasso_di_cambio__c)
            ) {
                tranchesConGruppoBanca.put(tranche.Gruppo_Banche__c, tranche);
            }
        }

        if (tranchesConGruppoBanca.size() > 0) {
            List<Pool_Collaboration__c> pcList = [
                SELECT
                    Id,
                    Quota_di_partecipazione_partecipante__c,
                    Quota_di_partecipazione_partecipante_2__c,
                    Pool_definitivo__c,
                    Tasso_di_cambio__c
                FROM Pool_Collaboration__c
                WHERE Id IN :tranchesConGruppoBanca.keySet()
            ];
            List<Pool_Collaboration__c> pcListToUpdate = new List<Pool_Collaboration__c>();

            for (Pool_Collaboration__c pc : pcList) {
                Tranche_Export__c currentTranche = tranchesConGruppoBanca.get(pc.Id);
                Tranche_Export__c oldTranche = (Tranche_Export__c) oldMap.get(currentTranche.Id);

                Boolean gruppoBancheCambiato =
                    (oldTranche.Gruppo_Banche__c != currentTranche.Gruppo_Banche__c);
                Boolean haQuotePopolate =
                    (pc.Quota_di_partecipazione_partecipante__c != null ||
                     (pc.Pool_definitivo__c == 'No' &&
                      pc.Quota_di_partecipazione_partecipante_2__c != null));
                Boolean tassoCambiato =
                    (oldTranche.Tasso_di_cambio__c != currentTranche.Tasso_di_cambio__c);
                Boolean tassoDiverso =
                    (pc.Tasso_di_cambio__c != currentTranche.Tasso_di_cambio__c);

                if ((gruppoBancheCambiato || tassoCambiato) && tassoDiverso) {
                    pc.Tasso_di_cambio__c = currentTranche.Tasso_di_cambio__c;
                    pcListToUpdate.add(pc);
                } else if (haQuotePopolate) {
                    pcListToUpdate.add(pc);
                }
            }
            update pcListToUpdate;
        }
    }

    public void updateGestioneFicheOnTassoCambioChange(
        List<Tranche_Export__c> newTranches,
        Map<Id, Tranche_Export__c> oldMap
    ) {
        Map<Id, Decimal> nuovoTassoPerTrancheId = new Map<Id, Decimal>();

        for (Tranche_Export__c tranche : newTranches) {
            Tranche_Export__c oldTranche = (Tranche_Export__c) oldMap.get(tranche.Id);
            if (tranche.Tasso_di_cambio__c != oldTranche.Tasso_di_cambio__c) {
                nuovoTassoPerTrancheId.put(tranche.Id, tranche.Tasso_di_cambio__c);
            }
        }

        if (nuovoTassoPerTrancheId.isEmpty()) {
            return;
        }

        List<Gestione_Fiche_Export__c> fichesToUpdate = new List<Gestione_Fiche_Export__c>();
        for (Gestione_Fiche_Export__c fiche : [
            SELECT Id, Tranche__c, Tasso_di_cambio__c
            FROM Gestione_Fiche_Export__c
            WHERE Tranche__c IN :nuovoTassoPerTrancheId.keySet()
        ]) {
            fichesToUpdate.add(
                new Gestione_Fiche_Export__c(
                    Id = fiche.Id,
                    Tasso_di_cambio__c = nuovoTassoPerTrancheId.get(fiche.Tranche__c)
                )
            );
        }

        if (!fichesToUpdate.isEmpty()) {
            update fichesToUpdate;
        }
    }
}
