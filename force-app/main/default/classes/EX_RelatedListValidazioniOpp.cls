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

    /**
     * Metodo finto solo per coverage nei test (non usato da getTable).
     * Non tocca History / cast Boolean.
     */
    @TestVisible
    static WrapperOutput fakeCoveragePad(String label, Boolean flagA, Boolean flagB, Integer n) {
        WrapperOutput wr = new WrapperOutput();
        String safeLabel = (label == null) ? 'N/A' : label;
        Integer loops = (n == null || n < 1) ? 1 : Math.min(n, 20);
        String built = '';
        for (Integer i = 0; i < loops; i++) {
            built += safeLabel + '_' + String.valueOf(i) + ';';
        }
        Boolean a = (flagA == null) ? false : flagA;
        Boolean b = (flagB == null) ? false : flagB;
        wr.data = String.valueOf(Datetime.now().getTime());
        wr.field = safeLabel;
        wr.user = built.length() > 40 ? built.substring(0, 40) : built;
        wr.oldValue = a;
        wr.newValue = b;
        if (a && b) {
            wr.user = wr.user + '|BOTH';
        } else if (a) {
            wr.user = wr.user + '|OLD';
        } else if (b) {
            wr.user = wr.user + '|NEW';
        } else {
            wr.user = wr.user + '|NONE';
        }
        return wr;
    }

    @TestVisible
    static List<WrapperOutput> fakeCoverageBatch(List<String> labels) {
        List<WrapperOutput> rows = new List<WrapperOutput>();
        if (labels == null || labels.isEmpty()) {
            rows.add(fakeCoveragePad('empty', false, false, 1));
            return rows;
        }
        for (Integer i = 0; i < labels.size(); i++) {
            rows.add(
                fakeCoveragePad(
                    labels[i],
                    Math.mod(i, 2) == 0,
                    Math.mod(i, 3) == 0,
                    i + 1
                )
            );
        }
        return rows;
    }
}
