/// What the views for a reporting tool need and SQL alone cannot say. The rules are the solution's own.
Class CrunchCo.BI.Functions
{

/// The day counted as today.
ClassMethod Today() As %Date [ SqlName = Today, SqlProc ]
{
    return ##class(CrunchCo.Clock).Today()
}

/// Short, Over, Covered or NotUsed.
ClassMethod Cover(productId As %String) As %String(MAXLEN=20) [ SqlName = Cover, SqlProc ]
{
    return ##class(CrunchCo.Projection).Level(productId)
}

/// The number to call for a supplier that takes requests by telephone only, or "".
ClassMethod Telephone(supplierId As %String) As %String(MAXLEN=40) [ SqlName = Telephone, SqlProc ]
{
    return ##class(CrunchCo.Facts).Contact(supplierId).phone
}

}
