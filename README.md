# Nordic Freight Intelligence

**Freight booking automation, cross-border shipment readiness and operational exception management with Microsoft Power Platform.**

Nordic Freight Intelligence is a modular enterprise application designed to help freight operators capture transportation requests, improve data quality and identify missing or conflicting shipment information before it causes delays. It brings together an operational Power Apps workspace, Power Automate workflows, Dataverse and a planned AI-assisted investigation layer.

**Current release:** `0.1.0.5` — working booking intake and operator workspace, with automated Dataverse integrity verification. Deterministic booking validation is the current development milestone.

## Business problem and industry context

Freight operators receive information through emails, documents, customer portals and system integrations. Incomplete or conflicting data creates manual investigation, customer follow-ups and processing delays. Cross-border transportation makes timely and accurate information particularly important.

The project is motivated by publicly documented challenges in Nordic logistics:

| Industry evidence | Solution opportunity |
| --- | --- |
| [DSV Road – NVIT information requirements, 3 June 2026](https://www.dsv.com/nb-no/om-dsv/press/news/oppdatering-om-informasjonskrav-i-nvitordningen-2652742). Customer groups used different submission methods, including electronic integrations and manual email. Missing information could lead to delays and higher costs. | Unified intake, data normalization and earlier detection of incomplete information. |
| [DSV Road – Digitoll transition, 11 September 2026](https://www.dsv.com/nb-no/om-dsv/press/news/digitoll-trafikkforstyrrelser-2916422). The transition highlighted the need for timely, accurate and complete documentation for imports. | Documentation-readiness checks and exception management before transport progresses. |
| [DSV Capital Markets Day, 12 May 2026, Road division, pp. 106–117](https://investor.dsv.com/static-files/befe2d40-dfaa-48e2-b753-8a1abd7a45e6#page=116). Page 116 describes AI-supported booking document processing and customer service across multiple systems. | Integrate document intelligence, business workflows and evidence-based shipment investigation. |

NVIT concerns domestic Norwegian freight transported via neighboring countries; Digitoll relates to digital reporting for imports. [Norwegian Customs' March 2027 milestone](https://www.toll.no/en/corporate/digitoll/goods-must-be-declared-before-border-crossing-1-march-2027) further reinforces the need for timely information.

These public sources motivate an independent design, not a reproduction of any company's internal systems or an assertion that its historical workflows remain unchanged.

## Solution architecture

```mermaid
flowchart TD
    A["Booking request"] --> B["Power Automate: intake and duplicate checks"]
    B --> C[("Dataverse: booking and source evidence")]
    C <--> D["Power Apps: operator review and enrichment"]
    D -.-> E["Versioned business-rule validation"]
    E -.-> F["Shipment and documentation readiness"]
    E -.-> G["Exception review and correction"]
    F -.-> G
    G -.-> D
    H["Copilot Studio: investigation and approved actions"] -.-> G
    I["Simulated transportation APIs"] -.-> F

    classDef implemented fill:#dcefe5,stroke:#42805d,color:#173d29
    classDef planned fill:#edf1f7,stroke:#788ba2,color:#26384d
    class A,B,C,D implemented
    class E,F,G,H,I planned
```

**Solid connections:** implemented workflow. **Dashed connections:** capabilities under development or planned.

The design separates deterministic validation from AI-assisted extraction and investigation. Operators retain control over corrections and sensitive decisions.

## Example: Gothenburg to Oslo

A customer requests transportation of 12 pallets of industrial equipment weighing 4,800 kg.

1. **Intake:** Power Automate stores the request and assigns a booking reference. Resubmitting the same event ID skips duplicate creation.
2. **Operator review:** In Nordic Freight Operations, the operator links the customer and records route, cargo and pickup information while retaining the original request.
3. **Incomplete requests:** Missing information can be left blank and saved for later review. Operators do not need to invent values.

These steps are implemented. The next stages introduce automated validation, traceable rule outcomes, exception resolution and shipment creation.

## Implementation and technology

| Technology | Capability |
| --- | --- |
| **Power Apps** | Working model-driven operator application, booking and customer forms, operational views. |
| **Power Automate** | Working intake, input validation, duplicate checks and failure handling. |
| **Dataverse** | Shared relational model for customers, bookings, shipments, documents, validation rules, runs, results and exceptions. |
| **Dataverse Web API / PowerShell** | Implemented metadata verification, relationship protection, backups and automated integrity tests. |
| **Copilot Studio** | Planned knowledge retrieval, tool-based investigation and human-approved actions. |
| **Python / REST APIs** | Planned external freight-system simulation and reproducible scenario generation. |

### Verification

| Verified component | Result |
| --- | --- |
| Dataverse schema | 8 tables and 92 project-specific columns |
| Relationships | 11 with restricted deletion |
| Alternate keys | 10 active |
| Offline automation tests | 10 passed |
| Intake functional tests | 5 passed |
| Operator application tests | 7 passed, 1 partial pass |

Results are documented in the [evaluation strategy](docs/04-evaluation-strategy.md), [workflow tests](docs/06-power-automate-workflows.md) and [operator tests](docs/07-operator-application.md). The partial pass concerns full runtime verification of view exclusions.

## Expected business value

- **Less manual work:** automate repetitive intake and information checks.
- **Higher data quality:** prevent duplicate processing and detect missing or inconsistent information.
- **Earlier exception resolution:** surface issues before downstream processing.
- **Better traceability:** preserve source data, operational records and validation evidence.

The evaluation plan will use synthetic scenarios and known expected outcomes to measure detection accuracy, workflow reliability, processing time and manual intervention. Operational savings have not yet been measured.

## Explore the project

| Resource | What to review |
| --- | --- |
| [Business context](docs/01-business-context.md) | Research and operational challenges |
| [Business requirements](docs/02-business-requirements.md) | Functional requirements and success criteria |
| [System architecture](docs/03-system-architecture.md) | Architecture and design decisions |
| [Operator application](docs/07-operator-application.md) | Working forms, views and example scenarios |
| [Power Automate workflows](docs/06-power-automate-workflows.md) | Implemented logic, mappings and error handling |
| [Dataverse data model](docs/05-data-model.md) | Schema and integrity constraints |
| [Administration scripts](scripts/dataverse/) | Web API automation and test suite |
| [Power Platform solution source](solutions/NordicFreightIntelligence/) | Version-controlled application and workflow components |

## Next milestones

Deterministic booking validation → shipment creation → document and readiness checks → AI extraction and investigation → external integrations → operational analytics and end-to-end evaluation.

The native application is tested in an authorized development environment using synthetic records. Intake currently uses a manual trigger; email intake requires a suitable mailbox. The solution supports operational documentation readiness, not authoritative customs clearance.
