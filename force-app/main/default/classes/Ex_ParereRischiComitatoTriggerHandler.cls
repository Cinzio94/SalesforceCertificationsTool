/**
 * Handler Parere_Rischi_Export__c / Comitato.
 * Fix coverage:
 *  - Fase: confronto case-insensitive (org: "Chiusa persa")
 *  - beforeInsert: confronta DeveloperName con mappe DEV (prima Name vs DevName non matchavano mai)
 */
public class Ex_ParereRischiComitatoTriggerHandler extends AbstractTriggerHandler {
    private static Ex_ParereRischiComitatoTriggerHandler singleton = new Ex_ParereRischiComitatoTriggerHandler();

    private Ex_ParereRischiComitatoTriggerHandler() {
        super('Parere_Rischi_Export__c');
    }

    public static void handle() {
        singleton.handle();
    }

    override
    public void onBeforeInsert() {
        beforeInsert();
    }

    // Parere_Rischi_Export__c RT Name => Operazione_Export__c RT Name
    public static Map<String, String> PR_OPT_RECORDTYPES = new Map<String, String>{
        'CRV Export Financing' => 'Export Financing'
    };

    // Parere_Rischi_Export__c RT DeveloperName => Operazione_Export__c RT DeveloperName
    public static Map<String, String> PR_OPT_RECORDTYPESDEV = new Map<String, String>{
        'CRV_Export_Financing' => 'Export_Financing'
    };

    public static Set<String> MLT_BEI_OPT_RECORDTYPES = new Set<String>{
        'Export Financing'
    };

    public static Set<String> MLT_BEI_OPT_RECORDTYPESDEV = new Set<String>{
        'Export_Financing'
    };

    private static Boolean isFinalFase(String fase) {
        if (String.isBlank(fase)) {
            return false;
        }
        return fase.equalsIgnoreCase('Erogata') || fase.equalsIgnoreCase('Chiusa Persa');
    }

    public static void beforeInsert() {
        Map<Id, Schema.RecordTypeInfo> rtMap =
            Parere_Rischi_Export__c.sObjectType.getDescribe().getRecordTypeInfosById();
        final List<Parere_Rischi_Export__c> triggerNew = Trigger.new;
        Map<Id, Parere_Rischi_Export__c> parereRischiList = new Map<Id, Parere_Rischi_Export__c>();

        for (Parere_Rischi_Export__c pr : triggerNew) {
            parereRischiList.put(pr.Operazione_Export__c, pr);
        }

        List<Operazione_Export__c> ocList = [
            SELECT Id, RecordType.Name, RecordType.DeveloperName
            FROM Operazione_Export__c
            WHERE Id IN :parereRischiList.keySet()
        ];

        for (Operazione_Export__c oc : ocList) {
            Parere_Rischi_Export__c parereRischi = parereRischiList.get(oc.Id);
            Schema.RecordTypeInfo prRti = rtMap.get(parereRischi.RecordTypeId);
            if (prRti == null) {
                continue;
            }
            String expectedOptDev = PR_OPT_RECORDTYPESDEV.get(prRti.getDeveloperName());
            // Solo Operazione MLT/BEI Export: confronta DeveloperName (non Name vs DevName)
            if (
                MLT_BEI_OPT_RECORDTYPESDEV.contains(oc.RecordType.DeveloperName)
                && expectedOptDev != null
                && expectedOptDev != oc.RecordType.DeveloperName
            ) {
                parereRischi.addError(
                    'Il record type inserito non è valido: creare un nuovo Parere Rischi/Comitato inserendo il record type corretto.'
                );
            }
        }
    }

    override
    public void onBeforeDelete() {
        denyChangesOnLastStatusOnDelete((List<Parere_Rischi_Export__c>) Trigger.old);
    }

    override
    public void onBeforeUpdate() {
        denyChangesOnLastStatusOnUpdate((List<Parere_Rischi_Export__c>) Trigger.new);
    }

    override
    public void onAfterInsert() {
        denyChangesOnLastStatusOnInsert((List<Parere_Rischi_Export__c>) Trigger.new);
    }

