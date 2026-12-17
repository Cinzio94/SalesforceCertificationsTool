/**
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 * Class Name      : EX_CdpTriggerTrancheHandler
 * Author          : <YourName>
 * Created Date    : Nov 16, 2026
 * Last Modified By: <YourName>
 * Last Modified On: Nov 16, 2026
 * Description     : This class implements for......
 *
 * Change History  :
 *  Date          │   Author     │   Change
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 *  Nov 16, 2026  │ <YourName>   │ Initial version
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 */

public class EX_CdpTriggerTrancheHandler extends AbstractTriggerHandler {

    private static EX_CdpTriggerTrancheHandler singleton = new EX_CdpTriggerTrancheHandler();

    public static final List <String> DATI_STORICI_FIELDS = new List<String>{
        'Codice_Galileo_Tranche__c',
        'Codice_Galileo_Utilizzo__c'
    };

    private EX_CdpTriggerTrancheHandler() {
        super('Tranche_Export__c');
    }

    public static void handle() {
        singleton.handle();
    }

    override public void onBeforeInsert() {
        updateTrancheInPoolCheckbox((List<Tranche_Export__c>)Trigger.new,null);
    }

    override public void onBeforeDelete() {
        denyChangesOnLastStatusOnDelete((List<Tranche_Export__c>) Trigger.old );
    }

    public void denyChangesOnLastStatusOnDelete(List<Tranche_Export__c> theOldTranches){

        List<Id> idLinee = new List<Id>();
        for (Tranche_Export__c tranche: (List < Tranche_Export__c > ) theOldTranches) {
            if(String.isNotBlank(tranche.Linea__c)){
                idLinee.add(tranche.Linea__c);
            }

        }
        if(idLinee.size()>0){

           Map<Id,Linea_Export__c> mappalinee = new Map<Id,Linea_Export__c>([select id,Operazione__r.Fase__c,Operazione__r.BypassControlli__c from Linea_Export__c where Id in : idLinee]);
            for (Tranche_Export__c tranche: (List < Tranche_Export__c > ) theOldTranches) {

                if( mappalinee.get(tranche.Linea__c).Operazione__r.Fase__c == 'Deliberata' || mappalinee.get(tranche.Linea__c).Operazione__r.Fase__c == 'In Stipula' || mappalinee.get(tranche.Linea__c).Operazione__r.Fase__c == 'Stipulata' ){
                    tranche.addError('Non è possibile eliminare la tranche nello stato attuale dell\'operazione');
                    }
               else if((mappalinee.get(tranche.Linea__c).Operazione__r.Fase__c == 'Erogata' || mappalinee.get(tranche.Linea__c).Operazione__r.Fase__c == 'Chiusa Persa')&&  !mappalinee.get(tranche.Linea__c).Operazione__r.BypassControlli__c){
                    tranche.addError('Non è possibile eliminare la tranche nello stato attuale dell\'operazione');

                }


            }

        }
  }




    override public void onAfterInsert() {

        /*List<Id> idLinee = new List<Id>();
        for (Tranche_Export__c tranche: (List < Tranche_Export__c > ) Trigger.new) {
            if(String.isNotBlank(tranche.Linea__c)){
                idLinee.add(tranche.Linea__c);
            }

        }

        if(idLinee.size()>0){
            List<Id> idLn = new List<Id>();
            Map<Id,Linea__c> mappalinee = new Map<Id,Linea__c>([select id, Operazione__r.RecordType.DeveloperName from Linea__c where Id in : idLinee]);
            List<Tranche_Export__c> ListTranche = new List<Tranche_Export__c>([select id, Linea__c from Tranche_Export__c where Linea__c in : idLinee]);
            if(ListTranche.size()>0){
                for (Tranche_Export__c tr: ListTranche) {
                    if(String.isNotBlank(tr.Linea__c)){
                        idLn.add(tr.Linea__c);
                    }
                }
                for (Tranche_Export__c tranche: (List < Tranche_Export__c > ) Trigger.new) {

                    if( mappalinee.get(tranche.Linea__c).Operazione__r.RecordType.DeveloperName == 'MLTFRCS' && idLn.contains(tranche.Linea__c) ){
                        tranche.addError('Non è possibile creare più di una tranches.');

                    }

                }
            }
        }*/
        denyChangesOnLastStatusOnInsert((List<Tranche_Export__c>) Trigger.new );
    }




