// DEPLOY-MARKER: v1-20261217-cdp-exp-utility-75pct
/**
 * Test CDP_EXP_Utility — target >= 75%.
 * Classe originale NON modificata — deploy SOLO questa test class.
 */
@IsTest
private class CDP_EXP_Utility_Test {

    @IsTest
    static void test_wrappers() {
        CDP_EXP_Utility.ResponseBodyError bodyErr = new CDP_EXP_Utility.ResponseBodyError();
        bodyErr.messaggio = 'msg';
        bodyErr.causa = 'causa';

        CDP_EXP_Utility.ResponseToReturn toReturn = new CDP_EXP_Utility.ResponseToReturn();
        toReturn.messaggio = 'ok';
        toReturn.responseResult = true;

        System.assertEquals('msg', bodyErr.messaggio);
        System.assertEquals('causa', bodyErr.causa);
        System.assertEquals('ok', toReturn.messaggio);
        System.assertEquals(true, toReturn.responseResult);
        System.assertEquals(false, new CDP_EXP_Utility.ResponseToReturn().responseResult);
    }

    @IsTest
    static void test_saveResponseOnErrorLog_withValues() {
        Test.startTest();
        CDP_EXP_Utility.saveResponseOnErrorLog(
            'CDP_EXP_Utility_Test',
            'test_saveResponseOnErrorLog_withValues',
            'param-1',
            '{"request":true}',
            'error-detail'
        );
        Test.stopTest();

        CDP_Errors_Log__c logRow = [
            SELECT
                CDP_Failed_Class__c,
                CDP_Failed_Method__c,
                CDP_Parameters__c,
                CDP_Logged_User__c,
                FullRequest__c,
                CDP_Request__c,
                CDP_Error_Log__c
            FROM CDP_Errors_Log__c
            WHERE CDP_Failed_Class__c = 'CDP_EXP_Utility_Test'
            ORDER BY CreatedDate DESC
            LIMIT 1
        ];
        System.assertEquals('CDP_EXP_Utility_Test', logRow.CDP_Failed_Class__c);
        System.assertEquals('test_saveResponseOnErrorLog_withValues', logRow.CDP_Failed_Method__c);
        System.assertEquals('param-1', logRow.CDP_Parameters__c);
        System.assertEquals(UserInfo.getUserId(), logRow.CDP_Logged_User__c);
        System.assertEquals('{"request":true}', logRow.FullRequest__c);
        System.assertEquals('{"request":true}', logRow.CDP_Request__c);
        System.assertEquals('error-detail', logRow.CDP_Error_Log__c);
    }

    @IsTest
    static void test_saveResponseOnErrorLog_blankValues() {
        Test.startTest();
        CDP_EXP_Utility.saveResponseOnErrorLog(null, '', null, '', null);
        Test.stopTest();

        CDP_Errors_Log__c logRow = [
            SELECT
                CDP_Failed_Class__c,
                CDP_Failed_Method__c,
                CDP_Parameters__c,
                FullRequest__c,
                CDP_Request__c,
                CDP_Error_Log__c,
                CDP_Logged_User__c
            FROM CDP_Errors_Log__c
            WHERE CDP_Logged_User__c = :UserInfo.getUserId()
            ORDER BY CreatedDate DESC
            LIMIT 1
        ];
        System.assertEquals('', logRow.CDP_Failed_Class__c);
        System.assertEquals('', logRow.CDP_Failed_Method__c);
        System.assertEquals('', logRow.CDP_Parameters__c);
        System.assertEquals('', logRow.FullRequest__c);
        System.assertEquals('', logRow.CDP_Request__c);
        System.assertEquals('', logRow.CDP_Error_Log__c);
        System.assertEquals(UserInfo.getUserId(), logRow.CDP_Logged_User__c);
    }
}
