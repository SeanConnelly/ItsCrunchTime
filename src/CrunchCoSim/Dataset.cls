Include (%occStatus, %occErrors)

/// Loads our own dataset, the files in src/dataset, into its tables. The contest's data does not say what a carrier, a supplier or
/// a sensor would answer. src/dataset/README.md describes the files. The fourth file, humidity_forecast.csv, is read by the
/// weather service, which runs outside IRIS.
Class CrunchCoSim.Dataset
{

/// The file of each table.
Parameter FILES = {$listbuild($listbuild("carrier_tracking.csv", "CarrierTracking"), $listbuild("dock_readings.csv", "DockReading"), $listbuild("supplier_replies.csv", "SupplierReply"))};

/// Replace the rows of every table with those of the files in <var>folder</var>.
ClassMethod Load(folder As %String) As %Status
{
    set sc = $$$OK
    tstart
    for i = 1:1:$listlength(..#FILES) {
        set sc = ..LoadFile(##class(%File).NormalizeFilename($list($list(..#FILES, i), 1), folder), "CrunchCoSim."_$list($list(..#FILES, i), 2))
        if $$$ISERR(sc) quit
    }
    if $$$ISERR(sc) { trollback 1 } else { tcommit }
    return sc
}

/// One file. The first line names the columns; a value holds no comma.
ClassMethod LoadFile(file As %String, table As %String) As %Status [ Private ]
{
    set lines = ##class(%Stream.FileCharacter).%New(), lines.TranslateTable = "UTF8"
    set sc = lines.LinkToFile(file)
    if $$$ISERR(sc) return sc
    set head = $zstrip(lines.ReadLine(), ">W"), width = $length(head, ",")
    if head = "" return $$$ERROR($$$FileDoesNotExist, file)
    set insert = ##class(%SQL.Statement).%New(1)
    set sc = insert.%Prepare("insert into "_table_" ("_head_") values (?"_$replace($justify("", width - 1), " ", ", ?")_")")
    if $$$ISERR(sc) return sc
    set gone = ##class(%SQL.Statement).%ExecDirect(, "delete from "_table)
    if gone.%SQLCODE < 0 return $$$ERROR($$$SQLCode, gone.%SQLCODE, gone.%Message)
    while 'lines.AtEnd {
        set line = $zstrip(lines.ReadLine(), ">W")
        continue:line=""
        kill values
        set values = width
        for i = 1:1:width { set values(i) = $piece(line, ",", i) }
        set row = insert.%Execute(values...)
        if row.%SQLCODE < 0 return $$$ERROR($$$SQLCode, row.%SQLCODE, row.%Message_" in "_file_": "_line)
    }
    return $$$OK
}

}
