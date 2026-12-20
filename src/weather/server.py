"""A simulated weather service, in a container of its own, outside IRIS.

It answers the way the public service Open-Meteo does (https://open-meteo.com/en/docs), for the one value that is used:

    GET /v1/forecast?latitude=40.27&longitude=-76.88&daily=relative_humidity_2m_max&start_date=2026-12-11&end_date=2026-12-17

The highest humidity of each day comes from src/dataset/humidity_forecast.csv, so the figures are the same after every install.
"""
import csv
import json
import os
from datetime import date, timedelta
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlsplit

PORT = 8080
DAILY = "relative_humidity_2m_max"
# Our own data, described in src/dataset/README.md. A day that is not in it is OTHER_DAYS.
DATA = os.environ.get("WEATHER_DATA", "/data/humidity_forecast.csv")
OTHER_DAYS = 60
with open(DATA, newline="", encoding="utf-8") as source:
    HUMIDITY = {row["ForecastDate"]: int(row["MaxHumidity"]) for row in csv.DictReader(source)}
MOST_DAYS = 16


def forecast(query):
    """The reply for a query. Raises ValueError when the query cannot be answered."""
    try:
        latitude, longitude = float(query["latitude"]), float(query["longitude"])
        first, last = date.fromisoformat(query["start_date"]), date.fromisoformat(query["end_date"])
    except KeyError as missing:
        raise ValueError(f"Parameter {missing} is required") from None
    if not (-90 <= latitude <= 90 and -180 <= longitude <= 180):
        raise ValueError("The place is not on the map")
    if query.get("daily") != DAILY:
        raise ValueError(f"The only daily value is {DAILY}")
    if not 0 <= (last - first).days < MOST_DAYS:
        raise ValueError(f"Ask for 1 to {MOST_DAYS} days")
    days = [(first + timedelta(n)).isoformat() for n in range((last - first).days + 1)]
    return {
        "latitude": latitude,
        "longitude": longitude,
        "daily_units": {"time": "iso8601", DAILY: "%"},
        "daily": {"time": days, DAILY: [HUMIDITY.get(day, OTHER_DAYS) for day in days]},
    }


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        url = urlsplit(self.path)
        if url.path != "/v1/forecast":
            return self.answer(404, {"error": True, "reason": "Not found"})
        try:
            self.answer(200, forecast({name: values[0] for name, values in parse_qs(url.query).items()}))
        except ValueError as problem:
            self.answer(400, {"error": True, "reason": str(problem)})

    def answer(self, status, body):
        data = json.dumps(body).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)


if __name__ == "__main__":
    print(f"weather: listening on port {PORT}", flush=True)
    ThreadingHTTPServer(("", PORT), Handler).serve_forever()