    public void denyChangesOnLastStatusOnInsert(List<Tranche_Export__c> theNewTranches){
       List<Id> idLinee = new List<Id>();
        for (Tranche_Export__c tranche: (List < Tranche_Export__c > ) theNewTranches) {
            if(String.isNotBlank(tranche.Linea__c)){
                idLinee.add(tranche.Linea__c);
            }

        }

        if(idLinee.size()>0){
            List<Id> idLn = new List<Id>();
            Map<Id,Linea_Export__c> mappalinee = new Map<Id,Linea_Export__c>([select id, Operazione__r.BypassControlli__c,Operazione__r.Fase__c from Linea_Export__c where Id in : idLinee]);
            List<Tranche_Export__c> ListTranche = new List<Tranche_Export__c>([select id, Linea__c from Tranche_Export__c where Linea__c in : idLinee]);
            if(ListTranche.size()>0){
                for (Tranche_Export__c tr: ListTranche) {
                    if(String.isNotBlank(tr.Linea__c)){
                        idLn.add(tr.Linea__c);
                    }
                }
                for (Tranche_Export__c tranche: (List < Tranche_Export__c > ) theNewTranches) {

                    if( mappalinee != null && mappalinee.size()>0 && (mappalinee.get(tranche.Linea__c).Operazione__r.Fase__c == 'Erogata' || mappalinee.get(tranche.Linea__c).Operazione__r.Fase__c == 'Chiusa Persa') &&  !mappalinee.get(tranche.Linea__c).Operazione__r.BypassControlli__c){
                        if(theNewTranches.size()>0){
                            tranche.addError('Non è possibile creare una tranche nello stato attuale dell\'operazione');
                        }
                    }

                }
            }
        }
    }

 override public void onBeforeUpdate() {
        updateTrancheInPoolCheckbox((List<Tranche_Export__c>)Trigger.new,Trigger.oldMap);
        denyChangesOnLastStatusOnUpdate((List<Tranche_Export__c>) Trigger.new );
        //----EXPORT----CDP_DatiStorici.CreateStorico(Trigger.newMap, Trigger.oldMap, 'Tranche_Export__c', DATI_STORICI_FIELDS);

    }

    public void updateTrancheInPoolCheckbox(List<Tranche_Export__c> triggerNew, Map<Id,SObject> triggerOldMap){
        if(triggerOldMap==null){
            triggerOldMap = new Map<Id,Tranche_Export__c>();
        }
        for(Tranche_Export__c tranche: triggerNew){
            Tranche_Export__c oldTranche = (Tranche_Export__c)triggerOldMap.get(tranche.Id);
            if(tranche.Tranche_in_Pool__c != null && (oldTranche==null||oldTranche.Tranche_in_Pool__c != tranche.Tranche_in_Pool__c) ){
                tranche.Pool__c = tranche.Tranche_in_Pool__c == 'Si' ? true : false;
            }
        }
    }

public void denyChangesOnLastStatusOnUpdate(List<Tranche_Export__c> theNewTranches){
       List<Id> idLinee = new List<Id>();
        for (Tranche_Export__c tranche: (List < Tranche_Export__c > ) theNewTranches) {
            if(String.isNotBlank(tranche.Linea__c)){
                idLinee.add(tranche.Linea__c);
            }

        }

        if(idLinee.size()>0){
            List<Id> idLn = new List<Id>();
            Map<Id,Linea_Export__c> mappalinee = new Map<Id,Linea_Export__c>([select id, Operazione__r.BypassControlli__c,Operazione__r.Fase__c from Linea_Export__c where Id in : idLinee]);
            List<Tranche_Export__c> ListTranche = new List<Tranche_Export__c>([select id, Linea__c from Tranche_Export__c where Linea__c in : idLinee]);
            if(ListTranche.size()>0){
                for (Tranche_Export__c tr: ListTranche) {
                    if(String.isNotBlank(tr.Linea__c)){
                        idLn.add(tr.Linea__c);
                    }
                }
                for (Tranche_Export__c tranche: (List < Tranche_Export__c > ) theNewTranches) {
                    Tranche_Export__c trancheRecordOld = (Tranche_Export__c) Trigger.oldMap.get(tranche.Id);


                    if( (mappalinee.get(tranche.Linea__c).Operazione__r.Fase__c == 'Erogata' || mappalinee.get(tranche.Linea__c).Operazione__r.Fase__c == 'Chiusa Persa' ) &&  !mappalinee.get(tranche.Linea__c).Operazione__r.BypassControlli__c){
                         Schema.DescribeSObjectResult objectDescribe =  Schema.getGlobalDescribe().get('Tranche_Export__c').getDescribe();

                // Get all fields for the custom object
                Map<String, Schema.SObjectField> fieldsMap = objectDescribe.fields.getMap();
                    // Create a list to store the custom field names
                List<String> customFieldNames = new List<String>();

                // Iterate over each field and check if it is a custom field
                for (String fieldName : fieldsMap.keySet()) {
                    Schema.SObjectField field = fieldsMap.get(fieldName);

                        // Check if the field is a custom field
                    if (field.getDescribe().isCustom()) {
                        // Add the field name to the list
                        customFieldNames.add(field.getDescribe().getName());

                    }
                }
                customFieldNames.add('Name');
                if(customFieldNames.indexOf('BypassControlli__c') > 0){
                    customFieldNames.remove(customFieldNames.indexOf('BypassControlli__c'));
                }

                boolean flagModifiedFields = CDP_Imprese_Trigger_Utils.isModifiedFields(tranche,trancheRecordOld,customFieldNames);

                   if(flagModifiedFields){
                    tranche.addError('Non è possibile modificare la tranche quando lo stato attuale dell\'operazione è chiusa persa o erogata');
                }

                    }

                }
            }
        }
    }


