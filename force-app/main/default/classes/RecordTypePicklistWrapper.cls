public class RecordTypePicklistWrapper {

    @AuraEnabled
    public String recordTypeName;

    @AuraEnabled
    public List<String> selectedValues;

    @AuraEnabled
    public List<String> unselectedValues;

    @AuraEnabled
    public Integer totalValues;

    @AuraEnabled
    public Integer selectedCount;

    @AuraEnabled
    public Integer unselectedCount;
}