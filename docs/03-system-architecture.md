# System Architecture

## 1. Architecture Overview

The platform follows a modular, layered architecture that
separates user interfaces, AI capabilities, business workflows,
operational data, and external system integrations.

## 2. Target Architecture

The diagram shows the planned platform. Section 11 describes
the implemented components.

```mermaid
flowchart TD
    U[Business Users]

    U --> APP[Power Apps]
    U --> AGENT[Copilot Studio]

    APP <--> DV[(Dataverse)]
    APP --> PA[Power Automate]

    AGENT --> KB[Knowledge Sources]
    AGENT --> PA

    PA --> B[Booking Management]
    PA --> V[Readiness Validation]
    PA --> E[Exception Management]
    PA --> R[Reporting and Reconciliation]

    B <--> DV
    V <--> DV
    E <--> DV
    R <--> DV

    PA <--> API[Integration Layer]

    API <--> TMS[Simulated TMS]
    API <--> CUSTOMS[Customs Simulator]
    API <--> PUBLIC[Public Data Sources]

    EVAL[Evaluation Framework] -.-> DV
    EVAL -.-> AGENT
    EVAL -.-> PA

    classDef app fill:#EEE5FA,stroke:#703BA3,color:#45236B
    classDef flow fill:#E2EBFC,stroke:#2058AD,color:#17427F
    classDef data fill:#DEF1E5,stroke:#23734B,color:#195335

    class APP,AGENT app
    class PA,API flow
    class DV,KB data
```

## 3. Planned Technology Responsibilities

| Component | Responsibility |
|---|---|
| Power Apps | Operational dashboard and human review |
| Power Automate | Workflow orchestration and integration |
| Dataverse | Operational data and application state |
| Copilot Studio | AI investigation and tool execution |
| Power Fx | Application expressions and interface logic |
| Python and FastAPI | Simulated business systems and custom services |
| Knowledge sources | Regulatory and procedural information |
| Evaluation framework | Reproducible testing and performance measurement |

## 4. Planned Business Modules

- Booking Management
- Shipment Readiness
- Exception Management
- AI Investigation
- System Integration
- Operational Analytics

Modules share a common data model and communicate through
explicit interfaces and reusable workflows.

## 5. Dataverse Data Model

The [data model](05-data-model.md) covers eight implemented tables.
Batch B uses the existing Booking and Customer tables, their
relationship, and the Source Event Key alternate key.

## 6. Planned Data Ownership

Dataverse manages application-specific operational data,
validation results, exceptions, and investigation records.

The simulated TMS remains authoritative for transportation
execution data.

External systems communicate through defined API contracts.
External records are referenced or synchronized when necessary.

## 7. Planned AI Architecture

The AI layer supports:

- Structured information extraction
- Retrieval-augmented generation
- Tool-based investigation
- Evidence-based recommendations
- Authorized operational actions

AI-generated information is treated as unverified until
appropriate validation has been performed.

Deterministic rules and qualified human review govern
sensitive operational decisions.

## 8. Reliability and Security Goals

The architecture supports:

- Role-based access
- Input validation
- Duplicate prevention and idempotency
- Error handling and controlled retries
- Human review of unresolved exceptions
- Operational audit logging
- Secure configuration management

## 9. Application Lifecycle Management

The Nordic Freight Intelligence solution packages the Dataverse
schema, manual intake workflow, and operator application.

GitHub will maintain version-controlled documentation,
exported solution components, service code, synthetic datasets,
test cases, and evaluation results.

## 10. Planned Extensions

Future work includes deterministic booking validation, shipment
creation, readiness checks, automatic exception creation, operational
dashboards, AI extraction and investigation, and external integrations.

## 11. Architecture Status

The [manual booking intake workflow](06-power-automate-workflows.md)
is implemented in Power Automate. It writes bookings directly to
Dataverse and uses the Source Event Key alternate key for uniqueness.

In version `0.1.0.5`, the [operator application](07-operator-application.md)
reads and updates Dataverse records directly. Operators compare the
original request with structured fields and manually select a customer.
This lets them save incomplete bookings for later validation while
preserving the intake context in the review form.

Batch B reused the existing schema and Dataverse connection reference.
It added no connectors or validation workflows. The two unused
Office 365 Outlook connection references were removed. Email intake
remains deferred.

Technology choices and component boundaries may evolve
based on implementation findings, licensing constraints,
and evaluation results.
