/// What the simulated systems were told, in order.
Class CrunchCoSim.Log Extends %Persistent
{

Property LoggedAt As %TimeStamp [ InitialExpression = {$zdatetime($horolog, 3)} ];

Property Target As %String;

Property What As %String(MAXLEN = 64);

Property Reference As %String(MAXLEN = 64);

Property Body As %String(MAXLEN = 4000);

Index ByReference On (Target, What, Reference);

}
