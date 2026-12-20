Include %occStatus

/// What the Settings screen reads and saves. The values stay where IRIS keeps them: System Default Settings and lookup
/// tables. A saved value is checked against its range and recorded (<class>CrunchCo.SettingChange</class>).
Class CrunchCo.Screens.Settings
{

/// The role that may change settings.
Parameter ROLE = "Warehouse Manager";

ClassMethod Read() As %DynamicObject
{
    set out = ##class(CrunchCo.Screens.Tasks).Frame(), out.settings = {}, out.suppliers = [], out.who = [], out.roleNames = [], out.categories = []
    set defaults = ##class(CrunchCo.Settings).Defaults(), it = defaults.settings.%GetIterator()
    while it.%GetNext(, .s) {
        if 's.%IsDefined("min") continue
        do out.settings.%Set(s.name, {"value":(##class(CrunchCo.Settings).Get(s.name)), "installed":(s.value), "min":(s.min), "max":(s.max), "changed":(..Changed(s.name))})
    }
    set suppliers = ##class(CrunchCo.Screens.Tasks).Run("select uid, name from SC_Data.Supplier order by name")
    while suppliers.%Next() {
        set id = suppliers.%Get("uid"), row = ##class(CrunchCo.Facts).Contact(id), row.id = id, row.name = suppliers.%Get("name")
        set asked = ##class(CrunchCo.Screens.Tasks).Run("select count(*) as sent, sum(case when r.RepliedAt is not null then 1 else 0 end) as answered, avg(case when r.RepliedAt is not null then datediff('mi', q.AskedAt, r.RepliedAt) end) as minutes from CrunchCo_Msg.SupplierRequest q left join CrunchCo_Msg.SupplierReply r on r.Reference = q.Reference where q.SupplierId = ? and q.Reference is not null", id)
        do asked.%Next()
        set row.sent = +asked.%Get("sent"), row.answered = +asked.%Get("answered"), row.minutes = $select(asked.%Get("minutes") = "": "", 1: $fnumber(asked.%Get("minutes"), "", 0))
        set row.changed = ..Changed("SupplierContact:"_id_":")
        do out.suppliers.%Push(row)
    }
    set it = defaults.lookups.%GetIterator()
    while it.%GetNext(, .l) {
        if l.table = "WhoIsAsked" do out.who.%Push({"kind":(l.key), "role":(##class(CrunchCo.Facts).Lookup(l.table, l.key)), "installed":(l.value), "changed":(..Changed(l.table_":"_l.key))})
    }
    set roles = ##class(CrunchCo.Screens.Tasks).Run("select Name from Ens_Config.Item where Production = ? and ClassName = ? order by ID", ##class(CrunchCo.Settings).#PRODUCTION, "EnsLib.Workflow.Operation")
    while roles.%Next() { do out.roleNames.%Push(roles.%Get("Name")) }
    set location = ##class(CrunchCo.Spells).Location(), limit = ##class(CrunchCo.Spells).Limit(location)
    set out.humidity = {"location":(location), "limit":{"value":(limit.limit), "installed":70, "min":40, "max":95, "changed":(..Changed("HumidityLimit:"_location_":limit"))}, "days":{"value":(limit.days), "installed":1, "min":1, "max":7, "changed":(..Changed("HumidityLimit:"_location_":days"))}, "changed":(..Changed("HumiditySensitive:"))}
    set rows = ##class(CrunchCo.Screens.Tasks).Run("select distinct %EXACT(productCategory) as category from SC_Data.Product where type = ?", "Part")
    while rows.%Next() { do out.categories.%Push({"name":(rows.%Get("category")), "sensitive":(''##class(CrunchCo.Facts).Lookup("HumiditySensitive", "category:"_rows.%Get("category"), 0))}) }
    set out.connections = ##class(CrunchCo.Screens.Connections).Read()
    return out
}

/// Save changes: [{"setting":name,"value":v}, {"table":t,"key":k,"value":v}]. All of them are checked before any is saved.
ClassMethod Save(changes As %DynamicArray) As %Status
{
    if '##class(CrunchCo.Screens.Tasks).HasRole(..#ROLE) return $$$ERROR($$$GeneralError, "Only the warehouse manager can change settings")
    set it = changes.%GetIterator()
    while it.%GetNext(, .c) { set sc = ..Check(c) if $$$ISERR(sc) return sc }
    set it = changes.%GetIterator(), sc = $$$OK
    tstart
    while it.%GetNext(, .c) && $$$ISOK(sc) {
        set name = $select(c.setting '= "": c.setting, 1: c.table_":"_c.key)
        set was = $select(c.setting '= "": ##class(CrunchCo.Settings).Get(c.setting), 1: ##class(CrunchCo.Facts).Lookup(c.table, c.key))
        if was = c.value continue
        if c.setting '= "" { set sc = ##class(CrunchCo.Settings).Set(c.setting, c.value) } else { set sc = ##class(Ens.Util.LookupTable).%UpdateValue(c.table, c.key, c.value, 1) }
        if $$$ISERR(sc) quit
        set change = ##class(CrunchCo.SettingChange).%New(), change.name = name, change.was = was, change.now = c.value, change.changedBy = $username, change.changedAt = ##class(CrunchCo.Clock).Now()
        set sc = change.%Save()
    }
    if $$$ISERR(sc) trollback 1 return sc
    tcommit
    return $$$OK
}

/// A setting must be one the screen offers, and a number inside its range.
ClassMethod Check(c As %DynamicObject) As %Status [ Private ]
{
    set (min, max) = ""
    if c.setting '= "" {
        set it = ##class(CrunchCo.Settings).Defaults().settings.%GetIterator()
        while it.%GetNext(, .s) { if (s.name = c.setting) && s.%IsDefined("min") set min = s.min, max = s.max }
        if min = "" return $$$ERROR($$$GeneralError, "No setting "_c.setting)
    } elseif c.table = "HumidityLimit" {
        set min = $select($piece(c.key, ":", 2) = "limit": 40, 1: 1), max = $select($piece(c.key, ":", 2) = "limit": 95, 1: 7)
    } elseif c.table = "SupplierContact" {
        if $piece(c.key, ":", 2) = "hours" set min = 1, max = 168
        if ($piece(c.key, ":", 2) = "method") && '$listfind($listbuild("request", "telephone"), c.value) return $$$ERROR($$$GeneralError, "A supplier is sent a request or telephoned")
        if '$listfind($listbuild("hours", "method", "phone"), $piece(c.key, ":", 2)) return $$$ERROR($$$GeneralError, "No setting "_c.key)
    } elseif c.table = "WhoIsAsked" {
        if '##class(EnsLib.Workflow.RoleDefinition).%ExistsId(c.value) return $$$ERROR($$$GeneralError, "No role "_c.value)
    } elseif c.table '= "HumiditySensitive" {
        return $$$ERROR($$$GeneralError, "No table "_c.table)
    }
    if (min '= "") && ((c.value '? 1.N) || (c.value < min) || (c.value > max)) return $$$ERROR($$$GeneralError, $select(c.setting '= "": c.setting, 1: c.key)_" must be a whole number from "_min_" to "_max)
    return $$$OK
}

/// The last change of a setting: {was, now, by, at}, or "".
ClassMethod Changed(name As %String) As %DynamicObject [ Private ]
{
    set rows = ##class(CrunchCo.Screens.Tasks).Run("select top 1 name, was, now, changedBy, changedAt from CrunchCo.SettingChange where name "_$select($extract(name, *) = ":": "%STARTSWITH ?", 1: "= ?")_" order by ID desc", name)
    if 'rows.%Next() return ""
    return {"name":(rows.%Get("name")), "was":(rows.%Get("was")), "now":(rows.%Get("now")), "by":(rows.%Get("changedBy")), "at":(rows.%Get("changedAt"))}
}

}
