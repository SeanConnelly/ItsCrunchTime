# The Crunch Time SCO dataset

Four files of invented data that add what the contest's dataset does not have: what the carriers, the suppliers, a weather service and a sensor at the dock would answer. The contest's dataset says that a shipment has no delivery recorded. `carrier_tracking.csv` says where it is.

The answers are made up, by simple rules applied to the contest's records. They say nothing about a real carrier or supplier. The dates and numbers are fixed, so every install gives the same result.

| File | Rows | What it holds | Used by |
|---|---|---|---|
| `carrier_tracking.csv` | 380 | The carrier's record of each shipment that has no delivery in the contest's data | The simulated carriers, which answer Crunch Time SCO over HTTP |
| `supplier_replies.csv` | 12 | How each of the six suppliers answers two questions | The simulated suppliers, which answer with files |
| `humidity_forecast.csv` | 52 | The highest humidity forecast for each day, 11 December to 31 January | The weather service, a Python program outside IRIS |
| `dock_readings.csv` | 52 | The highest humidity measured at the dock on each day | The simulated sensor |

The install loads `carrier_tracking.csv`, `supplier_replies.csv` and `dock_readings.csv` into three new IRIS tables, in the schema `CrunchCoSim`. The weather service reads `humidity_forecast.csv` itself.

## carrier_tracking.csv

Table `CrunchCoSim.CarrierTracking`. `ShipmentId` joins to `uid` in `SC_Data.SalesShipment` (shipments to stores) or `SC_Data.SupplyShipment` (shipments from suppliers).

| Column | Meaning |
|---|---|
| `ShipmentId` | The shipment in the contest's data |
| `Carrier` | UPS, FedEx or DHL, as in the contest's data |
| `Outcome` | `Delivered`, or `Lost` when the carrier cannot account for it (4 shipments) |
| `LastScanAt` | The last scan of a lost shipment |
| `LastScanPlace` | Where it was last scanned on the way |
| `DeliveredAt` | When it arrives. Until that day has passed, the carrier gives it as an estimate |
| `SignedBy` | Who signed for it |

## supplier_replies.csv

Table `CrunchCoSim.SupplierReply`. `SupplierId` joins to the contest's suppliers.

| Column | Meaning |
|---|---|
| `SupplierId` | The supplier |
| `Question` | `ShipDate`: when will a late order ship? `BringForward`: can an order ship earlier? |
| `Replies` | 1 if the supplier replies, 0 if not |
| `ShipDate` | The day in the reply. Empty: the day that was asked for |

## humidity_forecast.csv

| Column | Meaning |
|---|---|
| `ForecastDate` | The day |
| `LocationId` | The warehouse in the contest's locations |
| `MaxHumidity` | The highest relative humidity forecast, in percent |

## dock_readings.csv

Table `CrunchCoSim.DockReading`.

| Column | Meaning |
|---|---|
| `ReadingDate` | The day |
| `LocationId` | The warehouse in the contest's locations |
| `Humidity` | The highest relative humidity measured, in percent |

## Try a change

This makes the carrier lose a shipment of 3 baskets to Giftly Online, which is closed as delivered after the install. Run it in the Management Portal, in System Explorer, SQL, namespace `SC`:

```sql
UPDATE CrunchCoSim.CarrierTracking SET Outcome = 'Lost' WHERE ShipmentId = '0ae3511b-853c-4c24-99e9-30d97de5d1e3'
```

Then run `./reset.sh`. Within about five minutes a third lost delivery is on the **Issues** screen, where the install has two. `./reset.sh` does not change this table. To undo the change, set `Outcome` to `Delivered` and run it again.

Nothing in this folder comes from the contest's files except the shipment, supplier and location identifiers and the names of the carriers.