    public void denyChangesOnLastStatusOnUpdate(List<Parere_Rischi_Export__c> theNewLines) {
        List<Id> parereRecordList = new List<Id>();
        for (Parere_Rischi_Export__c parereRecord : theNewLines) {
            parereRecordList.add(parereRecord.Id);
        }

        Map<Id, Parere_Rischi_Export__c> mappaparere;
        if (!parereRecordList.isEmpty()) {
            mappaparere = new Map<Id, Parere_Rischi_Export__c>([
                SELECT Id, Operazione_Export__r.Fase__c
                FROM Parere_Rischi_Export__c
                WHERE Id IN :parereRecordList
            ]);
        }

        for (Parere_Rischi_Export__c parereRecord : theNewLines) {
            Parere_Rischi_Export__c parereRecordOld =
                (Parere_Rischi_Export__c) Trigger.oldMap.get(parereRecord.Id);
            if (
                mappaparere == null
                || !mappaparere.containsKey(parereRecord.Id)
                || !isFinalFase(mappaparere.get(parereRecord.Id).Operazione_Export__r.Fase__c)
            ) {
                continue;
            }

            Schema.DescribeSObjectResult objectDescribe =
                Schema.getGlobalDescribe().get('Parere_Rischi_Export__c').getDescribe();
            Map<String, Schema.SObjectField> fieldsMap = objectDescribe.fields.getMap();
            List<String> customFieldNames = new List<String>();
            for (String fieldName : fieldsMap.keySet()) {
                Schema.SObjectField field = fieldsMap.get(fieldName);
                if (field.getDescribe().isCustom()) {
                    customFieldNames.add(field.getDescribe().getName());
                }
            }
            customFieldNames.add('Name');
            Integer bypassIdx = customFieldNames.indexOf('BypassControlli__c');
            if (bypassIdx >= 0) {
                customFieldNames.remove(bypassIdx);
            }

            Boolean flagModifiedFields = CDP_Imprese_Trigger_Utils.isModifiedFields(
                parereRecord,
                parereRecordOld,
                customFieldNames
            );
            if (flagModifiedFields) {
                parereRecord.addError(
                    'Non è possibile modificare il record parere / comitato nello stato attuale dell\'operazione.'
                );
            }
        }
    }

    public void denyChangesOnLastStatusOnInsert(List<Parere_Rischi_Export__c> theNewParere) {
        List<Id> parereRecordList = new List<Id>();
        for (Parere_Rischi_Export__c parereRecord : theNewParere) {
            parereRecordList.add(parereRecord.Id);
        }

        Map<Id, Parere_Rischi_Export__c> mappaparere;
        if (!parereRecordList.isEmpty()) {
            mappaparere = new Map<Id, Parere_Rischi_Export__c>([
                SELECT Id, Operazione_Export__r.Fase__c
                FROM Parere_Rischi_Export__c
                WHERE Id IN :parereRecordList
            ]);
        }

        for (Parere_Rischi_Export__c parereRecord : theNewParere) {
            if (
                mappaparere != null
                && mappaparere.containsKey(parereRecord.Id)
                && isFinalFase(mappaparere.get(parereRecord.Id).Operazione_Export__r.Fase__c)
            ) {
                parereRecord.addError(
                    'Non è possibile creare il record parere / comitato nello stato attuale dell\'operazione.'
                );
            }
        }
    }

    public void denyChangesOnLastStatusOnDelete(List<Parere_Rischi_Export__c> theOldParere) {
        List<Id> parereRecordList = new List<Id>();
        for (Parere_Rischi_Export__c parereRecord : theOldParere) {
            parereRecordList.add(parereRecord.Id);
        }

        Map<Id, Parere_Rischi_Export__c> mappaparere;
        if (!parereRecordList.isEmpty()) {
            mappaparere = new Map<Id, Parere_Rischi_Export__c>([
                SELECT Id, Operazione_Export__r.Fase__c
                FROM Parere_Rischi_Export__c
                WHERE Id IN :parereRecordList
            ]);
        }

        for (Parere_Rischi_Export__c parereRecord : theOldParere) {
            if (
                mappaparere != null
                && mappaparere.containsKey(parereRecord.Id)
                && isFinalFase(mappaparere.get(parereRecord.Id).Operazione_Export__r.Fase__c)
            ) {
                parereRecord.addError(
                    'Non è possibile eliminare il record parere / comitato nello stato attuale dell\'operazione.'
                );
            }
        }
    }
}
