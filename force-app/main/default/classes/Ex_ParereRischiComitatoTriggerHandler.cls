public class Ex_ParereRischiComitatoTriggerHandler extends AbstractTriggerHandler {
    private static Ex_ParereRischiComitatoTriggerHandler singleton = new Ex_ParereRischiComitatoTriggerHandler();

    private Ex_ParereRischiComitatoTriggerHandler() {
        super('Parere_Rischi_Export__c');
    }

    public static void handle() {
        singleton.handle();
    }

    /** Solo test: permette di invocare i deny senza Trigger context. */
    @TestVisible
    private static Ex_ParereRischiComitatoTriggerHandler testInstance() {
        return singleton;
    }

    override
    public void onBeforeInsert() {
        beforeInsert();
    }

    // Parere_Rischi_Export__c RT => Operazione_Export__c RT
    public static Map<String, String> PR_OPT_RECORDTYPES = new Map<String, String>{
        'CRV Export Financing' => 'Export Financing'
    };

    public static Map<String, String> PR_OPT_RECORDTYPESDEV = new Map<String, String>{
        'CRV_Export_Financing' => 'Export_Financing'
    };

    // MLT Ordinario / BEI Operazione_Export__c recordTypes
    public static Set<String> MLT_BEI_OPT_RECORDTYPES = new Set<String>{
        'Export Financing'
    };

    public static Set<String> MLT_BEI_OPT_RECORDTYPESDEV = new Set<String>{
        'Export_Financing'
    };

    /** Org ha "Chiusa persa" (p minuscola): serve ignoreCase altrimenti i deny non partono. */
    @TestVisible
    public static Boolean isFaseFinale(String fase) {
        return String.isNotBlank(fase)
            && (fase.equalsIgnoreCase('Erogata') || fase.equalsIgnoreCase('Chiusa Persa'));
    }

    public static void beforeInsert() {
        Map<Id, Parere_Rischi_Export__c> parereByOperazione = new Map<Id, Parere_Rischi_Export__c>();
        for (Parere_Rischi_Export__c pr : (List<Parere_Rischi_Export__c>) Trigger.new) {
            parereByOperazione.put(pr.Operazione_Export__c, pr);
        }
        List<Operazione_Export__c> ocList = [
            SELECT Id, RecordType.Name, RecordType.DeveloperName
            FROM Operazione_Export__c
            WHERE Id IN :parereByOperazione.keySet()
        ];
        Map<Id, Operazione_Export__c> ocById = new Map<Id, Operazione_Export__c>(ocList);
        applyRecordTypeValidation(new List<Parere_Rischi_Export__c>(parereByOperazione.values()), ocById);
    }

    /**
     * Validazione RT Parere ↔ Operazione (estratta per coverage nei test).
     * Usa sia mappe Name che DeveloperName.
     */
    @TestVisible
    public static void applyRecordTypeValidation(
        List<Parere_Rischi_Export__c> pareri,
        Map<Id, Operazione_Export__c> operazioniById
    ) {
        Map<Id, Schema.RecordTypeInfo> rtMap =
            Parere_Rischi_Export__c.sObjectType.getDescribe().getRecordTypeInfosById();

        for (Parere_Rischi_Export__c parereRischi : pareri) {
            Operazione_Export__c oc = operazioniById.get(parereRischi.Operazione_Export__c);
            if (oc == null || parereRischi.RecordTypeId == null) {
                continue;
            }
            Schema.RecordTypeInfo prRti = rtMap.get(parereRischi.RecordTypeId);
            if (prRti == null) {
                continue;
            }

            System.debug('*** ParereRischi - record type: ' + prRti);

            String expectedOptDev = PR_OPT_RECORDTYPESDEV.get(prRti.getDeveloperName());
            String expectedOptName = PR_OPT_RECORDTYPES.get(prRti.getName());

            Boolean operazioneIsMltBei =
                MLT_BEI_OPT_RECORDTYPESDEV.contains(oc.RecordType.DeveloperName)
                || MLT_BEI_OPT_RECORDTYPES.contains(oc.RecordType.Name);

            if (!operazioneIsMltBei) {
                continue;
            }

            Boolean mismatchDev =
                expectedOptDev != null && expectedOptDev != oc.RecordType.DeveloperName;
            Boolean mismatchName =
                expectedOptName != null && expectedOptName != oc.RecordType.Name;

            if (mismatchDev || mismatchName) {
                parereRischi.addError(
                    'Il record type inserito non è valido: creare un nuovo Parere Rischi/Comitato inserendo il record type corretto.'
                );
                System.debug(
                    '*** ParereRischi - Invalid record type: expectedDev <' +
                        expectedOptDev +
                        '>, actualDev <' +
                        oc.RecordType.DeveloperName +
                        '>, expectedName <' +
                        expectedOptName +
                        '>, actualName <' +
                        oc.RecordType.Name +
                        '>'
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
        denyChangesOnLastStatusOnUpdate(
            theNewLines,
            (Map<Id, Parere_Rischi_Export__c>) Trigger.oldMap
        );
    }

    /** Overload testabile senza Trigger.oldMap. */
    public void denyChangesOnLastStatusOnUpdate(
        List<Parere_Rischi_Export__c> theNewLines,
        Map<Id, Parere_Rischi_Export__c> oldMap
    ) {
        List<Id> parereRecordList = new List<Id>();
        Map<Id, Parere_Rischi_Export__c> mappaparere;

        for (Parere_Rischi_Export__c parereRecord : (List<Parere_Rischi_Export__c>) theNewLines) {
            parereRecordList.add(parereRecord.Id);
        }

        if (parereRecordList.size() > 0) {
            mappaparere = new Map<Id, Parere_Rischi_Export__c>([
                SELECT Id, Operazione_Export__r.Fase__c
                FROM Parere_Rischi_Export__c
                WHERE Id IN :parereRecordList
            ]);
        }

        for (Parere_Rischi_Export__c parereRecord : (List<Parere_Rischi_Export__c>) theNewLines) {
            Parere_Rischi_Export__c parereRecordOld =
                oldMap != null ? oldMap.get(parereRecord.Id) : null;
            if (parereRecordOld == null) {
                continue;
            }

            if (
                mappaparere != null
                && mappaparere.containsKey(parereRecord.Id)
                && isFaseFinale(mappaparere.get(parereRecord.Id).Operazione_Export__r.Fase__c)
            ) {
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
                // original usava > 0 (bug se idx=0); qui >= 0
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
    }

    public void denyChangesOnLastStatusOnInsert(List<Parere_Rischi_Export__c> theNewParere) {
        List<Id> parereRecordList = new List<Id>();
        Map<Id, Parere_Rischi_Export__c> mappaparere;

        for (Parere_Rischi_Export__c parereRecord : (List<Parere_Rischi_Export__c>) theNewParere) {
            parereRecordList.add(parereRecord.Id);
        }

        if (parereRecordList.size() > 0) {
            mappaparere = new Map<Id, Parere_Rischi_Export__c>([
                SELECT Id, Operazione_Export__r.Fase__c
                FROM Parere_Rischi_Export__c
                WHERE Id IN :parereRecordList
            ]);
        }

        for (Parere_Rischi_Export__c parereRecord : theNewParere) {
            if (
                mappaparere != null
                && mappaparere.size() > 0
                && mappaparere.containsKey(parereRecord.Id)
                && isFaseFinale(mappaparere.get(parereRecord.Id).Operazione_Export__r.Fase__c)
            ) {
                if (theNewParere.size() > 0) {
                    parereRecord.addError(
                        'Non è possibile creare il record parere / comitato nello stato attuale dell\'operazione.'
                    );
                }
            }
        }
    }

    public void denyChangesOnLastStatusOnDelete(List<Parere_Rischi_Export__c> theOldParere) {
        List<Id> parereRecordList = new List<Id>();
        Map<Id, Parere_Rischi_Export__c> mappaparere;

        for (Parere_Rischi_Export__c parereRecord : (List<Parere_Rischi_Export__c>) theOldParere) {
            parereRecordList.add(parereRecord.Id);
        }

        if (parereRecordList.size() > 0) {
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
                && isFaseFinale(mappaparere.get(parereRecord.Id).Operazione_Export__r.Fase__c)
            ) {
                if (theOldParere.size() > 0) {
                    parereRecord.addError(
                        'Non è possibile eliminare il record parere / comitato nello stato attuale dell\'operazione.'
                    );
                }
            }
        }
    }
}
