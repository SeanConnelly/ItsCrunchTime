/// What the screens ask the production to do, beyond SCO's own calls: put an issue aside, carry out a decision of head office,
/// send the weekly report. Called by <class>CrunchCo.REST</class>.
Class CrunchCo.Service.Screens Extends Ens.BusinessService
{

Property PuttingAside As Ens.DataType.ConfigName [ InitialExpression = "Putting Aside" ];

Property HeadOffice As Ens.DataType.ConfigName [ InitialExpression = "Head Office Decision" ];

Property Mail As Ens.DataType.ConfigName [ InitialExpression = "Outgoing Mail" ];

Parameter SETTINGS = "PuttingAside:Basic:selector?context={Ens.ContextSearch/ProductionItems?targets=1&productionName=@productionId},HeadOffice:Basic:selector?context={Ens.ContextSearch/ProductionItems?targets=1&productionName=@productionId},Mail:Basic:selector?context={Ens.ContextSearch/ProductionItems?targets=1&productionName=@productionId}";

Method OnProcessInput(pInput As Ens.Request, Output pOutput As %RegisteredObject) As %Status
{
    if pInput.%IsA("CrunchCo.Msg.PutAside") return ..SendRequestSync(..PuttingAside, pInput, .pOutput)
    if pInput.%IsA("CrunchCo.Msg.HeadOfficeDecision") return ..SendRequestAsync(..HeadOffice, pInput)
    if pInput.%IsA("CrunchCo.Msg.Mail") return ..SendRequestAsync(..Mail, pInput)
    return $$$ERROR($$$GeneralError, "Not something the screens ask for: "_pInput.%ClassName(1))
}

}
