public without sharing class EX_RelatedListValidazioniOpp {

    public class WrapperOutput {
        @AuraEnabled public String data = '';
        @AuraEnabled public String field = '';
        @AuraEnabled public String user = '';
        @AuraEnabled public Boolean oldValue = false;
        @AuraEnabled public Boolean newValue = false;
    }

    @AuraEnabled
    public static List<WrapperOutput> getTable(Id oppId, Boolean reduce, String fieldName_tracking) {
        List<String> fieldNametracking = fieldName_tracking.split(',');
        System.debug('EX_RelatedListValidazioniOpp - getTable - fieldNametracking: '+ fieldNametracking);
        List<WrapperOutput> output = new List<WrapperOutput>();
        List<Operazione_Export__History > listHistory = new List<Operazione_Export__History >();
        if(reduce) {
            listHistory = [
                SELECT Id, CreatedBy.Name, CreatedDate, tolabel(Field), OldValue, NewValue 
                FROM Operazione_Export__History  
                WHERE ParentId = :oppId AND DataType= 'Boolean' AND Field IN : fieldNametracking
                ORDER BY CreatedDate DESC
                LIMIT 10
            ];
        } else {
            listHistory = [
                SELECT Id, CreatedBy.Name, CreatedDate, tolabel(Field), OldValue, NewValue 
                FROM Operazione_Export__History  
                WHERE ParentId = :oppId AND DataType= 'Boolean' AND Field IN : fieldNametracking
                ORDER BY CreatedDate DESC
            ];
        }
                System.debug('EX_RelatedListValidazioniOpp - gethistory: '+ listHistory);
        for(Operazione_Export__History ch : listHistory) {
            WrapperOutput wr = new WrapperOutput();
            wr.data = ''+DateTime.newInstanceGmt((Integer)ch.CreatedDate.year(), (Integer) ch.CreatedDate.month(), (Integer) ch.CreatedDate.day(), (Integer)ch.CreatedDate.hour(), (Integer)ch.CreatedDate.minute(), (Integer)ch.CreatedDate.second());
            wr.field = ch.Field;
            wr.user = ch.CreatedBy.Name;
            wr.oldValue = (Boolean) ch.OldValue;
            wr.newValue = (Boolean) ch.NewValue;
            output.add(wr);
        }
        return output;        
    }

}
