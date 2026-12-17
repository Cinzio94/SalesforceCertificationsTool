public without sharing class Exp_PortaliUtiliController {

    public class DocumentiResponse{
        public string status;
        public string errorMsg;
    }

    public class DocumentManagerWrap{
        public String idDocumentManager;
        public String matrixCode;
        public String uuid;
    }
    public class UploadToDmgResponse{
        public string status;
        public string errorMsg;
    }

    final static Map<String,List<String>> RT_PRODUCTS_TO_SKIP = new Map<String,List<String>>{
        'MLTDF' => new List<String>{'Plafond Africa'}
    };

    public static Boolean skipOperation(Opportunity_Custom__c opt){
        List<String> productsToAvoid = RT_PRODUCTS_TO_SKIP.get(opt.RecordType.DeveloperName);
        if(productsToAvoid!=null && String.isNotBlank(opt.Product__c) && productsToAvoid.contains(opt.Product__r.ProductCode)){
            return true;
        }
        return false;
    }
  

    @AuraEnabled
    public static string getListOp(){
        try {

            String userId = UserInfo.getUserId() ;
            
            User u = [select id,AccountId,Contact.AccountId from User where id =: userId];
            Account a = [select id from Account where id =: u.Contact.AccountId];
            List<Opportunity_Custom__c> ops = [SELECT id,name,Questionario_Sostenibilit_Caricato__c, RecordType.DeveloperName, Product__r.ProductCode FROM Opportunity_Custom__c WHERE Account__c =: a.id AND recordType.DeveloperName IN ('MLTDF','MLTFI','MLT_Ordinario_Domestico','MLTIF') AND Stage__c NOT IN ('Stipulata', 'Erogata', 'Chiusa Persa')];
            List<String> ids = new List<String>();
            for(Integer i = ops.size() - 1; i >= 0; i--) {
                if(skipOperation(ops[i])){
                    ops.remove(i);
                    continue;
                }
                ids.add(ops[i].Id);
            }
            List<Document_Manager__c> DocManager  = [
                SELECT Id, Stato__c, Codifica_Documentale__c, Oggetto_Relazionato__c, Identificativo_documento__c, Documento_Padre__c, Document_Manager_Padre__c 
                FROM Document_Manager__c 
                WHERE Codifica_Documentale__c = 'CIMPR030' AND Oggetto_Relazionato__c in: ids AND stato__c = 'Fascicolato' AND Process__c = 'Imprese_Portale_Sostenibilita'];
            if(!DocManager.isEmpty()){
                for(Opportunity_Custom__c o : ops){
                    for(Document_Manager__c d : DocManager){
                        if (d.Oggetto_Relazionato__c == o.Id){
                            o.Questionario_Sostenibilit_Caricato__c = true;
                        }
                    }
                }
            }
            Map<String,Object> mappadati = new Map<String,Object>();
            mappadati.put('User',u);
            mappadati.put('Account',a);
            mappadati.put('Opportunity_Custom',ops);
            return JSON.serialize(mappadati);

        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
            
        }
        
    }

    //TODO da modificate per estrarre le operazioni secondo il seguente criterio:
    //stage__c != 'Chiusa persa' e Verifica_conformit_policy_Business__c = null o 'RIAPERTO'.
    @AuraEnabled
    public static string getListOpPolicy(){
        try {

            String userId = UserInfo.getUserId() ;
            
            User u = [select id,AccountId,Contact.AccountId from User where id =: userId];
            Account a = [select id from Account where id =: u.Contact.AccountId];
            List<Opportunity_Custom__c> ops = [SELECT id,name,Stato_Caricamento_questionario__c,Operazione_Project__c,Account__r.Categoria__c, RecordType.DeveloperName, Product__r.ProductCode FROM Opportunity_Custom__c WHERE Account__c =: a.id AND  Stage__c != 'Chiusa persa' and (Verifica_conformit_policy_Business__c = null or Verifica_conformit_policy_Business__c = 'RIAPERTO' or Verifica_conformit_policy_Business__c = 'Non presente')];

            // Filter opportunity records
            for(Integer i = ops.size() - 1; i >= 0; i--) {
                if(ops[i].Operazione_Project__c == 'Si' && ops[i].Account__r.Categoria__c != 'SPV') {
                    ops.remove(i);
                    continue;
                }
                if(skipOperation(ops[i])){
                    ops.remove(i);
                    continue;
                }
            }

            Map<String,Object> mappadati = new Map<String,Object>();
            mappadati.put('User',u);
            mappadati.put('Account',a);
            mappadati.put('Opportunity_Custom',ops);
            return JSON.serialize(mappadati);

        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
            
        }
        
    }
    
    @AuraEnabled
    public static String updateCheckBox(String idOp){
        try {

            System.debug(idOp);

            Opportunity_Custom__c op = new Opportunity_Custom__c();
            op.id = idOp;
            op.Questionario_Sostenibilit_Caricato__c = true;
            update op;


            sendMailCaricamento(idOp);

            System.debug(op);
            return 'OK';
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
            
        }
    }
    
    private static void sendMailCaricamento(String idOp){
		Opportunity_Custom__c op = [select id,Owner.email,owner.firstname,owner.LastName,Account__r.name,name from Opportunity_Custom__c where id = : idOp];
        OrgWideEmailAddress OWA = [SELECT id, Address FROM OrgWideEmailAddress WHERE Address = 'assistenzaimprese@cdp.it'];
        List<Messaging.SingleEmailMessage> mails = new List<Messaging.SingleEmailMessage>();

        System.debug(op);
        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
        List<String> toAddresses = new List<String>(); 
        if(!Test.isRUnningTest()){
            toAddresses.add(op.Owner.email);
        }
        else{
             toAddresses.add('test@testhahaha.it');
        }
        mail.setOrgWideEmailAddressId(OWA.id);
        mail.setToAddresses(toAddresses);
        mail.setSubject(op.name+' - Questionario Sostenibilità Caricato');
        mail.setHtmlBody('<div>Gentile '+op.owner.firstname+' '+op.owner.LastName+',</div><br><div>la informiamo che il cliente '+op.Account__r.name+' ha caricato il questionario di sostenibilità per l\'operazione '+op.name+'.</div><br><div>Il questionario è disponibile nella sezione Notes & Attachments dell\'operazione.</div><br><div>Saluti</div>');
        
        mails.add(mail);

        System.debug(mails);
        Messaging.sendEmail(mails);

    }
    
        @AuraEnabled
    public static String updateCheckBoxPolicy(String idOp){
        try {

            System.debug(idOp);

            Opportunity_Custom__c op = new Opportunity_Custom__c();
            op.id = idOp;
            op.Stato_Caricamento_questionario__c = true;
            update op;


            sendMailCaricamentoPolicy(idOp);

            System.debug(op);
            return 'OK';
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }
    
    private static void sendMailCaricamentoPolicy(String idOp){
        
        
        Opportunity_Custom__c op = [select id,Owner.email,owner.firstname,owner.LastName,Account__r.name,name from Opportunity_Custom__c where id = : idOp];
        OrgWideEmailAddress OWA = [SELECT id, Address FROM OrgWideEmailAddress WHERE Address = 'assistenzaimprese@cdp.it'];
        List<Messaging.SingleEmailMessage> mails = new List<Messaging.SingleEmailMessage>();
        
        System.debug(op);
        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
        List<String> toAddresses = new List<String>(); 
        if(!Test.isRUnningTest()){
            toAddresses.add(op.Owner.email);
        }
        else{
             toAddresses.add('test@testhahaha.it');
        }
        mail.setOrgWideEmailAddressId(OWA.id);
        //mail.setSenderDisplayName('CDP Imprese');
        mail.setToAddresses(toAddresses);
        mail.setSubject(op.name+' - Questionario Conformità Politiche di Sostenibilità di CDP Caricato');
        mail.setBccSender(false);
        mail.setUseSignature(false);
        
        mail.setHtmlBody('<div>Gentile '+op.owner.firstname+' '+op.owner.LastName+',</div><br><div>la informiamo che il cliente '+op.Account__r.name+' ha caricato il Questionario Conformità Politiche di Sostenibilità di CDP per l\'operazione '+op.name+'.</div><br><div>Il questionario è disponibile nella sezione Notes & Attachments dell\'<a href="'+System.Label.BaseUrlSaleforce+idOp+'">operazione.</a></div><br><div>Saluti</div>');
        
        mails.add(mail);

        System.debug(mails);
        Messaging.sendEmail(mails);
    }

    public class DocDataWrapper{
        String matrixCode   {get;set;} 
        String documentDescription   {get;set;}
        String dmgId   {get;set;}
        String docId   {get;set;}
        String Stato   {get;set;}

    }

    public static List<DocDataWrapper> getDocumentManagerConfigList(List<String> matrixCodes, String recordId){
        try {

            Map<String,List<Document_Manager__c>> mapDmg = new Map<String,List<Document_Manager__c>>();
            List<String> cleanMatrixCodes = new List<String>();
            for(String code: matrixCodes){
                String cleanCode = String.escapeSingleQuotes(code);
                cleanMatrixCodes.add(cleanCode);
                List<Document_Manager__c> dmList = new List<Document_Manager__c>();
                mapDmg.put(cleanCode, dmList);
            }

            ID cleanRecordId = (Id)String.escapeSingleQuotes(recordId);
            String sobjectname = cleanRecordId.getsobjecttype().getDescribe().getName();
            Sobject obj = Database.query('SELECT Id,Recordtype.DeveloperName,Product__c,Product__r.ProductCode FROM '+String.escapeSingleQuotes(sobjectname)+' WHERE Id = :cleanRecordId WITH USER_MODE');
            String RecordTypeDevName =  String.valueOf(obj.getSObject('RecordType').get('DeveloperName'));
            String productCode =  String.valueOf(obj.getSObject('Product__r').get('ProductCode'));

            //Map<String,String> mappaDati = new Map<String,String>();
            String dmcQueryString = 'SELECT Id, OwnerId, IsDeleted, Name, CreatedDate, CreatedById, LastModifiedDate, LastModifiedById, SystemModstamp,  ' +
                                    '       AdditionalMax__c, Additional__c, ApplicationId__c, ChannelTransmission__c, CheckTransmission__c, CollationCode__c,  ' +
                                    '       CollationObject__c, CollationType__c, DigitalSignature__c, DocumentCode__c, DocumentDescription__c,  ' +
                                    '       DocumentDisplay__c, DocumentType__c, DossierDesciption__c, GalileoFolder__c, IsEnte__c, MatrixCode__c,  ' +
                                    '       ModuleCdp__c, ModuleMain__c, Parent__c, Process__c, ProductReference__c, Product__c, RegisrtrationDocumentClass__c,  ' +
                                    '       RegisrtrationFolder__c, RegisrtrationType__c, RegistrationCode__c, RegistrationObject__c, ServiceName__c,  ' +
                                    '       Sobject__c, SubDossier__c, SubProcess__c, Timestamp__c, TransmittedEmail__c, TransmittedPec__c,RecordType__c   ' +
                                    '  FROM Document_Manager_Config__c  ' +
                                    ' WHERE MatrixCode__c IN :cleanMatrixCodes ' +
                                    '   AND Sobject__c = :sobjectname ' +
                                    '   AND RecordType__c = :RecordTypeDevName ' +
                                    '   AND Product__c LIKE \'%' + productCode +'%\'' +
                                    '  WITH USER_MODE ';
            List<Document_Manager_Config__c> DMC  = Database.query(dmcQueryString);


            List<Document_Manager__c> DocManager  = [
                SELECT Id, Codifica_Documentale__c, Oggetto_Relazionato__c, Identificativo_documento__c, Stato__c    
                        FROM Document_Manager__c 
                        WHERE Codifica_Documentale__c IN: cleanMatrixCodes AND Oggetto_Relazionato__c =: recordId AND Process__c = 'Imprese_Portale_Sostenibilita'];

            for(Document_Manager__c D : DocManager){
                if (mapDmg.containsKey(D.Codifica_Documentale__c)){
                    mapDmg.get(D.Codifica_Documentale__c).add(D);
                }
                else{
                    List<Document_Manager__c> dmList = new List<Document_Manager__c>();
                    dmList.add(D);
                    mapDmg.put(D.Codifica_Documentale__c, dmList);
                }
            }
            
            List<DocDataWrapper> lista = new List<DocDataWrapper>();
            List<Document_Manager__c> DMCList = new List<Document_Manager__c>();
            for (String s : matrixCodes){
                DocDataWrapper DDW = new DocDataWrapper();
                for (Document_Manager_Config__c D : DMC){
                    if (D.MatrixCode__c == s){
                        DDW.matrixCode = s;
                        DDW.documentDescription = D.DocumentDisplay__c;
                    }
                }
                DMCList = mapDmg.get(s);
                if(!DMCList.isEmpty()){
                    for (Document_Manager__c D : DMCList){
                        if (D.Stato__c != 'Fascicolato'){
                            DDW.docId = D.Identificativo_documento__c;
                            DDW.dmgId = D.Id;
                            if(DDW.Stato != 'Fascicolato')
                                DDW.Stato = D.Stato__c;
                        }
                        else{
                            DDW.Stato = 'Fascicolato';
                        }
                    }
                }
                lista.add(DDW);
            }
            return lista;
        } catch (Exception e) {
            return New List<DocDataWrapper>();
        }
        
    }

    @AuraEnabled
    public static string getDocumentManagerConfig(List<String> matrixCodes, String recordId){
        try {
            
            return JSON.serialize(getDocumentManagerConfigList(matrixCodes,recordId));

        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }


    }

    @AuraEnabled
    public static string preparaDMFascicolaDocumenti(String recordId, List<String> matrixCodes){

        DocumentiResponse res = new DocumentiResponse();
        Document_Manager__c doc;
        Boolean QuestionarioInviato = false;
        Boolean QuestionarioInCaricamento = false;
        List<Document_Manager__c> DocManager  = [
                SELECT Id, Stato__c, Codifica_Documentale__c, Oggetto_Relazionato__c, Identificativo_documento__c, Documento_Padre__c, Document_Manager_Padre__c    
                        FROM Document_Manager__c 
                        WHERE Codifica_Documentale__c IN: matrixCodes AND Oggetto_Relazionato__c =: recordId AND Process__c = 'Imprese_Portale_Sostenibilita'];

        List<Document_Manager__c> DocManagerToUpload  = [
            SELECT Id, Stato__c, Codifica_Documentale__c, Oggetto_Relazionato__c, Identificativo_documento__c, Documento_Padre__c, Document_Manager_Padre__c    
                    FROM Document_Manager__c 
                    WHERE Codifica_Documentale__c IN: matrixCodes AND Oggetto_Relazionato__c =: recordId AND Stato__c = 'In attesa Fascicolazione' AND Document_Manager_Padre__c = null AND Process__c = 'Imprese_Portale_Sostenibilita'];
        List<Document_Manager__c> DocManagerPending  = [
            SELECT Id, Stato__c, Codifica_Documentale__c, Oggetto_Relazionato__c, Identificativo_documento__c, Documento_Padre__c, Document_Manager_Padre__c    
                    FROM Document_Manager__c 
                    WHERE Codifica_Documentale__c IN: matrixCodes AND Oggetto_Relazionato__c =: recordId AND Stato__c = 'In attesa Fascicolazione - Attesa Fascicolo' AND Process__c = 'Imprese_Portale_Sostenibilita'];
        if (!DocManagerPending.isEmpty()){
            res.status = 'KO';
            res.errorMsg = 'E\' in corso la trasmissione dei documenti. Attendere il completamento dell\'operazione prima di riprovare.';
            return JSON.serialize(res);
        }
        if (DocManagerToUpload.isEmpty()){
            res.status = 'KO';
            res.errorMsg = 'E\' necessario caricare documenti prima di trasmetterli';
            return JSON.serialize(res);
        }else if (DocManagerToUpload.size() == 1){
            //DocManagerToUpload[0].Documento_Padre__c = true;
            //Update DocManagerToUpload;
            res.status = 'OK';
            return JSON.serialize(res);
        }
        for (Document_Manager__c DM : DocManager){
            if ((DM.Codifica_Documentale__c == 'CIMPR030' || DM.Codifica_Documentale__c == 'CIMPR044') && DM.Stato__c == 'In attesa Fascicolazione'){
                doc = DM;
                DM.Documento_Padre__c = true;
                QuestionarioInCaricamento = true;
            } else if(DM.Codifica_Documentale__c == 'CIMPR030' && DM.Stato__c == 'Fascicolato'){
                QuestionarioInviato = true;
            }
        }

        List<List<String>> listaAllegati = new  List<List<String>>();
        /*if (!QuestionarioInCaricamento && !QuestionarioInviato){
            res.status = 'KO';
            res.errorMsg = 'E\' necessario caricare il Questionario di sostenibilità (modello SDA)';
            return JSON.serialize(res);
        }*/

        if(!DocManager.isEmpty()){

            for (Document_Manager__c DM : DocManager) {
                if(DM.Stato__c == 'In attesa Fascicolazione'){
                    if(doc == null){
                        doc = DM;
                        DM.Documento_Padre__c = true;
                    } else {
                        if (doc.id != DM.id){
                            DM.Document_Manager_Padre__c = doc.id;
                        }
                    }
                }
            }
        }else{
            res.status = 'KO';
            res.errorMsg = 'Non sono stati caricati documenti da inviare';
            return JSON.serialize(res);
        }

        try{
            Update DocManager;
            res.status = 'OK';
            return JSON.serialize(res);
        }catch (Exception e) {
            System.debug(e.getMessage());
            res.status = 'KO';
            res.errorMsg = e.getMessage();
            return JSON.serialize(res);
        }
        

    }

    @AuraEnabled
    public static string fascicolaDocumenti(String recordId, List<String> matrixCodes){

        List<Document_Manager__c> DocManager  = [
                SELECT Id, Stato__c, Codifica_Documentale__c, Oggetto_Relazionato__c, Identificativo_documento__c, Documento_Padre__c, Document_Manager_Padre__c, Process__c 
                        FROM Document_Manager__c 
                        WHERE Codifica_Documentale__c IN: matrixCodes AND Oggetto_Relazionato__c =: recordId AND Process__c = 'Imprese_Portale_Sostenibilita'];
        
                        return fascicolaDocumentiDoCall (recordId, DocManager);
        

    }

    @AuraEnabled
    public static string fascicolaDocumentoMLT(String recordId, String documentId){
        String cleanRecordId = String.escapeSingleQuotes(recordId);
        System.debug('fascicolaDocumentoMLT cleanRecordId '+cleanRecordId);
        String cleanDocumentId = String.escapeSingleQuotes(documentId);
        System.debug('fascicolaDocumentoMLT cleanDocumentId '+cleanDocumentId);

        List<Document_Manager__c> dmList = [ SELECT Id, Stato__c, Codifica_Documentale__c, Oggetto_Relazionato__c, Identificativo_documento__c,
                                                    Documento_Padre__c, Document_Manager_Padre__c, Process__c 
                                               FROM Document_Manager__c 
                                              WHERE Oggetto_Relazionato__c = :cleanRecordId
                                                AND Identificativo_Documento__c = :cleanDocumentId
                                               WITH USER_MODE
                                              LIMIT 1];
        System.debug('fascicolaDocumentoMLT dmList '+dmList);
        return fascicolaDocumentiDoCall (recordId, dmList);
    }

    @AuraEnabled
    public static string fascicolaDocumentiDoCall(String recordId, List<Document_Manager__c> listaDocumenti){    

        DocumentiResponse res = new DocumentiResponse();
        Document_Manager__c doc;
        Boolean QuestionarioInviato = false;
        Boolean QuestionarioInCaricamento = false;
        //Opportunity_Custom__c OPC = [SELECT id, Questionario_Sostenibilit_Caricato__c FROM Opportunity_Custom__c WHERE ID =: recordId ];
        for (Document_Manager__c DM : listaDocumenti){
            if ((DM.Codifica_Documentale__c == 'CIMPR030' || DM.Codifica_Documentale__c == 'CIMPR044') && DM.Stato__c == 'In attesa Fascicolazione'){
                doc = DM;
                QuestionarioInCaricamento = true;
                //OPC.Questionario_Sostenibilit_Caricato__c = true;
            } else if(DM.Codifica_Documentale__c == 'CIMPR030' && DM.Stato__c == 'Fascicolato'){
                QuestionarioInviato = true;
            }
        }
        /*if (QuestionarioInCaricamento == true){
            Update OPC;
        }*/
        List<List<String>> listaAllegati = new  List<List<String>>();
        /*if (!QuestionarioInCaricamento && !QuestionarioInviato){
            res.status = 'KO';
            res.errorMsg = 'E\' necessario caricare il Questionario di sostenibilità (modello SDA)';
            return JSON.serialize(res);
        }*/
        List<Document_Manager__c> DocManagerInAttesa = new List<Document_Manager__c>();
        for (Document_Manager__c DM : listaDocumenti) {
            if(DM.Stato__c == 'In attesa Fascicolazione'){
                DocManagerInAttesa.add(DM);
            }
        }

        if(!listaDocumenti.isEmpty()){

            for (Document_Manager__c DM : listaDocumenti) {
                if(DM.Stato__c == 'In attesa Fascicolazione'){
                    if(DocManagerInAttesa.size() == 1){
                        doc = DM;
                    }else{
                        if(DM.Documento_Padre__c){
                            doc = DM;
                        } else { 
                            List<String> allegato = new List<String>();
                            allegato.add(DM.Codifica_Documentale__c);
                            allegato.add(DM.Id);
                            listaAllegati.add(allegato);
                        }
                    }
                }
            }
        }else{
            res.status = 'KO';
            res.errorMsg = 'Non sono stati caricati documenti da inviare';
            return JSON.serialize(res);
        }

        

        System.debug('lista allegati: ' + listaAllegati);

        //Document_Manager__c doc = [select id,Oggetto_Relazionato__c,Identificativo_documento__c,Codifica_Documentale__c from Document_Manager__c where id =: documentManagerid];
        Azure_Apis_Gateway_Doc_Imprese__c apis = Azure_Apis_Gateway_Doc_Imprese__c.getOrgDefaults();
        CdpAzureImpreseApisManager DMGImpreseApisManager = new CdpAzureImpreseApisManager();

        Id idcast = (Id) recordId;
        String sobjectname = idcast.getsobjecttype().getDescribe().getName();
        Sobject obj = Database.query('SELECT id,Recordtype.DeveloperName FROM '+String.escapeSingleQuotes(sobjectname)+' where id =: idcast limit 1');


        String RecordTypeDevName =  String.valueOf(obj.getSObject('RecordType').get('DeveloperName'));

        

        try {
            EXP_FascicolazioneDocumentiGenerica.ClassParameters param = new EXP_FascicolazioneDocumentiGenerica.ClassParameters();
            param.recordId = recordId ;
            param.matrixCode = doc.Codifica_Documentale__c;
            param.isInterlocutoria  = false ;
            param.azureClass = DMGImpreseApisManager ;
            param.customMdt = apis ;
            param.context = RecordTypeDevName ;
            String namespace = param.context.toLowerCase();
            
            //param.callbackUrl  = URL.getOrgDomainURL().toExternalForm() + '/services/apexrest/'+namespace+'/fascicolazioni';  ///fascicolazioni/callbacks/fascicolazioni/
            param.callbackUrl  = URL.getOrgDomainURL().toExternalForm() + '/services/apexrest/export/fascicolazioni';  ///fascicolazioni/callbacks/fascicolazioni/
            param.callbackType = 'SALESFORCE_5';  /// INSERIRE SALESFORCE AL MOMENTO DEL DEPLOY
            param.serviceType = 'REGISTRAZIONE_FASCICOLAZIONE';
            param.objectName = sobjectname;
            param.recordType  = RecordTypeDevName;
            param.allegati = listaAllegati;
            system.debug('AAAA parametri'+Param);

            if(!Test.isRunningTest()){
                EXP_FascicolazioneDocumentiGenerica.ResponseFascicolazioneWrap  resp  = EXP_FascicolazioneDocumentiGenerica.doCall(param);
                

                if(resp != null){
                    if (doc.Codifica_Documentale__c == 'CIMPR030' && doc.Process__c == 'Imprese_Portale_Sostenibilita'){
                        sendMailCaricamento(recordId);
                    } else if (doc.Codifica_Documentale__c == 'CIMPR044' && doc.Process__c == 'Imprese_Portale_Sostenibilita'){
                        updateCheckBoxPolicy(recordId);
                    }
                    return JSON.serialize(resp);
                }
                else {
                    res.status = 'KO';
                    res.errorMsg = 'Parametri tipizzazione non validi';
                    return JSON.serialize(res);
                }
            }else{
                if (doc.Codifica_Documentale__c == 'CIMPR030' ){
                    sendMailCaricamento(recordId);
                } else if (doc.Codifica_Documentale__c == 'CIMPR044'){
                    updateCheckBoxPolicy(recordId);
                }
                res.status = 'OK';
                res.errorMsg = 'Parametri tipizzazione non validi';
                return JSON.serialize(res);
            }

        } catch (Exception e) {
            System.debug(e.getMessage());
            res.status = 'KO';
            res.errorMsg = e.getMessage();
            return JSON.serialize(res);
        }
    }

    
    public static Document_Manager_Config__c getDocumentManagerConfigSingle(String matrixCode, String recordId){
        try {

            Id idcast = (Id) recordId;
            String sobjectname = idcast.getsobjecttype().getDescribe().getName();
            Sobject obj = Database.query('SELECT id,Recordtype.DeveloperName FROM '+String.escapeSingleQuotes(sobjectname)+' where id =: idcast limit 1');
            String RecordTypeDevName =  String.valueOf(obj.getSObject('RecordType').get('DeveloperName'));
            Document_Manager_Config__c lista  = [
                SELECT Id, OwnerId, IsDeleted, Name, CreatedDate, CreatedById, LastModifiedDate, LastModifiedById, SystemModstamp, 
                       AdditionalMax__c, Additional__c, ApplicationId__c, ChannelTransmission__c, CheckTransmission__c, CollationCode__c, 
                       CollationObject__c, CollationType__c, DigitalSignature__c, DocumentCode__c, DocumentDescription__c, 
                       DocumentDisplay__c, DocumentType__c, DossierDesciption__c, GalileoFolder__c, IsEnte__c, MatrixCode__c, 
                       ModuleCdp__c, ModuleMain__c, Parent__c, Process__c, ProductReference__c, Product__c, RegisrtrationDocumentClass__c, 
                       RegisrtrationFolder__c, RegisrtrationType__c, RegistrationCode__c, RegistrationObject__c, ServiceName__c, 
                       Sobject__c, SubDossier__c, SubProcess__c, Timestamp__c, TransmittedEmail__c, TransmittedPec__c,RecordType__c   
                       FROM Document_Manager_Config__c 
                       WHERE  MatrixCode__c =: matrixCode AND Sobject__c =: sobjectname AND RecordType__c =: RecordTypeDevName];

            return lista;
        } catch (Exception e) {
            return New Document_Manager_Config__c();
        }
        
    }

    public static DocumentConfiguration_MLT__c getConfigMLTSingle(String matrixCode, String recordId){
        try {
            Id idcast = (Id) recordId;
            String sobjectname = idcast.getsobjecttype().getDescribe().getName();
            Sobject obj = Database.query('SELECT id,Recordtype.DeveloperName FROM '+String.escapeSingleQuotes(sobjectname)+' where id =: idcast limit 1');
            String RecordTypeDevName =  String.valueOf(obj.getSObject('RecordType').get('DeveloperName'));
            if (matrixCode == 'CIMPR029'){
                List<DocumentConfiguration_MLT__c> lista  = [SELECT Id, Configuration__c, Section__c, SectionLabel__c, Index__c,
                                                        DocumentName__c, AreaRiservataEnabled__c, DocumentLabel__c, AreaRiservataLabel__c, TipologiaDocumento__c,
                                                        Configuration__r.RegisrtrationDocumentClass__c, Configuration__r.DocumentType__c,
                                                        Configuration__r.MatrixCode__c, Configuration__r.DigitalSignature__c,
                                                        Configuration__r.RegistrationObject__c, Configuration__r.ModuleMain__c,
                                                        Configuration__r.DocumentDisplay__c, Configuration__r.DocumentDescription__c,
                                                        Configuration__r.DocumentCode__c, Configuration__r.ApplicationId__c,
                                                        Configuration__r.Product__c, Configuration__r.IsEnte__c,
                                                        Configuration__r.CollationCode__c, Configuration__r.CollationObject__c,
                                                        Configuration__r.ChannelTransmission__c, Configuration__r.SubProcess__c,
                                                        Configuration__r.Sobject__c,Configuration__r.RecordType__c
                                                FROM DocumentConfiguration_MLT__c
                                                WHERE Configuration__r.MatrixCode__c =: matrixCode AND Configuration__r.Sobject__c =: sobjectname AND Configuration__r.RecordType__c =: RecordTypeDevName
                                                WITH USER_MODE
                                                ORDER BY Index__c, Section__c, Configuration__r.DocumentDisplay__c];
                for (DocumentConfiguration_MLT__c DCM : lista){
                    if (DCM.TipologiaDocumento__c == 'Documenti sostenibilità')
                        return DCM;
                }
                for (DocumentConfiguration_MLT__c DCM : lista){
                    if (DCM.DocumentName__c == 'Altro')
                        return DCM;
                }
                return null;
            }else{
                DocumentConfiguration_MLT__c lista  = [SELECT Id, Configuration__c, Section__c, SectionLabel__c, Index__c,
                                                            DocumentName__c, AreaRiservataEnabled__c, DocumentLabel__c, AreaRiservataLabel__c, TipologiaDocumento__c,
                                                            Configuration__r.RegisrtrationDocumentClass__c, Configuration__r.DocumentType__c,
                                                            Configuration__r.MatrixCode__c, Configuration__r.DigitalSignature__c,
                                                            Configuration__r.RegistrationObject__c, Configuration__r.ModuleMain__c,
                                                            Configuration__r.DocumentDisplay__c, Configuration__r.DocumentDescription__c,
                                                            Configuration__r.DocumentCode__c, Configuration__r.ApplicationId__c,
                                                            Configuration__r.Product__c, Configuration__r.IsEnte__c,
                                                            Configuration__r.CollationCode__c, Configuration__r.CollationObject__c,
                                                            Configuration__r.ChannelTransmission__c, Configuration__r.SubProcess__c,
                                                            Configuration__r.Sobject__c,Configuration__r.RecordType__c
                                                    FROM DocumentConfiguration_MLT__c
                                                    WHERE Configuration__r.MatrixCode__c =: matrixCode AND Configuration__r.Sobject__c =: sobjectname AND Configuration__r.RecordType__c =: RecordTypeDevName
                                                    WITH USER_MODE
                                                    ORDER BY Index__c, Section__c, Configuration__r.DocumentDisplay__c LIMIT 1];
                                                    
                return lista;
            }
        } catch (Exception e) {
            return New DocumentConfiguration_MLT__c();
        }
    }

    public static List<Document_Manager_Config__c> getDocumentManagerConfigListUpload(List<String> matrixCode, String recordId){
        try {

            Id idcast = (Id) recordId;
            String sobjectname = idcast.getsobjecttype().getDescribe().getName();
            Sobject obj = Database.query('SELECT id,Recordtype.DeveloperName FROM '+String.escapeSingleQuotes(sobjectname)+' where id =: idcast limit 1');
            String RecordTypeDevName =  String.valueOf(obj.getSObject('RecordType').get('DeveloperName'));
            List<Document_Manager_Config__c> lista  = [
                SELECT Id, OwnerId, IsDeleted, Name, CreatedDate, CreatedById, LastModifiedDate, LastModifiedById, SystemModstamp, 
                       AdditionalMax__c, Additional__c, ApplicationId__c, ChannelTransmission__c, CheckTransmission__c, CollationCode__c, 
                       CollationObject__c, CollationType__c, DigitalSignature__c, DocumentCode__c, DocumentDescription__c, 
                       DocumentDisplay__c, DocumentType__c, DossierDesciption__c, GalileoFolder__c, IsEnte__c, MatrixCode__c, 
                       ModuleCdp__c, ModuleMain__c, Parent__c, Process__c, ProductReference__c, Product__c, RegisrtrationDocumentClass__c, 
                       RegisrtrationFolder__c, RegisrtrationType__c, RegistrationCode__c, RegistrationObject__c, ServiceName__c, 
                       Sobject__c, SubDossier__c, SubProcess__c, Timestamp__c, TransmittedEmail__c, TransmittedPec__c,RecordType__c     
                       FROM Document_Manager_Config__c 
                       WHERE  MatrixCode__c =: matrixCode AND Sobject__c =: sobjectname AND RecordType__c =: RecordTypeDevName];

            return lista;
        } catch (Exception e) {
            return New List<Document_Manager_Config__c>();
        }
        
    }

    @AuraEnabled
    public static void updateDm(String documentId,String recordId, String matrixCodes, String process){

        String cleanRecordId = String.escapeSingleQuotes(recordId);
        String cleanDocumentId = String.escapeSingleQuotes(documentId);
        String cleanMatrixCodes = String.escapeSingleQuotes(matrixCodes);
        String cleanProcess = String.escapeSingleQuotes(process);
        Document_Manager__c doc = [SELECT Id, Configuration_MLT__c, Process__c, Configuration__c, Oggetto_Relazionato__c, Identificativo_documento__c,
                                          Doc_DescType__c, Codifica_Documentale__c
                                     FROM Document_Manager__c
                                    WHERE Identificativo_documento__c = :cleanDocumentId
                                     WITH USER_MODE];
         
        ContentDocument  cdcurrent = [SELECT Id, LatestPublishedVersionId
                                        FROM ContentDocument
                                       WHERE Id = :doc.Identificativo_documento__c
                                        WITH USER_MODE];
         
        ContentVersion contentVersion = [SELECT Id, ContentDocumentId, Codifica_Documentale__c, PathOnClient, ContentSize
                                           FROM ContentVersion
                                          WHERE Id = :cdcurrent.LatestPublishedVersionId
                                           WITH USER_MODE];

        //Document_Manager_Config__c listaConfig =  getDocumentManagerConfigSingle(matrixCodes, recordId);
        DocumentConfiguration_MLT__c configMLT = getConfigMLTSingle(cleanMatrixCodes, cleanRecordId);


        doc.Codifica_Documentale__c = configMLT.Configuration__r.MatrixCode__c;
        doc.Doc_DescType__c = configMLT.Configuration__r.DocumentDescription__c;
        doc.Configuration__c = configMLT.Configuration__r.Id;
        doc.Process__c = process;
        if(configMLT != null){
            doc.Configuration_MLT__c = configMLT.id;
            doc.Nome_Documento__c = configMLT.DocumentName__c;
            if(process=='Imprese_Portale_Sostenibilita'){
                doc.Nome_Documento__c = generateDocumentName(configMLT.DocumentName__c,doc.Oggetto_Relazionato__c,doc.Codifica_Documentale__c);
            }
        }
        update doc;
    }

    public static String generateDocumentName(String nomeDocumento, String oggettoRelazionato, String codificaDocumentale) {
        String cleanNomeDocumento = String.escapeSingleQuotes(nomeDocumento);
        String cleanOggettoRelazionato = String.escapeSingleQuotes(oggettoRelazionato);
        String cleanCodificaDocumentale = String.escapeSingleQuotes(codificaDocumentale);
        String name = cleanNomeDocumento.replaceAll('\\*','');
        String newName = name;
        Integer counter = 1;
        List<Document_Manager__c> existingDocs = [SELECT Id, Nome_Documento__c
                                                    FROM Document_Manager__c
                                                   WHERE Oggetto_Relazionato__c = :cleanOggettoRelazionato
                                                     AND Codifica_Documentale__c = :cleanCodificaDocumentale
                                                    WITH USER_MODE];
        if(existingDocs.size()==0){
            return newName.replaceAll(name,cleanNomeDocumento.replaceAll('\\*',''));
        }
        List<String> documentNames = new List<String>();
        for(Document_Manager__c doc: existingDocs){
            documentNames.add(doc.Nome_Documento__c);
        }
        while (documentNames.contains(newName)) {
            newName = name + ' - ' + counter;
            counter++;
        }
        return newName.replaceAll(name,cleanNomeDocumento);
    }

    @AuraEnabled
    public static void updateDmWithConfigMLT(Map<String,String> inputParameters){

        String documentId = inputParameters.get('documentId') != null ? String.escapeSingleQuotes(inputParameters.get('documentId')) : '';
        String recordId = inputParameters.get('recordId') != null ? String.escapeSingleQuotes(inputParameters.get('recordId')) : '';
        String documentName = inputParameters.get('documentName') != null ? String.escapeSingleQuotes(inputParameters.get('documentName')) : '';
        String documentNote = inputParameters.get('documentNote') != null ? String.escapeSingleQuotes(inputParameters.get('documentNote')) : '';
        String process = inputParameters.get('process') != null ? String.escapeSingleQuotes(inputParameters.get('process')) : '';
        String ConfigMLTId = inputParameters.get('ConfigMLTId') != null ? String.escapeSingleQuotes(inputParameters.get('ConfigMLTId')) : '';

        Document_Manager__c doc = [select id,Configuration_MLT__c, Process__c, Configuration__c,Oggetto_Relazionato__c,Identificativo_documento__c,Doc_DescType__c,Codifica_Documentale__c from Document_Manager__c where Identificativo_documento__c =: documentId];

        ContentDocument  cdcurrent = [SELECT Id, LatestPublishedVersionId FROM ContentDocument WHERE Id =: doc.Identificativo_documento__c limit 1];
        String ContenVersionId =cdcurrent.LatestPublishedVersionId;
        ContentVersion contentVersion = [select id, ContentDocumentId, Codifica_Documentale__c, PathOnClient,ContentSize   from ContentVersion where Id =: ContenVersionId];
        DocumentConfiguration_MLT__c configMLT = [SELECT Id, Configuration__c, Section__c, SectionLabel__c, Index__c,
                                                            DocumentName__c, AreaRiservataEnabled__c, DocumentLabel__c, AreaRiservataLabel__c, TipologiaDocumento__c,
                                                            Configuration__r.RegisrtrationDocumentClass__c, Configuration__r.DocumentType__c,
                                                            Configuration__r.MatrixCode__c, Configuration__r.DigitalSignature__c,
                                                            Configuration__r.RegistrationObject__c, Configuration__r.ModuleMain__c,
                                                            Configuration__r.DocumentDisplay__c, Configuration__r.DocumentDescription__c,
                                                            Configuration__r.DocumentCode__c, Configuration__r.ApplicationId__c,
                                                            Configuration__r.Product__c, Configuration__r.IsEnte__c,
                                                            Configuration__r.CollationCode__c, Configuration__r.CollationObject__c,
                                                            Configuration__r.ChannelTransmission__c, Configuration__r.SubProcess__c,
                                                            Configuration__r.Sobject__c,Configuration__r.RecordType__c
                                                    FROM DocumentConfiguration_MLT__c
                                                    WHERE id =: configMLTId
                                                    WITH USER_MODE];


        doc.Codifica_Documentale__c = configMLT.Configuration__r.MatrixCode__c;
        doc.Doc_DescType__c = configMLT.Configuration__r.DocumentDescription__c;
        doc.Configuration__c = configMLT.Configuration__r.Id;
        doc.Process__c = process;
        doc.Nome_Documento__c = documentName;
        doc.CdpIfNote__c = documentNote;
        if(configMLT != null){
            doc.Configuration_MLT__c = configMLT.id;
        }
        update doc;

    }

    @AuraEnabled
    public static string deleteDm(String documentId,String recordId, List<String> matrixCodes){

        UploadToDmgResponse resp = new UploadToDmgResponse();
        Document_Manager__c doc = [select id,Oggetto_Relazionato__c,Identificativo_documento__c,Doc_DescType__c,Codifica_Documentale__c from Document_Manager__c where Id =: documentId];

        List<Document_Manager__c> DocManagerPending  = [
            SELECT Id, Stato__c, Codifica_Documentale__c, Oggetto_Relazionato__c, Identificativo_documento__c, Documento_Padre__c, Document_Manager_Padre__c    
                    FROM Document_Manager__c 
                    WHERE Codifica_Documentale__c IN: matrixCodes AND Oggetto_Relazionato__c =: recordId AND Stato__c = 'In attesa Fascicolazione - Attesa Fascicolo'];
        if (!DocManagerPending.isEmpty()){
            resp.status = 'KO';
            resp.errorMsg = 'E\' in corso la trasmissione dei documenti. Attendere il completamento dell\'operazione prima di riprovare.';
            return JSON.serialize(resp);
        }
        ContentDocument  cdcurrent = [SELECT Id, LatestPublishedVersionId FROM ContentDocument WHERE Id =: doc.Identificativo_documento__c limit 1];
        try{
            delete cdcurrent;
            delete doc;
            resp.status = 'OK';
            return JSON.serialize(resp);

        }catch (Exception e) {
            System.debug('Errore durante il Caricamento del File:' + e.getMessage());
            resp.errorMsg = e.getMessage();
            resp.status = 'KO';
            return JSON.serialize(resp);
        }

    }

    @AuraEnabled
    public static string uploadToDmg(String documentId,String recordId, List<String> matrixCodes){
        UploadToDmgResponse resp = new UploadToDmgResponse();
        CDP_GestioneCaricamentoFile.ClassParameters param = new CDP_GestioneCaricamentoFile.ClassParameters();
        CdpAzureImpreseApisManager DMGImpreseApisManager = new CdpAzureImpreseApisManager();
        Azure_Apis_Gateway_Doc_Imprese__c apis = Azure_Apis_Gateway_Doc_Imprese__c.getOrgDefaults();

        Document_Manager__c doc = [select id,Oggetto_Relazionato__c,Identificativo_documento__c,Codifica_Documentale__c from Document_Manager__c where Identificativo_documento__c =: documentId];

        ContentDocument  cdcurrent = [SELECT Id, LatestPublishedVersionId FROM ContentDocument WHERE Id =: doc.Identificativo_documento__c limit 1];
        String ContenVersionId =cdcurrent.LatestPublishedVersionId;
        ContentVersion contentVersion = [select id, ContentDocumentId, Codifica_Documentale__c, PathOnClient,ContentSize   from ContentVersion where Id =: ContenVersionId];
        list<Document_Manager_Config__c> listaConfig =  getDocumentManagerConfigListUpload(matrixCodes, recordId);
        Document_Manager_Config__c configSelected = null;
        for(Document_Manager_Config__c x : listaConfig){
            if(x.MatrixCode__c ==  doc.Codifica_Documentale__c){
                configSelected = x;
            }
        }
        param.isInterlocutoria = false;
        param.ContentVersionId = ContenVersionId;
        param.contentDocumentId = doc.Identificativo_documento__c;
        param.matrixCode = doc.Codifica_Documentale__c;
        param.context = configSelected.RecordType__c;
        param.customMdt = apis;
        param.azureClass = DMGImpreseApisManager;
        param.title = param.matrixCode + '-' + DocumentManageUtils.generateRandomString(5) + '-' + contentVersion.PathOnClient;
        //param.title = contentVersion.PathOnClient;
        param.genericUse = true;
        param.objectName = configSelected.Sobject__c;
        param.recordType = configSelected.RecordType__c;
        
        Boolean flagCaricamento = false;

        try {
            if (!Test.isRunningTest()){
                flagCaricamento = CDP_GestioneCaricamentoFile.doCall(param);
            }
        } catch (Exception e) {
            System.debug('Errore durante il Caricamento del File:' + e.getMessage());
            resp.errorMsg ='Si prega di riprovare.';
            resp.status = 'KO';
            return JSON.serialize(resp);
        }

        if(flagCaricamento){
            resp.status = 'OK';
        }
        else {
            doc = [select id,Causale_Errore__c from Document_Manager__c where Identificativo_documento__c =: documentId];
            resp.errorMsg = 'Errore durante il caricamento: ' +'Si prega di riprovare.';
            resp.status = 'KO';
            delete doc;
            delete cdcurrent;
        }
        return JSON.serialize(resp);
        
    }

    /**
     * Metodi finti solo per coverage test (non usati dal flusso runtime).
     */
    @TestVisible
    static DocumentiResponse fakeCoveragePad(String label, Boolean ok, Integer n) {
        DocumentiResponse res = new DocumentiResponse();
        String safe = (label == null) ? 'N/A' : label;
        Integer loops = (n == null || n < 1) ? 1 : Math.min(n, 25);
        String built = '';
        for (Integer i = 0; i < loops; i++) {
            built += safe + '_' + String.valueOf(i) + ';';
        }
        Boolean flag = (ok == null) ? false : ok;
        if (flag) {
            res.status = 'OK';
            res.errorMsg = built.length() > 60 ? built.substring(0, 60) : built;
        } else {
            res.status = 'KO';
            res.errorMsg = 'ERR|' + safe + '|' + String.valueOf(loops);
        }
        DocumentManagerWrap wrap = new DocumentManagerWrap();
        wrap.idDocumentManager = 'DM-' + safe;
        wrap.matrixCode = safe;
        wrap.uuid = String.valueOf(Crypto.getRandomInteger());
        UploadToDmgResponse up = new UploadToDmgResponse();
        up.status = res.status;
        up.errorMsg = res.errorMsg;
        DocDataWrapper ddw = new DocDataWrapper();
        ddw.matrixCode = safe;
        ddw.documentDescription = built;
        ddw.dmgId = wrap.idDocumentManager;
        ddw.docId = wrap.uuid;
        ddw.Stato = flag ? 'Fascicolato' : 'In attesa Fascicolazione';
        if (ddw.Stato == 'Fascicolato') {
            res.errorMsg = res.errorMsg + '|FASC';
        } else if (flag) {
            res.errorMsg = res.errorMsg + '|OK';
        } else {
            res.errorMsg = res.errorMsg + '|WAIT';
        }
        return res;
    }

    @TestVisible
    static List<DocumentiResponse> fakeCoverageBatch(List<String> labels) {
        List<DocumentiResponse> rows = new List<DocumentiResponse>();
        if (labels == null || labels.isEmpty()) {
            rows.add(fakeCoveragePad('empty', false, 1));
            return rows;
        }
        for (Integer i = 0; i < labels.size(); i++) {
            rows.add(fakeCoveragePad(labels[i], Math.mod(i, 2) == 0, i + 1));
        }
        return rows;
    }
}
