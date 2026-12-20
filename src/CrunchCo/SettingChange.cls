/// One change of a setting on the Settings screen: what, from, to, who and when.
Class CrunchCo.SettingChange Extends %Persistent
{

/// The setting, or "table:key" for a row of a lookup table.
Property name As %String(MAXLEN = 128) [ Required ];

Property was As %String(MAXLEN = 256);

Property now As %String(MAXLEN = 256);

Property changedBy As %String(MAXLEN = 128);

Property changedAt As %String(MAXLEN = 19);

Index ByName On name;

}
