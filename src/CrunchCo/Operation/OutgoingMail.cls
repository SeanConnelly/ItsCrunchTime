/// Messages to stores and head office, written to a folder as .eml files. A site with a mail server changes the item's class
/// to CrunchCo.Operation.OutgoingEmail and gives it the server's address.
Class CrunchCo.Operation.OutgoingMail Extends Ens.BusinessOperation
{

Parameter ADAPTER = "EnsLib.File.OutboundAdapter";

Property Adapter As EnsLib.File.OutboundAdapter;

Parameter INVOCATION = "Queue";

Method Write(request As CrunchCo.Msg.Mail, Output response As Ens.Response) As %Status
{
    set to = ##class(CrunchCo.Facts).Lookup("MailAddress", request.Recipient, request.Recipient)
    return ..Adapter.PutString(request.%Id()_".eml", "To: "_to_$char(13, 10)_"Subject: "_request.Subject_$char(13, 10, 13, 10)_request.Text)
}

XData MessageMap
{
<MapItems>
  <MapItem MessageType="CrunchCo.Msg.Mail"><Method>Write</Method></MapItem>
</MapItems>
}

}
