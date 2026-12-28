# Nordic Freight Intelligence

**Freight booking automation, cross-border shipment readiness and operational exception management with Microsoft Power Platform.**

Nordic Freight Intelligence is a modular enterprise AI and automation platform designed to help freight operators turn fragmented booking requests and shipment documents into reliable operational data, identify problems before transport progresses, and resolve exceptions with the support of intelligent automation.

The platform connects booking management, document processing, business-rule validation, AI-assisted investigation, external system integration and operational analytics within a common workspace.

**Project status — In progress**

## Business problem and industry context

Freight operators receive information through emails, documents, customer portals and system integrations. Incomplete or conflicting data creates manual investigation, customer follow-ups and processing delays. Cross-border transportation makes timely and accurate information particularly important.

The project draws on publicly documented challenges in Nordic logistics.

| Industry evidence | Solution opportunity |
| --- | --- |
| [DSV Road – NVIT information requirements, 3 June 2026](https://www.dsv.com/nb-no/om-dsv/press/news/oppdatering-om-informasjonskrav-i-nvitordningen-2652742). Customer groups used different submission methods, including electronic integrations and manual email. Missing information could lead to delays and higher costs. | Unified intake, data normalization and earlier detection of incomplete information. |
| [DSV Road – Digitoll transition, 11 September 2026](https://www.dsv.com/nb-no/om-dsv/press/news/digitoll-trafikkforstyrrelser-2916422). The transition highlighted the need for timely, accurate and complete documentation for imports. | Documentation-readiness checks and exception management before transport progresses. |
| [DSV Capital Markets Day, 12 May 2026, Road division, pp. 106–117](https://investor.dsv.com/static-files/befe2d40-dfaa-48e2-b753-8a1abd7a45e6#page=116). Page 116 describes AI-supported booking document processing and customer service across multiple systems. | Integrate document intelligence, business workflows and evidence-based shipment investigation. |

NVIT concerns domestic Norwegian freight transported via neighboring countries; Digitoll relates to digital reporting for imports. [Norwegian Customs' March 2027 milestone](https://www.toll.no/en/corporate/digitoll/goods-must-be-declared-before-border-crossing-1-march-2027) further reinforces the need for timely information.

These public sources inform the design of an independent platform for Nordic freight operations.

## Solution architecture

```mermaid
flowchart TD
    U["Freight operators and operations managers"]
    IN["Booking requests and shipment documents"]
    APP["Power Apps<br/>Operational workspace and dashboards"]
    AGENT["Copilot Studio<br/>AI-assisted investigation"]
    FLOW["Power Automate<br/>Workflow orchestration"]
    EXT["AI-assisted information extraction"]
    RULE["Configurable business-rule validation"]
    OPS["Shipment readiness and exception management"]
    DV[("Dataverse<br/>Bookings, shipments, documents and audit evidence")]
    KB["Approved knowledge sources"]
    API["REST APIs<br/>Integration and reconciliation"]
    SYS["Simulated transport and customs systems"]

    U --> APP
    U --> AGENT
    IN --> FLOW
    APP --> FLOW
    APP <--> DV
    AGENT --> KB
    AGENT --> FLOW
    FLOW --> EXT
    EXT --> RULE
    FLOW --> RULE
    RULE --> OPS
    OPS <--> DV
    FLOW <--> DV
    FLOW <--> API
    API <--> SYS

    classDef user fill:#F1F5F9,stroke:#64748B,color:#1E293B
    classDef interface fill:#EEE5FA,stroke:#703BA3,color:#45236B
    classDef workflow fill:#E2EBFC,stroke:#2058AD,color:#17427F
    classDef data fill:#DEF1E5,stroke:#23734B,color:#195335
    classDef integration fill:#FFF0DB,stroke:#B7791F,color:#744210
    class U,IN user
    class APP,AGENT interface
    class FLOW,EXT,RULE,OPS workflow
    class DV,KB data
    class API,SYS integration
```

Colors distinguish user interfaces, workflow processing, data and knowledge sources, and external integrations.

The architecture separates AI-assisted extraction and investigation from deterministic business-rule validation. Configurable rules determine validation outcomes, while operators retain control over corrections and sensitive operational decisions. Dataverse preserves source information, validation outcomes and the history of exception resolution.

## Business scenarios

The following illustrative scenarios demonstrate the intended end-to-end behavior of the platform using synthetic freight records and documents.

### 1. Incomplete freight booking — Gothenburg to Oslo

A customer requests transport of 12 pallets of industrial equipment from Gothenburg to Oslo. The booking email specifies the pickup date but omits the total weight.

| Processing step | Platform behavior |
| --- | --- |
| Intake and extraction | Extract shipment details, preserve the original request and check for duplicate submissions. |
| Validation | Identify the missing weight and create an exception with the affected field and reason. |
| Operator review | Display the booking and exception in Power Apps so the operator can request the missing information. |
| Resolution | Record the confirmed weight, revalidate the booking and progress it when the required booking checks pass. |

**Business value** — Less manual data entry, fewer duplicate records and earlier detection of missing information.

### 2. Cross-border documentation readiness — NVIT

A domestic shipment from Oslo to Tromsø travels through Sweden and Finland. Its booking contains cargo details, but some information required for the applicable documentation-readiness checks is missing.

- Identify the route as a scenario requiring NVIT-related checks.
- Compare the available shipment information with the configured documentation rules.
- Surface missing data and supporting documents as exceptions in the operational workspace.
- Reassess readiness after the operator supplies the missing information.

**Business value** — Give operators time to address documentation gaps before the shipment reaches the border.

### 3. Conflicting shipment records — Digitoll-related investigation

A shipment from Gothenburg to Oslo has a recorded weight of 4,800 kg in the booking, while a supporting document or simulated transport management system reports 5,200 kg.

- Retrieve and compare shipment records, supporting documents and external system data.
- Detect the discrepancy and preserve the conflicting values with their sources.
- Use Copilot Studio to investigate the exception, explain the evidence and recommend a follow-up action.
- Require the operator to confirm the correct value before updating the record and running readiness checks again.

**Business value** — Reduce investigation time, improve consistency across systems and prevent unreliable information from being used in downstream processes.

### Operational dashboard

The Power Apps workspace provides a consolidated view of booking status, shipment readiness and unresolved exceptions. Operators can inspect individual shipments and their supporting evidence, while operations managers can monitor recurring issues, processing times and workload.

## Technology stack

| Technology | Role in the platform |
| --- | --- |
| **Microsoft Power Apps** | Operator workspace, booking and shipment forms, exception review and operational dashboards. |
| **Microsoft Power Automate** | Intake, validation, workflow orchestration, error handling and integration. |
| **Microsoft Dataverse** | Central relational data model for operational records, validation rules, results and exceptions. |
| **Microsoft Copilot Studio** | AI-assisted investigation, knowledge retrieval, tool execution and human-approved actions. |
| **Dataverse Web API / PowerShell** | Programmatic administration, metadata management and data integrity automation. |
| **Python / REST APIs** | External system simulation, data reconciliation and reproducible scenario generation. |

## Expected business value

- **Operational efficiency** — reduce repetitive information processing and manual follow-ups.
- **Data quality** — identify missing, contradictory and duplicate records early.
- **Shipment readiness** — surface documentation gaps before transport progresses.
- **Exception resolution** — help operators investigate and resolve issues through a centralized workspace.
- **Traceability** — connect operational decisions with source documents, business rules and supporting evidence.

The [evaluation strategy](docs/04-evaluation-strategy.md) defines how synthetic freight scenarios and expected outcomes can be used to assess extraction accuracy, exception detection, workflow reliability, AI investigation quality and manual intervention. Business benefits are evaluation objectives.

## Explore the project

| Resource | Description |
| --- | --- |
| [Business context](docs/01-business-context.md) | Industry research and operational challenges |
| [Business requirements](docs/02-business-requirements.md) | Functional requirements and success criteria |
| [System architecture](docs/03-system-architecture.md) | Components, data ownership and design decisions |
| [Evaluation strategy](docs/04-evaluation-strategy.md) | Synthetic scenarios, ground truth and performance metrics |
| [Dataverse data model](docs/05-data-model.md) | Relational schema and integrity constraints |
| [Power Automate workflows](docs/06-power-automate-workflows.md) | Workflow logic, mappings and error handling |
| [Operator application](docs/07-operator-application.md) | Operational forms, views and example records |
| [Administration scripts](scripts/dataverse/) | Web API automation and integrity testing |
| [Power Platform solution source](solutions/NordicFreightIntelligence/) | Version-controlled solution components |

The project uses synthetic operational data, public reference information and simulated enterprise integrations. Its scope is operational decision support and documentation readiness. Official customs clearance and regulatory approval remain the responsibility of the relevant authorities and qualified personnel.
