/// Readings sent by the sensor at the dock doors, as JSON over HTTP: POST {"location": "...", "humidity": 62}. The call comes
/// in through <class>CrunchCo.REST</class>.
Class CrunchCo.Service.HumiditySensor Extends Ens.BusinessService
{

Property SpellProcess As Ens.DataType.ConfigName [ InitialExpression = "Humidity Spells" ];

Parameter SETTINGS = "SpellProcess:Basic:selector?context={Ens.ContextSearch/ProductionItems?targets=1&productionName=@productionId}";

Method OnProcessInput(pInput As CrunchCo.Msg.HumidityCheck, Output pOutput As %RegisteredObject) As %Status
{
    if (pInput.Measured = "") || (pInput.Measured < 0) || (pInput.Measured > 100) return $$$ERROR($$$GeneralError, "A reading is a percentage from 0 to 100")
    return ..SendRequestAsync(..SpellProcess, pInput)
}

}
