@RestResource(urlMapping='/export/fascicolazioni/*')
global with sharing class EXP_CallbackFascicolazioneManager {

    public class ResponseFascicolazioneW {
        public String cod;
        public String message;
        public String description;
    }

    @HttpPut
    global static void callbackFascicolazione() {
        ResponseFascicolazioneW resp = new ResponseFascicolazioneW();
        RestRequest request = RestContext.request;
        List<String> URIParameters = request.requestURI.split('/');

        // Solo URI[5] = context fascicolazione (evita match su '' / export / services)
        String contextFasc = URIParameters.size() > 5 ? URIParameters[5] : null;
        List<Matrice_fascicolazione_callback__mdt> matriceFascicolazione =
            new List<Matrice_fascicolazione_callback__mdt>();
        if (String.isNotBlank(contextFasc)) {
            matriceFascicolazione = [
                SELECT Id, Context_DMC__c, Context_Fascicolazione__c
                FROM Matrice_fascicolazione_callback__mdt
                WHERE Context_Fascicolazione__c = :contextFasc
            ];
        }

        if (matriceFascicolazione.isEmpty()) {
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
                String area = URIParameters.size() > 5 ? URIParameters[5] : null;
                String bk = URIParameters.size() > 6 ? URIParameters[6] : null;
                String gid = URIParameters.size() > 7 ? URIParameters[7] : null;

                Boolean ping = false;
                if (request.params.containsKey('ping')) {
                    ping = request.params.get('ping') == 'true';
                }

                if (ping) {
                    resp.cod = '200';
                    resp.message = 'PING';
                    resp.description = 'PING';
                } else {
                    String cod = '200';
                    String message = 'OK';
                    String description = '';
                    Document_Manager__c documentManagertmp;
                    Document_Manager__c documentManager;
                    String codiceTemplate = null;

                    if (String.isBlank(area) || String.isBlank(bk) || String.isBlank(gid)) {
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

                                    if (docResp.Esiti.registrazione != null) {
                                        documentManager.DOC_dmpSchedaId__c = docResp.esiti.registrazione.dmpSchedaID;
                                        // Error:null non deve fallire: serve Message valorizzato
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
                                            documentManager.NumeroRegistrazioneAnnuo__c =
                                                docResp.Esiti.registrazione.numeroRegistrazioneAnnuo;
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
                                            documentManager.Causale_Errore__c =
                                                docResp.Esiti.Fascicolazione.Error.Message;
                                        } else {
                                            documentManager.Stato__c = 'Fascicolato';
                                            documentManager.Causale_Errore__c = '';
                                            documentManager.Fascicolato__c = true;
                                            if (docResp.Esiti.registrazione != null) {
                                                documentManager.NumeroRegistrazioneAnnuo__c =
                                                    docResp.Esiti.registrazione.numeroRegistrazioneAnnuo;
                                            }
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

                                if (documentManager != null && documentManager.Stato__c == 'Fascicolato') {
                                    try {
                                        Document_Manager_Configuration__mdt docManagerConfiguration = [
                                            SELECT Id, MatrixCodeParent__c, MatrixCode__c
                                            FROM Document_Manager_Configuration__mdt
                                            WHERE
                                                MatrixCode__c = :codiceTemplate
                                                AND Context__c = :matriceFascicolazione.get(0).Context_DMC__c
                                            LIMIT 1
                                        ];

                                        List<Document_Manager_Configuration__mdt> dcmFigli =
                                            new List<Document_Manager_Configuration__mdt>();
                                        if (String.isBlank(docManagerConfiguration.MatrixCodeParent__c)) {
                                            dcmFigli.addAll([
                                                SELECT Id, MatrixCodeParent__c, MatrixCode__c
                                                FROM Document_Manager_Configuration__mdt
                                                WHERE
                                                    MatrixCodeParent__c = :docManagerConfiguration.MatrixCode__c
                                                    AND Context__c = :matriceFascicolazione.get(0).Context_DMC__c
                                            ]);
                                            dcmFigli.add(docManagerConfiguration);
                                        } else {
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

                                        if (!dcmFigli.isEmpty()) {
                                            List<String> listaCodiciTemplate = new List<String>();
                                            for (Document_Manager_Configuration__mdt d : dcmFigli) {
                                                if (d.MatrixCode__c != codiceTemplate) {
                                                    listaCodiciTemplate.add(d.MatrixCode__c);
                                                }
                                            }

                                            if (!listaCodiciTemplate.isEmpty()) {
                                                List<Document_Manager__c> dmFigliProt = [
                                                    SELECT
                                                        Id,
                                                        Codifica_Documentale__c,
                                                        Oggetto_Relazionato__c,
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
                                                if (!dmFigliProt.isEmpty()) {
                                                    List<Document_Manager__c> docDaAggiornare =
                                                        new List<Document_Manager__c>();
                                                    for (Document_Manager__c dm : dmFigliProt) {
                                                        if (
                                                            dm.Stato__c == 'In attesa Fascicolazione' ||
                                                            dm.Stato__c ==
                                                                'In attesa Fascicolazione - Interlocutoria'
                                                        ) {
                                                            dm.Stato__c = 'Fascicolato';
                                                            dm.NumeroRegistrazioneAnnuo__c =
                                                                documentManager.NumeroRegistrazioneAnnuo__c;
                                                            docDaAggiornare.add(dm);
                                                        }
                                                    }
                                                    if (!docDaAggiornare.isEmpty()) {
                                                        update docDaAggiornare;
                                                    }
                                                }
                                            }
                                        }
                                    } catch (Exception e) {
                                        System.debug(
                                            'Errore durante aggiornamento stati fascicolazione. ' + e.getMessage()
                                        );
                                    }
                                }
                            } else {
                                cod = '400';
                                message = 'esiti null';
                                description = 'esiti null';
                            }
                        } catch (Exception e) {
                            cod = '400';
                            message =
                                'exception during the process of the request, possible no match for the bk';
                            description = e.getMessage();
                        }
                    }

                    try {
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
                    }

                    resp.cod = cod;
                    resp.message = message;
                    resp.description = description;
                }
            } catch (Exception e) {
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
