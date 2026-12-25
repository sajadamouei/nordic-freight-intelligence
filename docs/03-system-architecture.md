# System Architecture

## 1. Architecture Overview

The platform follows a modular, layered architecture that
separates user interfaces, AI capabilities, business workflows,
operational data, and external system integrations.

## 2. Architecture Diagram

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

## 3. Technology Responsibilities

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

## 4. Business Modules

- Booking Management
- Shipment Readiness
- Exception Management
- AI Investigation
- System Integration
- Operational Analytics

Modules share a common data model and communicate through
explicit interfaces and reusable workflows.

## 5. Preliminary Data Model

The initial operational entities include:

- Customer
- Booking
- Shipment
- Document
- Validation Rule
- Validation Result
- Exception
- Investigation
- Integration Event
- Audit Record

Detailed schemas and relationships will be defined during
Dataverse implementation.

## 6. Data Ownership

Dataverse manages application-specific operational data,
validation results, exceptions, and investigation records.

The simulated TMS remains authoritative for transportation
execution data.

External systems communicate through defined API contracts.
External records are referenced or synchronized when necessary.

## 7. AI Architecture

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

## 8. Reliability and Security

The architecture supports:

- Role-based access
- Input validation
- Duplicate prevention and idempotency
- Error handling and controlled retries
- Human review of unresolved exceptions
- Operational audit logging
- Secure configuration management

## 9. Application Lifecycle Management

Power Platform components will be organized into solutions.

GitHub will maintain version-controlled documentation,
exported solution components, service code, synthetic datasets,
test cases, and evaluation results.

## 10. Initial Implementation Scope

The first implementation will establish:

1. A Power Platform solution.
2. Core Dataverse tables and relationships.
3. A synthetic shipment dataset.
4. A deterministic readiness validation workflow.
5. Automatic exception creation.
6. A basic operational dashboard.

AI investigation and external integrations will extend
this operational foundation.

## 11. Architecture Status

The [manual booking intake workflow](06-power-automate-workflows.md)
is implemented in Power Automate. It writes bookings directly to
Dataverse and uses the Source Event Key alternate key for uniqueness.

The broader architecture remains a proposal.

Technology choices and component boundaries may evolve
based on implementation findings, licensing constraints,
and evaluation results.
