/// Components by what stock and deliveries cover: Short, Over or Covered. The figures come from <class>CrunchCo.Projection</class>.
/// Kept current by the production item Cube Refresh.
Class CrunchCo.Cube.ComponentCover Extends %DeepSee.CubeDefinition [ DependsOn = (SC.Data.Product, CrunchCo.Projection) ]
{

XData Cube [ XMLNamespace = "http://www.intersystems.com/deepsee" ]
{
<cube xmlns="http://www.intersystems.com/deepsee" name="CCComponentCover" displayName="Component cover" description="Each component, and whether stock and deliveries cover it, fall short, or are more than is needed" sourceClass="SC.Data.Product" countMeasureName="%COUNT" defaultListing="CCComponentCoverListing">
  <dimension name="level" displayName="Cover" hasAll="false">
    <hierarchy name="H1"><level name="level" sourceExpression="##class(CrunchCo.Projection).Level(%source.uid)" nullReplacement="None"/></hierarchy>
  </dimension>
  <dimension name="component" displayName="Component" hasAll="false">
    <hierarchy name="H1"><level name="component" sourceProperty="uid" nullReplacement="None"/></hierarchy>
  </dimension>
  <listing name="CCComponentCoverListing" listingType="table" fieldList="uid,name,productCategory"/>
</cube>
}

}
