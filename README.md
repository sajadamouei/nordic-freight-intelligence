# Nordic Freight Intelligence Platform

An enterprise AI and automation platform built with Microsoft Power Platform for Nordic road freight operations.

## Business objective

Improve operational efficiency, data quality, cross-border shipment readiness, and exception resolution through intelligent automation and AI-assisted decision-making.

## Planned capabilities

- Intelligent freight booking
- NVIT and Digitoll documentation workflows
- AI-assisted shipment investigation
- Exception management
- Multi-system integration
- Operational dashboards
- Quantitative evaluation

## Technology stack

- Microsoft Power Apps
- Microsoft Power Automate
- Microsoft Dataverse
- Microsoft Copilot Studio
- Python and REST APIs

## Project status

The current solution version is `0.1.0.5` (Batch B).

Batch A introduced manual booking intake in version `0.1.0.4`.
The flow checks inputs, prevents duplicate bookings, and creates
Dataverse records.
See [Power Automate workflows](docs/06-power-automate-workflows.md)
for the field mappings, functional test results, and limitations.

Batch B adds **Nordic Freight Operations**, a model-driven Power Apps
application. Operators can review incoming requests, link customers,
and save route, cargo, and pickup details for later validation.
See the [operator application](docs/07-operator-application.md)
for the workspace, synthetic fixtures, and test results.

Deterministic booking validation, shipment creation, AI extraction,
agent capabilities, and email integration remain planned.

## Data and Integration

The platform uses synthetic operational datasets, public reference
data, and simulated enterprise integrations to support reproducible
development, testing, and evaluation.
