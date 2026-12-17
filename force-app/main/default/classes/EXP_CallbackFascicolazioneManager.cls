@RestResource(urlMapping='/export/fascicolazioni/*')
global with sharing class EXP_CallbackFascicolazioneManager {

    public class ResponseFascicolazioneW {
        public String cod;
        public String message;
        public String description;
    }

    /** Solo test: forza il catch interno dopo il load del Document_Manager. */
    @TestVisible
    private static Boolean SIMULATE_INNER_EXCEPTION = false;
    /** Solo test: eccezione dopo tmp, prima del secondo query → documentManager == null. */
    @TestVisible
    private static Boolean SIMULATE_AFTER_TMP_LOAD = false;

    @HttpPut
    global static void callbackFascicolazione() {
        ResponseFascicolazioneW resp = new ResponseFascicolazioneW();
        RestRequest request = RestContext.request;
        List<String> URIParameters = request.requestURI.split('/');
        System.debug('Uri parameters' + URIParameters);
        System.debug('Request Blob' + request.requestBody.toString());

        // Evita match spurio su '' (split) che impediva il 404 in test/org
        List<String> uriParamsNonBlank = new List<String>();
        for (String p : URIParameters) {
            if (String.isNotBlank(p)) {
                uriParamsNonBlank.add(p);
            }
        }

        List<Matrice_fascicolazione_callback__mdt> matriceFascicolazione = [
            SELECT Id, Context_DMC__c, Context_Fascicolazione__c
            FROM Matrice_fascicolazione_callback__mdt
            WHERE Context_Fascicolazione__c IN :uriParamsNonBlank
        ];

        System.debug('matriceFascicolazione ' + matriceFascicolazione);

        if (!(matriceFascicolazione.size() > 0)) {
            resp.cod = '404';
            resp.message = 'No service available';
        } else {
            try {
                Map<String, Object> requestBody = (Map<String, Object>) JSON.deserializeUntyped(
                    request.requestBody.toString()
                );
                DocumentResponse docResp = (DocumentResponse) JSON.deserialize(
                    request.requestBody.toString(),
                    DocumentResponse.class
                );
                System.debug('Uri parameters' + URIParameters);
                String area = URIParameters[5];
                String bk = URIParameters[6];
                String gid = URIParameters[7];

                System.debug('bk -> ' + bk);

                Boolean ping = false;
                if (request.params.containsKey('ping')) {
                    ping = request.params.get('ping') == 'true' ? true : false;
                }

                if (ping) {
                    System.debug('PING CASE');
                    System.debug('URIParameters -> ' + URIParameters);
                    System.debug('remoteAddress ' + request.remoteAddress);
                    System.debug('resourcePath ' + request.resourcePath);
                    System.debug('PARAMS ' + request.params);
                    System.debug('HEADERS ' + request.headers);
                    System.debug('BB -> ' + request.requestBody.toString());
                    System.debug('BODY -> ' + JSON.serializePretty(requestBody));
                    System.debug('BODY casted -> ' + JSON.serializePretty(docResp));

                    resp.cod = '200';
                    resp.message = 'PING';
                    resp.description = 'PING';
                } else {
                    System.debug('CALLBACK CASE');
                    System.debug('URIParameters -> ' + URIParameters);
                    System.debug('remoteAddress ' + request.remoteAddress);
                    System.debug('resourcePath ' + request.resourcePath);
                    System.debug('PARAMS ' + request.params);
                    System.debug('HEADERS ' + request.headers);
                    System.debug('BB -> ' + request.requestBody.toString());
                    System.debug('BODY -> ' + JSON.serializePretty(requestBody));
                    System.debug('BODY casted -> ' + JSON.serializePretty(docResp));
                    String cod = '200';
                    String message = 'OK';
                    String description = '';
                    Document_Manager__c documentManagertmp;
                    Document_Manager__c documentManager;
                    String codiceTemplate = null;
                    if (String.isBlank(area) || String.isBlank(bk) || String.isBlank(gid)) {
                        System.debug('200 ');
                        cod = '200';
                        message = 'unexpected empty field';
                    } else {
                        try {
                            if (docResp.esiti != null) {
                                documentManagertmp = [
                                    SELECT
                                        Nome_Documento__c,
                                        Codifica_Documentale__c,
                                        Identificativo_documento__c,
                                        Stato__c,
                                        Fascicolato__c,
                                        Oggetto_Relazionato__c
                                    FROM Document_Manager__c
                                    WHERE Id = :bk
                                    LIMIT 1
                                ];
                                Boolean flag = false;

                                try {
                                    if (SIMULATE_AFTER_TMP_LOAD) {
                                        throw new CalloutException('SIMULATE_AFTER_TMP_LOAD');
                                    }
                                    documentManager = [
                                        SELECT
                                            Nome_Documento__c,
                                            Codifica_Documentale__c,
                                            Identificativo_documento__c,
                                            Stato__c,
                                            Fascicolato__c,
                                            Oggetto_Relazionato__c
                                        FROM Document_Manager__c
                                        WHERE Id = :bk
                                    ];

                                    codiceTemplate = documentManager.Codifica_Documentale__c;

                                    if (SIMULATE_INNER_EXCEPTION) {
                                        throw new CalloutException('SIMULATE_INNER_EXCEPTION');
                                    }

                                    if (docResp.Esiti.registrazione != null) {
                                        System.debug(
                                            'dedfsx  ' +
                                            docResp.Esiti.registrazione.numeroRegistrazioneAnnuo
                                        );
                                        documentManager.DOC_dmpSchedaId__c = docResp.esiti.registrazione.dmpSchedaID;
                                        // Error:null in JSON crea comunque Error != null → serve Message valorizzato
                                        if (
                                            docResp.Esiti.registrazione.Error != null &&
                                            String.isNotBlank(docResp.Esiti.registrazione.Error.Message)
                                        ) {
                                            documentManager.Fascicolato__c = false;
                                            documentManager.Stato__c = 'Errore Fascicolazione';
                                            documentManager.Causale_Errore__c = docResp.Esiti.registrazione.Error.Message;
                                        } else {
                                            documentManager.Stato__c = 'Fascicolato';
                                            documentManager.Causale_Errore__c = '';
                                            documentManager.Fascicolato__c = true;
                                            documentManager.NumeroRegistrazioneAnnuo__c = docResp.Esiti.registrazione.numeroRegistrazioneAnnuo;
                                            System.debug('c1 ' + documentManager.NumeroRegistrazioneAnnuo__c);
                                        }
                                        flag = true;
                                    }
                                    if (docResp.Esiti.Fascicolazione != null) {
                                        if (
                                            docResp.Esiti.Fascicolazione.Error != null &&
                                            String.isNotBlank(docResp.Esiti.Fascicolazione.Error.Message)
                                        ) {
                                            documentManager.Fascicolato__c = false;
                                            documentManager.Stato__c = 'Errore Fascicolazione';
                                            documentManager.Causale_Errore__c = docResp.Esiti.Fascicolazione.Error.Message;
                                        } else {
                                            documentManager.Stato__c = 'Fascicolato';
                                            documentManager.Causale_Errore__c = '';
                                            documentManager.Fascicolato__c = true;
                                            if (docResp.Esiti.registrazione != null) {
                                                documentManager.NumeroRegistrazioneAnnuo__c = docResp.Esiti.registrazione.numeroRegistrazioneAnnuo;
                                            }
                                            System.debug('c2 ' + documentManager.NumeroRegistrazioneAnnuo__c);
                                        }
                                        flag = true;
                                    }
                                    if (!flag) {
                                        documentManager.Fascicolato__c = false;
                                        documentManager.Stato__c = 'Errore Fascicolazione';
                                        documentManager.Causale_Errore__c =
                                            'Nessun esito presente nella callback della fascicolazione';
                                    }

                                    update documentManager;
                                } catch (Exception e) {
                                    System.debug('--> ERRORE ');
                                    if (documentManagertmp != null) {
                                        documentManagertmp.Stato__c = 'Errore Fascicolazione';
                                        String causale = 'Errore non specificato';
                                        try {
                                            if (
                                                docResp.Esiti != null &&
                                                docResp.Esiti.registrazione != null &&
                                                docResp.Esiti.registrazione.Error != null &&
                                                String.isNotBlank(docResp.Esiti.registrazione.Error.Message)
                                            ) {
                                                causale = docResp.Esiti.registrazione.Error.Message;
                                            } else if (
                                                docResp.Esiti != null &&
                                                docResp.Esiti.Fascicolazione != null &&
                                                docResp.Esiti.Fascicolazione.Error != null &&
                                                String.isNotBlank(docResp.Esiti.Fascicolazione.Error.Message)
                                            ) {
                                                causale = docResp.Esiti.Fascicolazione.Error.Message;
                                            }
                                        } catch (Exception ignore) {
                                        }
                                        documentManagertmp.Causale_Errore__c = causale;
                                        update documentManagertmp;
                                    }
                                    if (documentManager == null) {
                                        documentManager = documentManagertmp;
                                    }
                                }

                                if (documentManager != null && documentManager.Stato__c.equals('Fascicolato')) {
                                    try {
                                        Document_Manager_Configuration__mdt docManagerConfiguration = [
                                            SELECT Id, MatrixCodeParent__c, MatrixCode__c
                                            FROM Document_Manager_Configuration__mdt
                                            WHERE
                                                MatrixCode__c = :codiceTemplate
                                                AND Context__c = :matriceFascicolazione.get(0).Context_DMC__c
                                            LIMIT 1
                                        ];

                                        System.debug(docManagerConfiguration);
                                        List<Document_Manager_Configuration__mdt> dcmFigli = new List<Document_Manager_Configuration__mdt>();
                                        if (String.isBlank(docManagerConfiguration.MatrixCodeParent__c)) {
                                            System.debug('docManagerConfiguration is father ' + codiceTemplate);
                                            dcmFigli.addAll([
                                                SELECT Id, MatrixCodeParent__c, MatrixCode__c
                                                FROM Document_Manager_Configuration__mdt
                                                WHERE
                                                    MatrixCodeParent__c = :docManagerConfiguration.MatrixCode__c
                                                    AND Context__c = :matriceFascicolazione.get(0).Context_DMC__c
                                            ]);
                                            dcmFigli.add(docManagerConfiguration);
                                        } else {
                                            System.debug('docManagerConfiguration is father is son ' + codiceTemplate);
                                            dcmFigli.addAll([
                                                SELECT Id, MatrixCodeParent__c, MatrixCode__c
                                                FROM Document_Manager_Configuration__mdt
                                                WHERE
                                                    MatrixCodeParent__c = :docManagerConfiguration.MatrixCodeParent__c
                                                    AND Context__c = :matriceFascicolazione.get(0).Context_DMC__c
                                            ]);
                                            dcmFigli.add([
                                                SELECT Id, MatrixCodeParent__c, MatrixCode__c
                                                FROM Document_Manager_Configuration__mdt
                                                WHERE
                                                    MatrixCode__c = :docManagerConfiguration.MatrixCodeParent__c
                                                    AND Context__c = :matriceFascicolazione.get(0).Context_DMC__c
                                            ]);
                                        }

                                        if (dcmFigli.size() > 0) {
                                            List<String> listaCodiciTemplate = new List<String>();
                                            for (Document_Manager_Configuration__mdt d : dcmFigli) {
                                                if (d.MatrixCode__c != codiceTemplate) {
                                                    listaCodiciTemplate.add(d.MatrixCode__c);
                                                }
                                            }

                                            if (listaCodiciTemplate.size() > 0) {
                                                List<Document_Manager__c> dmFigliProt = [
                                                    SELECT
                                                        Id,
                                                        CreatedDate,
                                                        Identificativo_documento__c,
                                                        Codifica_Documentale__c,
                                                        Oggetto_Relazionato__c,
                                                        UID__c,
                                                        Stato__c
                                                    FROM Document_Manager__c
                                                    WHERE
                                                        Oggetto_Relazionato__c = :documentManagertmp.Oggetto_Relazionato__c
                                                        AND Codifica_Documentale__c IN :listaCodiciTemplate
                                                        AND (
                                                            Stato__c = 'In attesa Fascicolazione'
                                                            OR Stato__c = 'In attesa Fascicolazione - Interlocutoria'
                                                        )
                                                ];
                                                if (dmFigliProt.size() > 0) {
                                                    List<Document_Manager__c> docDaAggiornare = new List<Document_Manager__c>();

                                                    for (Document_Manager__c dm : dmFigliProt) {
                                                        System.debug(
                                                            'agggg ' + dm.Codifica_Documentale__c + '   ' + dm.stato__c
                                                        );
                                                        if (
                                                            dm.Stato__c == 'In attesa Fascicolazione' ||
                                                            dm.Stato__c == 'In attesa Fascicolazione - Interlocutoria'
                                                        ) {
                                                            dm.Stato__c = 'Fascicolato';
                                                            dm.NumeroRegistrazioneAnnuo__c = documentManager.NumeroRegistrazioneAnnuo__c;
                                                            docDaAggiornare.add(dm);
                                                        }
                                                    }
                                                    update docDaAggiornare;
                                                }
                                            }
                                        }
                                    } catch (Exception e) {
                                        System.debug('Errore durante aggiornamento stati fascicolazione.');
                                        System.debug(
                                            'Err -> ' + e.getMessage() + '   ' + e.getStackTraceString()
                                        );
                                    }
                                }
                            } else {
                                cod = '400';
                                message = 'esiti null';
                                description = 'esiti null';
                            }
                        } catch (Exception e) {
                            System.debug('ERR MSG 1 -> ' + e.getMessage());
                            System.debug('ERR STS 1 -> ' + e.getStackTraceString());
                            System.debug('ERR CAUSE 1 -> ' + e.getStackTraceString());

                            cod = '400';
                            message = 'exception during the process of the request, possible no match for the bk';
                            description = e.getMessage();
                        }
                    }
                    try {
                        System.debug('documentManager -> ' + documentManager);
                        Document_Manager_Configuration__mdt docManagerConfiguration = [
                            SELECT
                                Id,
                                Nome_Documento__c,
                                applicationId__c,
                                codiceDocumento__c,
                                Record_type__c,
                                Canale_di_trasmissione_fascicolazione__c,
                                Inviare_PEC__c
                            FROM Document_Manager_Configuration__mdt
                            WHERE
                                MatrixCode__c = :documentManager.Codifica_Documentale__c
                                AND Context__c = :matriceFascicolazione.get(0).Context_DMC__c
                            LIMIT 1
                        ];

                        if (
                            String.isNotBlank(documentManager.DOC_dmpSchedaId__c) &&
                            documentManager.Fascicolato__c &&
                            docManagerConfiguration.Canale_di_trasmissione_fascicolazione__c == 'WEB'
                        ) {
                            inviaSchedaPec(
                                documentManager.DOC_dmpSchedaId__c,
                                docManagerConfiguration.Id,
                                documentManager.Id
                            );
                        }
                    } catch (Exception e) {
                        System.debug('ERR MSG 2 -> ' + e.getMessage());
                        System.debug('ERR STS 2 -> ' + e.getStackTraceString());
                        System.debug('ERR CAUSE 2 -> ' + e.getStackTraceString());
                    }

                    resp.cod = cod;
                    resp.message = message;
                    resp.description = description;
                }
            } catch (Exception e) {
                System.debug('ERR MSG -> ' + e.getMessage());
                System.debug('ERR STS -> ' + e.getStackTraceString());
                System.debug('ERR CAUSE -> ' + e.getStackTraceString());

                resp.cod = '400';
                resp.message = '';
                resp.description = 'EXCEPTION IS TROWN generic';
                if (RestContext.response != null) {
                    RestContext.response.addHeader('Content-Type', 'application/json');
                    RestContext.response.responseBody = Blob.valueOf(JSON.serialize(resp));
                }
            }
        }
        if (RestContext.response != null) {
            RestContext.response.addHeader('Content-Type', 'application/json');
            RestContext.response.responseBody = Blob.valueOf(JSON.serialize(resp));
        }
    }

    @future(callout=true)
    public static void inviaSchedaPec(String idScheda, String idDocManagerConfiguration, String idDM) {
        // TBD Riccardo Castellano
    }
}
