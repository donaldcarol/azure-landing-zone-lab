import logging
import os

from microsoft.opentelemetry import use_microsoft_opentelemetry

use_microsoft_opentelemetry(
    enable_azure_monitor=True,
    azure_monitor_connection_string=os.environ[
        "APPLICATIONINSIGHTS_CONNECTION_STRING"
    ],
    logger_name=__name__,
    azure_monitor_enable_live_metrics=False,
    azure_monitor_enable_performance_counters=False,
)

from flask import Flask

app = Flask(__name__)
app.logger.setLevel(logging.INFO)


@app.get("/")
def home():
    app.logger.info("Homepage requested")
    return {"message": "Hello from the Azure Landing Zone lab!"}


@app.get("/error")
def error():
    raise RuntimeError("Intentional error for the monitoring lab")


if __name__ == "__main__":
    app.run(
        host="127.0.0.1",
        port=5000,
        debug=False,
        use_reloader=False,
    )

    