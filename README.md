# EX_CdpGestioneFicheTriggerHandler — Test Class

Classe di test Apex per `EX_CdpGestioneFicheTriggerHandler`.

## File

- `force-app/main/default/classes/EX_CdpGestioneFicheTriggerHandler_Test.cls`
- `force-app/main/default/classes/EX_CdpGestioneFicheTriggerHandler_Test.cls-meta.xml`

## Setup dati

Allineato a `EXP_SetVariazioneGalileoTest`:

1. User System Administrator + PermissionSet `ExportFinancing`
2. Product2, Dominio Comuni GAL, Mapping Domini Galileo (TOF/NORMA/AMBITO/BU)
3. Account `IMP_Account_Cliente`
4. `Operazione_Export__c` (Fase `In delibera`, `BypassControlli__c = true`)
5. `Pool_Export__c` + `Linea_Export__c` (tranche auto-generata)
6. Update Scheda Istruttoria collegata all'operazione

I test girano in `System.runAs` sull'utente admin di setup. Tipologia fiche non definitiva: **`Preliminare`**.

## Coverage

| Scenario | Metodo |
|---|---|
| Mappa statica record type | `test_optFicheRecordTypesMap_populated` |
| Insert preliminare → Numero_Fiche + Scheda | `test_afterInsert_preliminare_updatesNumeroFicheAndScheda` |
| Insert definitiva → flag operazione | `test_afterInsert_definitiva_setsOperazioneFlag` |
| Insert bloccata (Erogata) | `test_afterInsert_denyWhenOperazioneErogata` |
| Update → Definitiva, ribaltamento Linea | `test_afterUpdate_toDefinitiva_ribaltamentoSuLinea` |
| Update → Definitiva, spread null su Linea | `test_afterUpdate_toDefinitiva_spreadNull_impostaRemunerazioneNull` |
| Update → Definitiva, ribaltamento Tranche | `test_afterUpdate_toDefinitiva_ribaltamentoSuTranche` |
| Update → Definitiva, spread null su Tranche | `test_afterUpdate_toDefinitiva_trancheSpreadNull` |
| Update bloccata (Erogata) | `test_beforeUpdate_denyWhenOperazioneErogata` |
| Update con BypassControlli | `test_beforeUpdate_allowWhenBypassControlli` |
| Delete definitiva senza Finance | `test_beforeDelete_definitiva_deniedWithoutFinance` |
| Delete definitiva con Finance | `test_beforeDelete_definitiva_okWithFinanceMembership` |
| Delete preliminare OK | `test_beforeDelete_preliminare_ok` |
| Delete bloccata (Chiusa Persa) | `test_beforeDelete_denyWhenOperazioneChiusaPersa` |
| Bulk insert | `test_afterInsert_bulk_updatesNumeroFiche` |
