# EX_CdpGestioneFicheTriggerHandler — Test Class

Classe di test Apex per `EX_CdpGestioneFicheTriggerHandler`.

## File

- `force-app/main/default/classes/EX_CdpGestioneFicheTriggerHandler_Test.cls`
- `force-app/main/default/classes/EX_CdpGestioneFicheTriggerHandler_Test.cls-meta.xml`

## Copertura

| Scenario | Metodo di test |
|---|---|
| Mappa statica record type | `test_optFicheRecordTypesMap_populated` |
| Insert provvisoria → `Numero_Fiche__c` + link Scheda | `test_afterInsert_provvisoria_updatesNumeroFicheAndScheda` |
| Insert definitiva → flag operazione | `test_afterInsert_definitiva_setsOperazioneFlag` |
| Insert bloccata (Fase Erogata) | `test_afterInsert_denyWhenOperazioneErogata` |
| Update → Definitiva, 1 tranche → ribaltamento Linea | `test_afterUpdate_toDefinitiva_ribaltamentoSuLinea` |
| Update → Definitiva, spread null su Linea | `test_afterUpdate_toDefinitiva_spreadNull_impostaRemunerazioneNull` |
| Update → Definitiva, N tranche → ribaltamento Tranche | `test_afterUpdate_toDefinitiva_ribaltamentoSuTranche` |
| Update → Definitiva, spread null su Tranche | `test_afterUpdate_toDefinitiva_trancheSpreadNull` |
| Update bloccata (Fase Erogata) | `test_beforeUpdate_denyWhenOperazioneErogata` |
| Update consentita con `BypassControlli__c` | `test_beforeUpdate_allowWhenBypassControlli` |
| Delete definitiva senza Finance | `test_beforeDelete_definitiva_deniedWithoutFinance` |
| Delete definitiva con Finance | `test_beforeDelete_definitiva_okWithFinanceMembership` |
| Delete provvisoria OK | `test_beforeDelete_provvisoria_ok` |
| Delete bloccata (Chiusa Persa) | `test_beforeDelete_denyWhenOperazioneChiusaPersa` |
| Bulk insert | `test_afterInsert_bulk_updatesNumeroFiche` |

## Note per il deploy

1. Deployare solo la test class sull'org dove esiste già l'handler e il trigger su `Gestione_Fiche_Export__c`.
2. Adeguare `@TestSetup` se Operazione/Linea/Tranche/Scheda hanno validation rule o campi obbligatori specifici dell'org.
3. Verificare che i valori picklist `Tipologia_fiches__c` (`Provvisoria` / `Definitiva`) e `Fase__c` (`Erogata`, `Chiusa Persa`, `In Istruttoria`) siano validi nell'org; in caso contrario sostituirli con valori equivalenti.
4. Il gruppo `Finance` (DeveloperName) viene creato in test se assente; se esiste già viene riusato.
