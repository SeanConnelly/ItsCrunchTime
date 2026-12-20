/// Sends head office the short-dated stock report once a week, on the day in the setting ReportDay.
Class CrunchCo.Service.WeeklyReport Extends Ens.BusinessService
{

Parameter ADAPTER = "Ens.InboundAdapter";

Property Mail As Ens.DataType.ConfigName [ InitialExpression = "Outgoing Mail" ];

Parameter SETTINGS = "Mail:Basic:selector?context={Ens.ContextSearch/ProductionItems?targets=1&productionName=@productionId}";

Method OnProcessInput(pInput As %RegisteredObject, Output pOutput As %RegisteredObject) As %Status
{
    if $zdate(##class(CrunchCo.Clock).Today(), 12) '= ##class(CrunchCo.Settings).Get("ReportDay") return $$$OK
    if $extract(##class(CrunchCo.Reports).LastSent(), 1, 10) = ##class(CrunchCo.Clock).Date() return $$$OK
    return ..SendRequestAsync(..Mail, ##class(CrunchCo.Reports).ShortDatedMail())
}

}
