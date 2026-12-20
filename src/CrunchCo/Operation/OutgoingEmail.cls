/// Messages to stores and head office, by email.
Class CrunchCo.Operation.OutgoingEmail Extends Ens.BusinessOperation
{

Parameter ADAPTER = "EnsLib.EMail.OutboundAdapter";

Property Adapter As EnsLib.EMail.OutboundAdapter;

Parameter INVOCATION = "Queue";

Method Post(request As CrunchCo.Msg.Mail, Output response As Ens.Response) As %Status
{
    set mail = ##class(%Net.MailMessage).%New(), mail.Subject = request.Subject
    do mail.To.Insert(##class(CrunchCo.Facts).Lookup("MailAddress", request.Recipient, request.Recipient)), mail.TextData.Write(request.Text)
    return ..Adapter.SendMail(mail)
}

XData MessageMap
{
<MapItems>
  <MapItem MessageType="CrunchCo.Msg.Mail"><Method>Post</Method></MapItem>
</MapItems>
}

}