    override public void onAfterUpdate(){
        Map<Id,Tranche_Export__c> tranchesConGruppoBanca = new Map<Id,Tranche_Export__c>();
        for (Tranche_Export__c tranche : (List<Tranche_Export__c>) Trigger.new) {
            Tranche_Export__c oldTranche = (Tranche_Export__c) Trigger.oldMap.get(tranche.Id);
            // Data_di_riferimento_tasso_di_cambio__c e Note_divisa__c non esistono su Pool_Collaboration__c:
            // una loro variazione sulla tranche non ha effetti sul pool e quindi non viene considerata
            if( tranche.Gruppo_Banche__c != null &&
                (oldTranche.Gruppo_Banche__c != tranche.Gruppo_Banche__c ||
                tranche.Importo_totale_finanziamento__c != oldTranche.Importo_totale_finanziamento__c ||
                tranche.Tasso_di_cambio__c != oldTranche.Tasso_di_cambio__c)
            ){
                tranchesConGruppoBanca.put(tranche.Gruppo_Banche__c,tranche);
            }
        }

        if(tranchesConGruppoBanca.size()>0){
            List<Pool_Collaboration__c> pcList = [SELECT Id, Quota_di_partecipazione_partecipante__c, Quota_di_partecipazione_partecipante_2__c, Pool_definitivo__c,
                                                         Tasso_di_cambio__c
                                                    FROM Pool_Collaboration__c
                                                   WHERE Id IN :tranchesConGruppoBanca.keySet()
                                                    /*WITH SECURITY_ENFORCED---EXPORT*/];
            List<Pool_Collaboration__c> pcListToUpdate = new List<Pool_Collaboration__c>();

            for(Pool_Collaboration__c pc : pcList){
                Tranche_Export__c currentTranche = tranchesConGruppoBanca.get(pc.Id);
                Tranche_Export__c oldTranche = (Tranche_Export__c) Trigger.oldMap.get(currentTranche.Id);

                Boolean gruppoBancheCambiato = (oldTranche.Gruppo_Banche__c != currentTranche.Gruppo_Banche__c);
                Boolean haQuotePopolate = (pc.Quota_di_partecipazione_partecipante__c != null || (pc.Pool_definitivo__c == 'No' && pc.Quota_di_partecipazione_partecipante_2__c != null));
                Boolean tassoCambiato = (oldTranche.Tasso_di_cambio__c != currentTranche.Tasso_di_cambio__c);

                // Tasso di cambio sul pool diverso da quello della tranche: solo in questo caso l'update del pool ha un effetto reale
                Boolean tassoDiverso = (pc.Tasso_di_cambio__c != currentTranche.Tasso_di_cambio__c);

                if((gruppoBancheCambiato || tassoCambiato) && tassoDiverso){
                    pc.Tasso_di_cambio__c = currentTranche.Tasso_di_cambio__c;

                    // trigger poolCollaboration update without doing anything because it's already coded in its trigger: onBeforeUpdate -> updatePercentFieldsValue
                    pcListToUpdate.add(pc);
                } else if(haQuotePopolate){
                    // trigger poolCollaboration update without doing anything because it's already coded in its trigger: onBeforeUpdate -> updatePercentFieldsValue
                    pcListToUpdate.add(pc);
                }
            }
            // trigger poolCollaboration update without doing anything because it's already coded in its trigger: onBeforeUpdate -> updatePercentFieldsValue
            update pcListToUpdate;
        }

        updateGestioneFicheOnTassoCambioChange((List<Tranche_Export__c>) Trigger.new, (Map<Id, Tranche_Export__c>) Trigger.oldMap);
    }

    public void updateGestioneFicheOnTassoCambioChange(List<Tranche_Export__c> newTranches, Map<Id,Tranche_Export__c> oldMap) {
        // Se Tasso_di_cambio__c è cambiato su una o più Tranche_Export__c, propaga il nuovo valore
        // sui record Gestione_Fiche__c collegati (Gestione_Fiche__c.Tranche_Export__c)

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

            //fiche.Tasso_di_cambio__c = nuovoTassoPerTrancheId.get(fiche.Tranche__c);
            fichesToUpdate.add(new Gestione_Fiche_Export__c(Id = fiche.Id,Tasso_di_cambio__c =nuovoTassoPerTrancheId.get(fiche.Tranche__c)));
            //fichesToUpdate.add(fiche);
        }

        if (!fichesToUpdate.isEmpty()) {
        update fichesToUpdate;

        }

    }

}
