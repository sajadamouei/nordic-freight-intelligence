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

Under development.

Batch A is complete in solution version `0.1.0.4`.
The manual booking intake flow validates requests, checks for
duplicates, and creates booking records in Dataverse.
See [Power Automate workflows](docs/06-power-automate-workflows.md)
for the field mappings, functional test results, and limitations.

## Data and Integration

The platform uses synthetic operational datasets, public reference
data, and simulated enterprise integrations to support reproducible
development, testing, and evaluation.
