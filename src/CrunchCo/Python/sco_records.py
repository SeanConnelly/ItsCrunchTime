"""SCO's records as the facts order_rules.py needs, read with Embedded Python. See CrunchCo.OrderRules."""
import datetime

import iris
import order_rules


def rules():
    """The rules, with the records as they are now."""
    setting = lambda name: iris.cls("CrunchCo.Settings").Get(name)
    today = datetime.date.fromisoformat(iris.cls("CrunchCo.Clock").Date(0))
    rows = lambda sql: [list(r) for r in iris.sql.exec(sql)]
    day = lambda s: (datetime.date.fromisoformat(str(s)[:10]) - today).days if s else None
    n = lambda v: int(float(v or 0))

    sent, unreadable = {}, set()
    for line, units in rows("select purchaseOrderLineId, quantityShipped from SC_Data.SupplyShipmentLine"):
        sent[line] = sent.get(line, 0) + n(units)
    lines = []
    for id, part, status, ship, units, value, placed in rows("select l.uid, l.productId, o.orderStatus, isnull(l.requestedShipDate, o.requestedShipDate), l.quantity, l.value, o.orderPlacedDate from SC_Data.PurchaseOrderLine l join SC_Data.PurchaseOrder o on o.uid = l.purchaseOrderId where o.orderStatus in ('OPEN', 'PARTIALSHIP') and (l.status is null or l.status <> 'CANCELLED')"):
        left = n(units) - sent.get(id, 0)
        if left > 0 and not ship:
            unreadable.add(part)
        elif left > 0:
            lines.append([id, part, "Open" if status.upper() == "OPEN" else "PartialShip", day(ship), left, left * float(value or 0) / n(units), day(placed)])
    lots = []
    for part, expires, units, id, status in rows("select productId, expirationDate, quantity, uid, status from SC_Data.ProductInventory where quantity <> 0"):
        if not expires or n(units) < 0:
            unreadable.add(part)
        elif str(status or "").upper() != "HOLD":
            lots.append([part, day(expires), n(units), id])
    moving = [[part, day(ship), n(units), day(due)] for part, ship, units, due in rows("select l.productId, s.actualShipDate, l.quantityShipped, s.updatedEta from SC_Data.SupplyShipmentLine l join SC_Data.SupplyShipment s on s.uid = l.supplyShipmentId where s.actualTimeOfArrival is null and s.cancelledDateTime is null and s.actualShipDate is not null")]
    road = [day(b) - day(a) for a, b in rows("select actualShipDate, actualTimeOfArrival from SC_Data.SupplyShipment where actualTimeOfArrival is not null and actualShipDate is not null")]
    asked, placed, shipped = [], [], []
    for _, _, ship, arrived, ask, order in rows("select distinct l.supplyShipmentId, l.purchaseOrderId, s.actualShipDate, s.actualTimeOfArrival, o.requestedShipDate, o.orderPlacedDate from SC_Data.SupplyShipmentLine l join SC_Data.SupplyShipment s on s.uid = l.supplyShipmentId join SC_Data.PurchaseOrder o on o.uid = l.purchaseOrderId where s.actualShipDate is not null and o.requestedShipDate is not null"):
        shipped.append(day(ship) - day(ask))
        if arrived:
            asked.append(day(arrived) - day(ask))
            placed.append(day(arrived) - day(order))
    packed = {}
    for line, units in rows("select salesOrderLineId, quantityShipped from SC_Data.SalesShipmentLine"):
        packed[line] = packed.get(line, 0) + n(units)
    orders, owed = [], []
    for id, basket, units, due, order, status in rows("select l.uid, l.productId, l.quantity, o.committedShipDate, o.orderPlacedDate, o.orderStatus from SC_Data.SalesOrderLine l join SC_Data.SalesOrder o on o.uid = l.salesOrderId"):
        if order:
            orders.append([basket, day(order), n(units)])
        left = n(units) - packed.get(id, 0)
        if str(status).upper() in ("OPEN", "PARTIALSHIP") and left > 0 and due:
            owed.append([basket, day(due), left, day(order) or 0, id])
    recipe = [[b, p, n(q)] for b, p, q in rows("select productId, itemId, quantity from SC_Data.BOM")]
    unreadable.update(p for _, p, q in recipe if q <= 0)
    recipe = [r for r in recipe if r[2] > 0]
    mean = lambda table: {p: float(v) / float(q) for p, v, q in rows(f"select %EXACT(productId), sum(value), sum(quantity) from SC_Data.{table} where quantity > 0 and value is not null group by productId")}
    cost, price = mean("PurchaseOrderLine"), mean("SalesOrderLine")
    margin = {b: price.get(b, 0) - sum(cost.get(p, 0) * q for x, p, q in recipe if x == b) for b in {r[0] for r in recipe}}
    facts = {"shelf": int(setting("ShelfDays")), "act": 3 if today.weekday() == 4 else 2 if today.weekday() == 5 else 1, "lots": lots, "moving": moving, "lines": lines,
        "plan": [[b, day(s), n(d), float(q)] for b, s, d, q in rows("select productId, startDate, timeFrameDays, quantity from SC_Data.DemandPlan where startDate is not null and timeFrameDays > 0")],
        "orders": orders, "owed": owed, "recipe": recipe, "low": {p: n(q) for p, q in rows("select productId, quantityLowerThreshold from SC_Data.InventoryThreshold")},
        "road": road, "fromAsk": asked, "fromPlaced": placed, "early": max(0, -min(shipped, default=0)), "late": max(shipped, default=3), "margin": margin, "unreadable": sorted(unreadable)}
    least = int(setting("NewGoodsDays"))
    return order_rules.Rules(facts, lives=(least, least + 7, least + 14, 365))
