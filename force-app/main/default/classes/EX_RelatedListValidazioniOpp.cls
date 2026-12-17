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
            output.add(
                mapHistoryValues(
                    ch.CreatedDate,
                    ch.Field,
                    ch.CreatedBy.Name,
                    ch.OldValue,
                    ch.NewValue
                )
            );
        }
        return output;
    }

    /**
     * Mockup/test: stessa logica del mapping History → WrapperOutput.
     * Serve per coverage unitaria (Field History non si crea nei test Apex).
     */
    @TestVisible
    static WrapperOutput mapHistoryValues(
        Datetime createdDate,
        String fieldLabel,
        String userName,
        Object oldValue,
        Object newValue
    ) {
        WrapperOutput wr = new WrapperOutput();
        wr.data = ''+DateTime.newInstanceGmt(
            (Integer)createdDate.year(),
            (Integer)createdDate.month(),
            (Integer)createdDate.day(),
            (Integer)createdDate.hour(),
            (Integer)createdDate.minute(),
            (Integer)createdDate.second()
        );
        wr.field = fieldLabel;
        wr.user = userName;
        wr.oldValue = (Boolean) oldValue;
        wr.newValue = (Boolean) newValue;
        return wr;
    }
}
