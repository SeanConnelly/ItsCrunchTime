/// Stands in for the sensor at the dock doors: on each call interval it sends the reading of the
/// day from <class>CrunchCoSim.DockReading</class>, the way a sensor would. A day that is not in the table has no reading.
Class CrunchCoSim.DockSensor Extends Ens.BusinessService
{

Parameter ADAPTER = "Ens.InboundAdapter";

Property Sensor As Ens.DataType.ConfigName [ InitialExpression = "Humidity Spells" ];

Property Location As %String [ InitialExpression = "LOC-WARE-001" ];

Parameter SETTINGS = "Sensor:Basic:selector?context={Ens.ContextSearch/ProductionItems?targets=1&productionName=@productionId},Location:Basic";

Method OnProcessInput(pInput As %RegisteredObject, Output pOutput As %RegisteredObject) As %Status
{
    set row = ##class(CrunchCoSim.DockReading).ByDayOpen(..Location, ##class(CrunchCo.Clock).Today())
    if '$isobject(row) return $$$OK
    set reading = ##class(CrunchCo.Msg.HumidityCheck).%New(), reading.Location = ..Location, reading.Measured = row.Humidity
    return ..SendRequestAsync(..Sensor, reading)
}

}
